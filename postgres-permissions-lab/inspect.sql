-- Reconstructed from the demo's catalog queries. Run with psql as the
-- bootstrap admin in the disposable lab. All observations are read-only.
\set ON_ERROR_STOP on
BEGIN READ ONLY;
SET LOCAL SESSION AUTHORIZATION lab_inspector;

-- Direct membership edges, including which ones confer privileges immediately.
SELECT m.member::regrole AS member, m.roleid::regrole AS granted_role,
       m.inherit_option, m.set_option, m.admin_option
FROM pg_auth_members m
WHERE m.member IN ('authenticated'::regrole, 'lab_runner'::regrole)
ORDER BY 1, 2;

-- Effective membership includes indirect paths.
SELECT rolname, pg_has_role(oid, 'directory_reader', 'MEMBER') AS member,
       pg_has_role(oid, 'directory_reader', 'USAGE') AS inherited,
       pg_has_role(oid, 'directory_reader', 'SET') AS can_switch
FROM pg_roles WHERE rolname IN ('authenticated','lab_runner','external_user');

-- Change SELECT to INSERT, UPDATE or DELETE here. DELETE is table-only.
WITH op(command) AS (VALUES ('SELECT'::text))
SELECT r.rolname, c.oid::regclass AS relation, op.command,
       has_schema_privilege(r.oid, n.oid, 'USAGE') AS schema_usage,
       has_table_privilege(r.oid, c.oid, op.command) AS table_grant,
       CASE WHEN op.command <> 'DELETE' THEN
         has_any_column_privilege(r.oid, c.oid, op.command) END AS any_column,
       c.relrowsecurity AS rls, c.relforcerowsecurity AS forced,
       r.rolsuper OR r.rolbypassrls AS bypass,
       pg_has_role(r.oid, c.relowner, 'USAGE') AS owner_rights,
       ARRAY(
         SELECT p.policyname FROM pg_policies p
         WHERE p.schemaname = n.nspname AND p.tablename = c.relname
           AND p.cmd IN ('ALL', op.command)
           AND EXISTS (
             SELECT FROM unnest(p.roles) AS t(target)
             WHERE CASE WHEN target = 'public' THEN true
                        ELSE pg_has_role(r.oid, target, 'USAGE') END
           )
         ORDER BY p.policyname
       ) AS matching_policies
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
CROSS JOIN pg_roles r CROSS JOIN op
WHERE n.nspname IN ('app','authz') AND c.relkind IN ('r','p')
  AND r.rolname IN ('anonymous','authenticated','external_user',
                    'service_account','platform_support')
ORDER BY 1, 2;

-- Drill into one cell. Effective column privileges include table-wide grants.
SELECT attname, has_column_privilege('authenticated', attrelid, attnum, 'SELECT') AS readable
FROM pg_attribute
WHERE attrelid = 'app.users'::regclass AND attnum > 0 AND NOT attisdropped
ORDER BY attnum;

-- Explicit column grants only. For table grants use pg_class.relacl instead.
SELECT a.attname, CASE WHEN x.grantee = 0 THEN 'PUBLIC'
                       ELSE x.grantee::regrole::text END AS grantee,
       x.privilege_type, x.is_grantable
FROM pg_attribute a CROSS JOIN LATERAL aclexplode(a.attacl) x
WHERE a.attrelid = 'app.users'::regclass AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY a.attnum, grantee;

SELECT policyname, cmd, roles, permissive, qual, with_check
FROM pg_policies WHERE schemaname = 'app' AND tablename = 'employee_compensations'
ORDER BY policyname;

-- Inspector-only configuration. Role IDs and field IDs are local to a tenant.
SELECT r.name, r.active, g.relation, f.key, g.level
FROM authz.role_field_grants g
JOIN authz.roles r ON (r.tenant_id,r.id) = (g.tenant_id,g.role_id)
JOIN app.employee_fields f ON (f.tenant_id,f.id) = (g.tenant_id,g.field_id)
WHERE g.tenant_id = 'northwind'
ORDER BY r.name, g.relation, f.key;
ROLLBACK;

-- Separate caller probe, using the same connection only for this lab.
BEGIN READ ONLY;
SET LOCAL SESSION AUTHORIZATION lab_runner;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'northwind';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000003';
SELECT current_user, row_security_active('app.employee_compensations') AS rls_active,
       count(*) AS visible_salaries FROM app.employee_compensations;
SELECT * FROM authz.held_roles();
SELECT f.key, authz.employee_field_level(f.tenant_id, 4, f.id) AS access_level
FROM app.employee_fields f WHERE f.tenant_id = 'northwind' ORDER BY f.id;
ROLLBACK;
