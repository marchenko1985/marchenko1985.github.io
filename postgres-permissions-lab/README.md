# What happens if I forget the WHERE clause? Testing permissions in PostgreSQL

A teammate and I disagreed about where access checks had to live. Could PostgreSQL really decide which employees a manager could see, which details they could edit and what to do with fields a customer invented after we shipped the application?

I built a small HR system to find out. My favourite test was to log in as a manager and ask for **every salary in every company**.

```sql
SELECT tenant_id, employee_id, salary
FROM app.employee_compensations
ORDER BY employee_id;
```

There is no tenant filter, no join to a reporting hierarchy and no permission check in the calling code. Here is what happened with the same query under different identities.

| Who is asking | Result |
| --- | --- |
| Priya, a manager at Northwind | Four rows, employees 3, 4, 5 and 11 |
| Oskar, a manager at Helios | One row, his own, employee 2 |
| Ingrid, a Helios administrator | All eight Helios salaries |
| Talia, an external recruiter at Atlas | Permission denied, SQLSTATE `42501` |
| Employee role with no request identity | Zero rows |

That difference between Oskar and Talia is useful. Oskar may query salaries. PostgreSQL decides which records qualify. Talia cannot read the salary column at all. An empty list and a programming error deserve different treatment in the application.

I wanted this to work even for the export someone writes six months later, when they have forgotten the details of the original employee screen.

## Run the experiment

Download [the schema, policies and sample data](lab.sql) and [the executable checks](checks.sql) into the same directory. These are the database parts of the demo with synthetic data and login passwords removed. The original UI let me switch identities and inspect decisions. We can reproduce the interesting parts with two files and psql.

Use a disposable cluster. The script creates cluster-wide roles, including a privileged internal role, and changes permissions on the public schema. This example uses trust authentication inside an isolated container with networking disabled.

```bash
db=$(docker run -d --rm --network none -e POSTGRES_HOST_AUTH_METHOD=trust postgres:18)
until docker exec "$db" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1
do
  sleep 1
done
docker exec -i "$db" psql -X -q -U postgres < lab.sql
docker exec -i "$db" psql -X -q -U postgres < checks.sql
docker exec -it "$db" psql -X -U postgres
```

I ran the checks on PostgreSQL 17.12 and 18.7. They catch three expected permission errors and finish with `All checks passed. Seed restored.` You can rerun the checks against the same seed. Load the schema only once.

In the interactive session, try Priya's request. Keep the transaction open for the other read examples below.

```sql
SET SESSION AUTHORIZATION lab_runner;
BEGIN;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'northwind';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000003';

SELECT session_user, current_user;
SELECT tenant_id, employee_id, salary
FROM app.employee_compensations
ORDER BY employee_id;
```

You should see `lab_runner` and `authenticated` as the two database identities. Priya is neither. Her UUID is request data. The first command lets the bootstrap administrator simulate an ordinary connection. Running the query as the bootstrap administrator would defeat the test.

There are 27 synthetic users across three companies. Employee numbers are local to a company. A person can belong to more than one company. This is why the request carries both a user ID and a selected tenant, and why so many joins in the script use two columns.

## Start with columns that should never leave the database

The directory needs names. Employees also need email addresses. Nobody reading the directory needs the password hash. These are independent grants in the setup script.

```sql
GRANT SELECT (id, display_name) ON app.users TO directory_reader;
GRANT directory_reader TO authenticated;
GRANT SELECT (email) ON app.users TO authenticated;
```

Try both queries as Priya. The savepoint lets us recover from the intentional error without losing her request context.

```sql
SELECT id, display_name, email FROM app.users LIMIT 2;

SAVEPOINT wildcard;
SELECT * FROM app.users WHERE false;
ROLLBACK TO wildcard;
```

Even a query guaranteed to return no rows fails. The wildcard expands to include a column this role cannot read. PostgreSQL doesn't silently drop that column. This also catches an ORM that starts selecting every property just to construct an object.

Grants add up. If a migration grants table-wide `SELECT` to another role that `authenticated` inherits, revoking a column grant won't take that access away. Check the effective privileges of the actual caller.

```sql
SELECT has_column_privilege('app.users', 'email', 'SELECT') AS email,
       has_column_privilege('app.users', 'password_hash', 'SELECT') AS password_hash;
-- true, false
```

Salary poses a different problem. Priya can read the name of a colleague whose salary she cannot see. Granting her the salary column on a directory row would give her that column for every visible row. Hiding the entire employee row would break the directory.

## Give independently protected data its own rows

Compensation lives in a separate table linked to an employee by `(tenant_id, employee_id)`. Both tables have row-level security (RLS). The directory can ask for both in one query.

```sql
SELECT e.id, c.salary
FROM app.employees AS e
LEFT JOIN app.employee_compensations AS c
  ON c.tenant_id = e.tenant_id AND c.employee_id = e.id
ORDER BY e.id;
```

For each visible employee, either a visible compensation row joins or the salary comes back null. The caller cannot tell from this result alone whether pay is missing or hidden. An inner join would lose those directory entries. So would putting `c.salary > 0` in the outer `WHERE` clause.

Here are the two policies that matter for this read, taken from the setup.

```sql
ALTER TABLE app.employee_compensations ENABLE ROW LEVEL SECURITY;

CREATE POLICY compensations_fence ON app.employee_compensations
  AS RESTRICTIVE FOR ALL TO authenticated, service_account
  USING (authz.is_member(tenant_id))
  WITH CHECK (authz.is_member(tenant_id));

CREATE POLICY compensations_read ON app.employee_compensations
  FOR SELECT TO authenticated, service_account
  USING (authz.employee_level(tenant_id, employee_id, 'compensation') >= 1);
```

The first policy requires the selected tenant and active membership. A separate permissive policy has to allow the operation. Applicable permissive policies combine with OR, restrictive policies with AND. A restrictive policy alone grants nothing.

This matters the day we add another way to read salaries, say a payroll role. An ordinary permissive policy for tenant membership alongside another permissive policy for salary access would let membership alone qualify a row. Making membership restrictive keeps it mandatory for both paths under these roles.

### Why two managers got different answers

The database role `authenticated` represents a class of caller. Creating a database role for every combination of tenant, reporting relationship and HR responsibility would be awkward. The rest of the decision lives in tables.

1. `authz.held_roles()` finds the caller's business roles. Some are assigned explicitly. Others follow from a rule, such as having reports.
2. `authz.relations_to` works out how the caller relates to the employee being read. Managing someone, leading their team and being their teammate are different relationships.
3. A grant matches a role, a relationship and the requested data. A rule can further limit the affected employees. For example, a payroll specialist can cover only one legal entity.
4. The highest applicable level wins. Zero means no access, one allows reading and two allows editing. A tenant setting can disqualify a particular route to access.

The distinction between *who gets the role* and *who the role can act on* is worth keeping. The schema calls those rule references `assigned_ruleset_id` and `affected_ruleset_id`. The rules match typed values using fixed SQL. A tenant never supplies a SQL expression to execute.

Northwind allows manager access to compensation and retains a former report in Priya's scope. Helios disables manager access. Oskar still sees his own pay through a separate grant. Disabling the manager path also wouldn't cancel an independent payroll grant.

Finish Priya's session and try changing one setting as the lab administrator. Run the block twice, first skipping the `UPDATE`, then including it.

```sql
ROLLBACK;
RESET SESSION AUTHORIZATION;

BEGIN;
UPDATE authz.tenant_settings
SET manager_compensation_access = true
WHERE tenant_id = 'helios';

SET LOCAL SESSION AUTHORIZATION lab_runner;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'helios';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000014';

SELECT count(*) FROM app.employee_compensations;
ROLLBACK;
```

Oskar goes from one salary to three. The two additional rows are active reports. The departed employee stays out. The rollback restores the original setting.

For indirect reports the demo materializes the management chain in `app.reporting_edges`. A trigger rebuilds the tenant's edges when the hierarchy changes. That moves work from a frequent read to a less frequent reorganization. I'd measure the cost of a bulk import before adopting it. The recursive query has a depth limit of 32, which is no substitute for rejecting cycles.

## What if a customer adds a field tomorrow?

Suppose Northwind stores cost center, visa status and shirt size in a JSONB column. We could grant access to that column, but ordinary column grants cannot distinguish its keys. Anyone who can select the original document can ask for the entire document.

Instead, make each independently protected value a row. Field definitions live in `app.employee_fields`. Here is the value table from the demo.

```sql
CREATE TABLE app.employee_field_values (
  tenant_id text NOT NULL,
  employee_id integer NOT NULL,
  field_id integer NOT NULL,
  value text NOT NULL,
  PRIMARY KEY (tenant_id, employee_id, field_id),
  FOREIGN KEY (tenant_id, employee_id) REFERENCES app.employees (tenant_id, id),
  FOREIGN KEY (tenant_id, field_id) REFERENCES app.employee_fields (tenant_id, id)
);
```

The foreign keys prevent pairing a Northwind employee with a Helios field. The read policy tests `authz.employee_field_level(tenant_id, employee_id, field_id) >= 1`. Now we can return JSON to the application by aggregating the rows that survived the policy.

```sql
BEGIN;
SET LOCAL SESSION AUTHORIZATION lab_runner;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'northwind';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000003';

SELECT jsonb_object_agg(f.key, v.value)
FROM app.employee_field_values AS v
JOIN app.employee_fields AS f
  ON f.tenant_id = v.tenant_id AND f.id = v.field_id
WHERE v.employee_id = 4;
ROLLBACK;
```

Priya gets this for Luis.

```json
{"cost_center": "CC-211", "shirt_size": "M"}
```

Luis has a visa status in the seed. Its key is absent from this result. The field definition may still be visible in the catalogue, so protect that separately if the existence of a field is sensitive. With no visible values the aggregate returns SQL null. Use `coalesce(jsonb_object_agg(f.key, v.value), '{}'::jsonb)` if the API promises an object.

The final transaction in [checks.sql](checks.sql) adds a field and a value as the administrator.

```sql
INSERT INTO app.employee_fields
VALUES ('northwind', 4, 'clearance', 'Clearance', 'select');

INSERT INTO app.employee_field_values
VALUES ('northwind', 4, 4, 'level_2');
```

Hannah on the People team cannot see the value. Add this grant and the same query under Hannah's identity returns `level_2`.

```sql
INSERT INTO authz.role_field_grants
  (tenant_id, role_id, relation, field_id, level)
VALUES ('northwind', 7, 'any', 4, 2);
```

Role 7 can now edit field 4 across its applicable scope. To let managers *read* visa status for *direct reports*, the corresponding tuple is `('northwind', 4, 'direct_report', 2, 1)`. Neither change requires altering a table, editing a policy or teaching an export about a new JSON key.

The trade-off is real. Values here are text. A field labelled as a select still needs validation of its allowed choices. For dates, money or anything we routinely sort and constrain, I'd prefer a typed column or a dedicated table.

## A write can fail in two different ways

As Luis, try editing two values he can read.

```sql
BEGIN;
SET LOCAL SESSION AUTHORIZATION lab_runner;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'northwind';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000004';

UPDATE app.employee_field_values SET value = 'XL'
WHERE employee_id = 4 AND field_id = 3;
-- UPDATE 1

UPDATE app.employee_field_values SET value = 'example'
WHERE employee_id = 4 AND field_id = 2;
-- UPDATE 0
ROLLBACK;
```

The update policy's `USING` expression decides which existing rows are editable. Luis can change his shirt size. His visa status is readable but doesn't qualify for the update. Check the affected row count before telling the user that the save succeeded.

`WITH CHECK` evaluates the proposed row. The checks attempt to insert a Helios value in Luis's Northwind session and expect `42501`. Column privileges also limit an update to `value`, so the caller cannot retarget a value by changing its employee or field ID.

A forgotten filter on an update is still dangerous. It can change **every row the caller may edit**. Authorization limits the damage to the caller's scope. It cannot infer which record the caller meant to change.

## Connecting this to an application

The identity picker was convenient for the demo. In a real backend I would derive the principal from a verified session, validate the tenant selection and use one checked-out connection for the whole transaction. Here is the shape of an employee request using node-postgres.

```typescript
import type { Pool } from "pg";

async function salaries(pool: Pool, tenantId: string, verifiedUserId: string) {
  const client = await pool.connect();
  let discard = false;
  try {
    await client.query("BEGIN");
    await client.query("SET LOCAL ROLE authenticated");
    await client.query(
      "SELECT set_config('app.tenant_id', $1, true), set_config('app.user_id', $2, true)",
      [tenantId, verifiedUserId]
    );
    const result = await client.query(
      "SELECT employee_id, salary FROM app.employee_compensations ORDER BY employee_id"
    );
    await client.query("COMMIT");
    return result.rows;
  } catch (error) {
    try {
      await client.query("ROLLBACK");
    } catch {
      discard = true;
    }
    throw error;
  } finally {
    client.release(discard);
  }
}
```

The final `true` in `set_config` makes the setting local to this transaction. Separate `pool.query` calls could land on different connections. Session-wide settings could leave Priya's identity on a connection that Oskar borrows next. One check commits Priya's transaction, starts another on the same connection and verifies that it sees no salaries before setting Oskar's identity.

The UUID helper handles both a missing setting and the empty string PostgreSQL can leave after a local setting expires.

```sql
SELECT nullif(current_setting('app.user_id', true), '')::uuid;
```

**A custom setting is an assertion by the backend.** Anyone allowed to execute arbitrary SQL as this connection can change it. Keep the database login private, parameterize queries and choose roles in trusted code. Never accept a user ID or role from an unverified request. The demo runner can assume multiple roles for testing. A production employee backend should have only the roles it actually needs.

There are other ways to accidentally bypass the design.

- Superusers and `BYPASSRLS` roles bypass row policies. Owners normally do too. Keep the application separate from the migration owner. `FORCE ROW LEVEL SECURITY` subjects the owner to RLS but doesn't constrain a superuser.
- A view can use its owner's rights to read underlying tables. Consider `security_invoker = true` when the caller's permissions should apply.
- Policy helpers sometimes need membership data that is itself protected by policies. Querying it as the caller can lead to recursion. The lab gives a dedicated non-login role, `authz_internal`, `BYPASSRLS` and specific underlying privileges. Its `SECURITY DEFINER` functions use qualified names and an empty search path. Review their execution grants and what callers can infer from their return values. Keep internal evaluators private.

## Rebuilding the permission inspector

The most useful click in the demo was opening a cell in a matrix of database roles and tables. Take `authenticated` and `app.users`. A table-wide SELECT check says **false**, yet Priya just read three columns. How would I show where that access came from?

[Download inspect.sql](inspect.sql) alongside the other two files. I adapted the original UI queries for psql. Run it from the shell while the container is running.

```bash
docker exec -i "$db" psql -X -U postgres < inspect.sql
```

### Trace a grant back to its source

Start with the effective answer. PostgreSQL already knows how to combine direct privileges, inherited roles and grants to PUBLIC.

```sql
SELECT attname,
       has_column_privilege('authenticated', attrelid, attnum, 'SELECT') AS readable
FROM pg_attribute
WHERE attrelid = 'app.users'::regclass AND attnum > 0 AND NOT attisdropped
ORDER BY attnum;
```

Then expand the stored access control lists. The script uses `aclexplode(pg_attribute.attacl)` for explicit column grants. For table grants expand `pg_class.relacl`. An empty list of explicit column grants alone tells us very little about effective access.

Here the grants for `id` and `display_name` belong to `directory_reader`. The email grant belongs directly to `authenticated`. To explain the first two, show the direct edges from `pg_auth_members` and ask `pg_has_role` about the entire path. `MEMBER` checks membership, `USAGE` checks whether the privileges are already available and `SET` checks whether the caller can switch roles. That distinction matters for `lab_runner`, which has to switch roles first.

### Show the policies beside the matrix

The matrix query crosses five principal classes with the tables in `app` and `authz`. Change the operation in the `op` expression to compare SELECT, INSERT, UPDATE and DELETE. Keep schema usage, table privilege and any-column privilege separate. DELETE has no column privilege. An UPDATE that reads a column in its predicate can also require SELECT.

```sql
SELECT policyname, cmd, roles, permissive, qual, with_check
FROM pg_policies
WHERE schemaname = 'app' AND tablename = 'employee_compensations'
ORDER BY policyname;
```

Show `qual` as the existing-row test and `with_check` as the proposed-row test. For an UPDATE or ALL policy with no explicit check, PostgreSQL reuses its USING expression. Include policies for ALL and PUBLIC as well as applicable inherited roles. Display the expressions as text. There's no reason to interpret SQL in the browser.

A policy can exist while RLS is disabled. The matrix includes `relrowsecurity`, `relforcerowsecurity`, owner rights and bypass flags. To see what actually happens, the script switches to Priya's request context and runs this fixed probe.

```sql
SELECT current_user, row_security_active('app.employee_compensations') AS rls_active,
       count(*) AS visible_salaries
FROM app.employee_compensations;
```

Expect `authenticated`, true and four. Keep a permission error distinct from a successful count of zero. A zero cannot tell us whether the underlying table is empty.

### Explain a custom field

Priya and Luis share a database role. No amount of inspecting `pg_roles` will explain why they see different fields. The configuration view joins `authz.role_field_grants` to the tenant's role and field names. The caller view asks the same function as the policy.

```sql
SELECT f.key, authz.employee_field_level(f.tenant_id, 4, f.id) AS access_level
FROM app.employee_fields f
WHERE f.tenant_id = 'northwind'
ORDER BY f.id;
```

For Priya looking at Luis, cost center and shirt size return 1. Visa status returns 0. Try the direct-report grant from the checks and refresh. The field decision changes while the PostgreSQL column grants and the policy text stay identical.

The original UI served read-only JSON from routes such as `/api/roles`, `/api/policies` and `/api/matrix?operation=select` with `Cache-Control: no-store`. I would keep the configuration queries behind a separate administrative connection. The demo's `lab_inspector` can read configuration across tenants. Its original teaching screen could even compare visible counts with hidden totals. I left those privileged totals out of the standalone lab. Run observations through the ordinary caller connection using fixed queries and a server-side role mapping. Never accept SQL or a role name from the browser.

## What I'd carry into another project

I'd start with a restricted application role, explicit column grants and a tenant policy. I'd split out data with a different audience as soon as the first example appeared. I'd wait for a real requirement before adding the reporting graph or a configurable role engine.

The test I'd keep from day one is a deliberately broad query with a hand-written list of expected IDs. The checks also try single-record lookups, `EXISTS`, counts, joins and pagination. Comparing two queries that both rely on the same faulty permission function can give very reassuring results while leaking exactly the same rows.

Before scaling this up I'd run `EXPLAIN (ANALYZE, BUFFERS)` as an actual caller with realistic tenant sizes. Three small companies demonstrate the semantics. They tell us very little about the cost of evaluating a relationship for every candidate row.

The useful outcome of that conversation was a much smaller obligation for each new screen. Its author still needs to ask for the right data, handle denials and avoid sharing cached results across users. They can forget a tenant predicate in a read and the database still enforces it. The same property is useful when [exposing PostgreSQL through PostgREST](../../04/postgrest-as-backend/README.md).

When you're finished, exit psql with `\q` and remove the disposable cluster from the same shell.

```bash
docker stop "$db"
```
