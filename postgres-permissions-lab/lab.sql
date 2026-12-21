-- PostgreSQL Permissions Lab. Run once with psql in a disposable cluster.
-- Creates cluster-wide roles and restricts CREATE on the public schema.
-- SQL-only edition. Synthetic data, no passwords, no web UI or teaching views.
\set ON_ERROR_STOP on
BEGIN;

-- FILE 010_roles.sql
-- Postgres roles describe PRINCIPAL CLASSES, not job titles.
--
-- The rule this lab argues for: a role may exist in PostgreSQL only if it means
-- the same thing in every tenant. "Visitor", "signed-in employee", "outside
-- collaborator", "integration", "vendor support" satisfy that. "HR Manager",
-- "Payroll", "Regional People Partner" do not -- two tenants would disagree
-- about what they may see, so they live in tables instead (see 030_authz.sql).
--
-- A principal class fixes the STATEMENT ENVELOPE: which relations and columns a
-- session of that class may mention at all. Inside the envelope, tenant-owned
-- configuration decides which rows and which fields. A class boundary therefore
-- fails with SQLSTATE 42501, while a configuration boundary returns no rows.

-- Infrastructure identities. This edition uses SET SESSION AUTHORIZATION for the runner.
CREATE ROLE demo_owner NOLOGIN;
-- Owns the SECURITY DEFINER decision helpers. BYPASSRLS is deliberate and is the
-- narrowest place to put it: the authorization kernel is the one thing that must
-- see every row in order to decide what anyone else may see. It cannot log in, it
-- is granted to no principal class, and the only way to reach it is by calling one
-- of the handful of functions it owns. Role attributes are not inherited through
-- membership, so making demo_owner a member below does not spread BYPASSRLS.
CREATE ROLE authz_internal NOLOGIN BYPASSRLS;
GRANT authz_internal TO demo_owner;


-- The five principal classes. Every tenant has all five; none of them is a job title.
CREATE ROLE anonymous NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE ROLE external_user NOLOGIN;
CREATE ROLE service_account NOLOGIN;
CREATE ROLE platform_support NOLOGIN;

-- Two capability roles that are also class-generic, kept to show grant composition.
-- directory_reader is the shared read envelope for people who work here.
CREATE ROLE directory_reader NOLOGIN;
-- credential_reader owns the password_hash column grant and is deliberately
-- assigned to NOBODY: the grant exists, so the withholding is visible in the
-- catalog rather than being an absence you have to take on trust.
CREATE ROLE credential_reader NOLOGIN;

GRANT directory_reader TO authenticated;
GRANT directory_reader TO service_account;

-- The original application connects as lab_runner and SET ROLEs to one principal class per
-- transaction. NOINHERIT means it holds no class privilege until it switches.
CREATE ROLE lab_runner NOLOGIN NOINHERIT;
GRANT anonymous, authenticated, external_user, service_account, platform_support
  TO lab_runner WITH INHERIT FALSE, SET TRUE;

-- Reads catalogs and tenant configuration to render the UI. Never reads personal data.
CREATE ROLE lab_inspector NOLOGIN;
ALTER ROLE lab_inspector SET default_transaction_read_only = on;


-- FILE 020_structure.sql
CREATE SCHEMA app AUTHORIZATION demo_owner;
CREATE SCHEMA authz AUTHORIZATION demo_owner;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
CREATE EXTENSION IF NOT EXISTS ltree;
-- Receiving ownership of a function requires CREATE on its schema, so the kernel
-- owner holds it while the decision helpers are handed over. 090_inspection.sql
-- revokes it again: the kernel owns functions, it does not get to add any.
GRANT USAGE, CREATE ON SCHEMA app, authz TO authz_internal;
SET ROLE demo_owner;

-- ============================================================================
-- Tenancy and identity
-- ============================================================================

CREATE TABLE authz.tenants (
  id text PRIMARY KEY,
  name text NOT NULL,
  plan text NOT NULL CHECK (plan IN ('core', 'growth', 'enterprise'))
);

-- One global identity per person or machine. Identities are provisioned by the
-- authentication system, not by tenant administrators.
CREATE TABLE app.users (
  id uuid PRIMARY KEY,
  display_name text NOT NULL,
  email text NOT NULL UNIQUE,
  -- Synthetic placeholder. Never a real password or a usable hash.
  password_hash text NOT NULL
);

-- Membership says an identity participates in a tenant, and as WHICH PRINCIPAL
-- CLASS. The class chooses the PostgreSQL role the session runs as; it carries no
-- job-title meaning. The tenant roles a member holds are separate rows entirely.
CREATE TABLE authz.memberships (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  user_id uuid NOT NULL REFERENCES app.users,
  principal_class text NOT NULL
    CHECK (principal_class IN ('authenticated', 'external_user', 'service_account')),
  active boolean NOT NULL DEFAULT true,
  PRIMARY KEY (tenant_id, user_id)
);

-- Tenant-owned switches. These change how the SAME policies evaluate, which is
-- why two tenants can reach opposite answers from one shared rule set.
CREATE TABLE authz.tenant_settings (
  tenant_id text PRIMARY KEY REFERENCES authz.tenants,
  -- Do line managers inherit access to their reports' pay?
  manager_compensation_access boolean NOT NULL DEFAULT false,
  -- Does a manager's reach stop at direct reports, or cover the whole subtree?
  manager_reach text NOT NULL DEFAULT 'direct'
    CHECK (manager_reach IN ('direct', 'direct_and_indirect')),
  -- Do custom roles also apply to the holder's own record?
  roles_affect_self boolean NOT NULL DEFAULT false,
  -- Do former employees stay visible to the manager they reported to?
  retain_terminated_visibility boolean NOT NULL DEFAULT true,
  -- Is the vendor's support staff allowed to read this tenant's configuration?
  support_access boolean NOT NULL DEFAULT false
);

-- ============================================================================
-- Organisational structure. These columns are the vocabulary the dynamic rules
-- in authz.rules are written against.
-- ============================================================================

CREATE TABLE app.locations (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  id integer NOT NULL,
  name text NOT NULL,
  country text NOT NULL,
  PRIMARY KEY (tenant_id, id)
);

CREATE TABLE app.legal_entities (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  id integer NOT NULL,
  name text NOT NULL,
  PRIMARY KEY (tenant_id, id)
);

-- path is an ltree of department ids, so a rule can say "this department or
-- anything beneath it" with a single operator instead of a recursive query.
CREATE TABLE app.departments (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  id integer NOT NULL,
  name text NOT NULL,
  parent_id integer,
  path ltree NOT NULL,
  PRIMARY KEY (tenant_id, id),
  FOREIGN KEY (tenant_id, parent_id) REFERENCES app.departments (tenant_id, id)
);
CREATE INDEX departments_path ON app.departments USING gist (path);

CREATE TABLE app.employees (
  tenant_id text NOT NULL,
  id integer NOT NULL,
  user_id uuid NOT NULL,
  department_id integer NOT NULL,
  location_id integer NOT NULL,
  legal_entity_id integer NOT NULL,
  -- The reporting line. Self-referencing through membership, not through employees,
  -- so a manager is always a member of the same tenant.
  manager_user_id uuid,
  employment_type text NOT NULL CHECK (employment_type IN ('full_time', 'part_time', 'contractor')),
  employment_status text NOT NULL CHECK (employment_status IN ('hired', 'employed', 'terminated')),
  hired_on date NOT NULL,
  terminated_on date,
  PRIMARY KEY (tenant_id, id),
  UNIQUE (tenant_id, user_id),
  FOREIGN KEY (tenant_id, user_id) REFERENCES authz.memberships (tenant_id, user_id),
  FOREIGN KEY (tenant_id, manager_user_id) REFERENCES authz.memberships (tenant_id, user_id),
  FOREIGN KEY (tenant_id, department_id) REFERENCES app.departments (tenant_id, id),
  FOREIGN KEY (tenant_id, location_id) REFERENCES app.locations (tenant_id, id),
  FOREIGN KEY (tenant_id, legal_entity_id) REFERENCES app.legal_entities (tenant_id, id),
  CHECK ((employment_status = 'terminated') = (terminated_on IS NOT NULL))
);

-- Transitive closure of the reporting line, maintained by trigger (090_closure.sql).
-- A policy must not run a recursive CTE per row, so the reachability question is
-- answered by an index lookup instead. depth 1 is a direct report.
CREATE TABLE app.reporting_edges (
  tenant_id text NOT NULL,
  manager_user_id uuid NOT NULL,
  report_user_id uuid NOT NULL,
  depth integer NOT NULL CHECK (depth >= 1),
  PRIMARY KEY (tenant_id, manager_user_id, report_user_id)
);
CREATE INDEX reporting_edges_report ON app.reporting_edges (tenant_id, report_user_id);

CREATE TABLE app.teams (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  id integer NOT NULL,
  name text NOT NULL,
  PRIMARY KEY (tenant_id, id)
);

-- A team lead is a relationship, not a role: it grants whatever the tenant's
-- configuration says the team_lead relation grants.
CREATE TABLE app.team_members (
  tenant_id text NOT NULL,
  team_id integer NOT NULL,
  user_id uuid NOT NULL,
  is_lead boolean NOT NULL DEFAULT false,
  PRIMARY KEY (tenant_id, team_id, user_id),
  FOREIGN KEY (tenant_id, team_id) REFERENCES app.teams (tenant_id, id),
  FOREIGN KEY (tenant_id, user_id) REFERENCES authz.memberships (tenant_id, user_id)
);

-- ============================================================================
-- Sensitive employee data in SEPARATE TABLES.
--
-- This is the central modelling move. PostgreSQL column privileges are per role,
-- not per row, so a column grant cannot express "you may read this person's pay
-- but not that person's". Splitting each sensitive data class into its own table
-- turns a per-cell question into a per-ROW question, which is exactly what RLS
-- answers. Row counts differing from the directory is the intended outcome.
-- ============================================================================

CREATE TABLE app.employee_compensations (
  tenant_id text NOT NULL,
  employee_id integer NOT NULL,
  salary integer NOT NULL CHECK (salary >= 0),
  currency text NOT NULL CHECK (currency IN ('USD', 'EUR', 'GBP')),
  effective_from date NOT NULL,
  PRIMARY KEY (tenant_id, employee_id),
  FOREIGN KEY (tenant_id, employee_id) REFERENCES app.employees (tenant_id, id)
);

CREATE TABLE app.employee_terminations (
  tenant_id text NOT NULL,
  employee_id integer NOT NULL,
  reason text NOT NULL CHECK (reason IN ('voluntary', 'performance', 'redundancy')),
  note text NOT NULL,
  PRIMARY KEY (tenant_id, employee_id),
  FOREIGN KEY (tenant_id, employee_id) REFERENCES app.employees (tenant_id, id)
);

CREATE TABLE app.emergency_contacts (
  tenant_id text NOT NULL,
  employee_id integer NOT NULL,
  id integer NOT NULL,
  name text NOT NULL,
  phone text NOT NULL,
  relationship text NOT NULL,
  PRIMARY KEY (tenant_id, employee_id, id),
  FOREIGN KEY (tenant_id, employee_id) REFERENCES app.employees (tenant_id, id)
);

-- ============================================================================
-- Tenant-defined custom fields. The tenant invents the field, so no PostgreSQL
-- column and no PostgreSQL role can be named after it at deploy time. One value
-- per row means a per-field grant becomes an ordinary RLS row predicate.
-- ============================================================================

CREATE TABLE app.employee_fields (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  id integer NOT NULL,
  key text NOT NULL,
  label text NOT NULL,
  kind text NOT NULL CHECK (kind IN ('text', 'date', 'number', 'select')),
  PRIMARY KEY (tenant_id, id),
  UNIQUE (tenant_id, key)
);

CREATE TABLE app.employee_field_values (
  tenant_id text NOT NULL,
  employee_id integer NOT NULL,
  field_id integer NOT NULL,
  value text NOT NULL,
  PRIMARY KEY (tenant_id, employee_id, field_id),
  FOREIGN KEY (tenant_id, employee_id) REFERENCES app.employees (tenant_id, id),
  FOREIGN KEY (tenant_id, field_id) REFERENCES app.employee_fields (tenant_id, id)
);

-- ============================================================================
-- Documents and recruitment. Recruitment is what makes the external_user class
-- concrete: an agency recruiter has no grant on any employee table at all.
-- ============================================================================

CREATE TABLE app.documents (
  tenant_id text NOT NULL,
  id integer NOT NULL,
  owner_user_id uuid NOT NULL,
  department_id integer NOT NULL,
  classification text NOT NULL CHECK (classification IN ('public', 'internal', 'confidential')),
  title text NOT NULL,
  PRIMARY KEY (tenant_id, id),
  FOREIGN KEY (tenant_id, owner_user_id) REFERENCES authz.memberships (tenant_id, user_id),
  FOREIGN KEY (tenant_id, department_id) REFERENCES app.departments (tenant_id, id)
);

CREATE TABLE app.vacancies (
  tenant_id text NOT NULL,
  id integer NOT NULL,
  title text NOT NULL,
  department_id integer NOT NULL,
  status text NOT NULL CHECK (status IN ('draft', 'published', 'closed')),
  PRIMARY KEY (tenant_id, id),
  FOREIGN KEY (tenant_id, department_id) REFERENCES app.departments (tenant_id, id)
);

CREATE TABLE app.applicants (
  tenant_id text NOT NULL,
  id integer NOT NULL,
  vacancy_id integer NOT NULL,
  full_name text NOT NULL,
  email text NOT NULL,
  stage text NOT NULL CHECK (stage IN ('applied', 'screening', 'interview', 'offer', 'rejected')),
  -- The recruiter responsible. An external agency recruiter sees only their own.
  owner_user_id uuid NOT NULL,
  PRIMARY KEY (tenant_id, id),
  FOREIGN KEY (tenant_id, vacancy_id) REFERENCES app.vacancies (tenant_id, id),
  FOREIGN KEY (tenant_id, owner_user_id) REFERENCES authz.memberships (tenant_id, user_id)
);

-- Split out for the same reason employee pay is: who may see a candidate's
-- expected salary is a per-row decision, and agencies must never see it.
CREATE TABLE app.applicant_salary_expectations (
  tenant_id text NOT NULL,
  applicant_id integer NOT NULL,
  amount integer NOT NULL CHECK (amount >= 0),
  currency text NOT NULL CHECK (currency IN ('USD', 'EUR', 'GBP')),
  PRIMARY KEY (tenant_id, applicant_id),
  FOREIGN KEY (tenant_id, applicant_id) REFERENCES app.applicants (tenant_id, id)
);

RESET ROLE;


-- FILE 030_authz.sql
SET ROLE demo_owner;

-- ============================================================================
-- Vocabulary. Fixed by the product, enumerable by the UI so that the screens
-- documenting "who can do what" read their own labels out of the database
-- instead of hard-coding a copy that can drift.
-- ============================================================================

CREATE DOMAIN authz.access_level AS smallint
  CHECK (VALUE BETWEEN 0 AND 2);  -- 0 none, 1 view, 2 edit

-- The viewer -> subject edge. Every grant is keyed by one of these, which is how
-- "I may see my own pay, and my reports' pay, but not my peers' pay" becomes
-- three rows rather than three branches of application code.
CREATE TABLE authz.relations (
  key text PRIMARY KEY,
  sort_order integer NOT NULL,
  label text NOT NULL,
  description text NOT NULL
);
INSERT INTO authz.relations VALUES
  ('self', 1, 'Themselves', 'The subject is the viewer'),
  ('direct_report', 2, 'Direct report', 'The subject reports to the viewer'),
  ('indirect_report', 3, 'Indirect report', 'The subject is below the viewer in the reporting line, but not directly'),
  ('team_lead', 4, 'Team they lead', 'The viewer leads a team the subject belongs to'),
  ('team_member', 5, 'Teammate', 'The viewer and subject share a team, neither leading it'),
  ('other', 6, 'Anyone else', 'A member of the tenant with none of the relationships above'),
  ('any', 7, 'Any relationship', 'Matches regardless of the edge, including the viewer themselves');

-- A data class that access is decided for. Each maps to real relations, so the UI
-- can show which tables a grant actually reaches.
CREATE TABLE authz.resources (
  key text PRIMARY KEY,
  sort_order integer NOT NULL,
  label text NOT NULL,
  -- Tables this resource gates, for the explanation screens.
  relations text[] NOT NULL,
  description text NOT NULL
);
INSERT INTO authz.resources VALUES
  ('profile', 1, 'Personal profile', '{app.users}',
   'Name and contact details on the identity record'),
  ('job', 2, 'Job and placement', '{app.employees}',
   'Department, location, legal entity, employment type and reporting line'),
  ('compensation', 3, 'Compensation', '{app.employee_compensations}',
   'Salary and currency, held in its own table so access is a row decision'),
  ('termination', 4, 'Termination detail', '{app.employee_terminations}',
   'Reason and note for a departure, separate from the fact of the departure'),
  ('emergency_contact', 5, 'Emergency contacts', '{app.emergency_contacts}',
   'Next-of-kin details'),
  ('custom_field', 6, 'Custom fields', '{app.employee_field_values}',
   'Tenant-defined fields, granted individually through authz.role_field_grants'),
  ('documents', 7, 'Documents', '{app.documents}',
   'Documents owned by, or shared within, the tenant'),
  ('recruitment', 8, 'Recruitment', '{app.vacancies,app.applicants}',
   'Vacancies and candidates'),
  ('applicant_salary', 9, 'Candidate expectations', '{app.applicant_salary_expectations}',
   'Expected salary of a candidate, split out for the same reason employee pay is');

-- Tenant-wide actions that are not about one subject person.
CREATE TABLE authz.capabilities (
  key text PRIMARY KEY,
  sort_order integer NOT NULL,
  label text NOT NULL,
  description text NOT NULL
);
INSERT INTO authz.capabilities VALUES
  ('employees_create', 1, 'Add people', 'Create employee records in this tenant'),
  ('departments_manage', 2, 'Manage departments', 'Create and rename departments'),
  ('settings_manage', 3, 'Manage settings', 'Change the tenant authorisation settings'),
  ('roles_manage', 4, 'Manage roles', 'Create roles, grants and rules'),
  ('compensation_manage', 5, 'Manage pay', 'Create and change compensation records'),
  ('recruitment_manage', 6, 'Manage hiring', 'Create vacancies and move candidates');

-- ============================================================================
-- Dynamic rules.
--
-- A ruleset is a stored predicate over an employee. Values live in TYPED ARRAY
-- COLUMNS and are read by one static SQL function (040_decide.sql) -- they are
-- never concatenated into a query string. A tenant administrator can therefore
-- compose arbitrary segments without any path existing by which a stored value
-- could become SQL.
-- ============================================================================

CREATE TABLE authz.rulesets (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  id integer NOT NULL,
  name text NOT NULL,
  combinator text NOT NULL CHECK (combinator IN ('all', 'any')),
  PRIMARY KEY (tenant_id, id)
);

CREATE TABLE authz.rules (
  tenant_id text NOT NULL,
  ruleset_id integer NOT NULL,
  id integer NOT NULL,
  attribute text NOT NULL CHECK (attribute IN (
    'user',                -- a named set of people
    'department',          -- exactly these departments
    'department_subtree',  -- these departments or anything beneath them
    'location',
    'legal_entity',
    'employment_type',
    'employment_status',
    'manager',            -- reports directly to one of these people
    'team',
    'reports_to_viewer',  -- relative to whoever is asking, not to a fixed id
    'has_reports',        -- manages at least one person
    'leads_team',         -- leads at least one team
    'hired_on',
    'custom_field'        -- a tenant-defined field equals one of these values
  )),
  operator text NOT NULL CHECK (operator IN ('in', 'not_in', 'is_true', 'is_false', 'before', 'after')),
  int_values integer[] NOT NULL DEFAULT '{}',
  uuid_values uuid[] NOT NULL DEFAULT '{}',
  text_values text[] NOT NULL DEFAULT '{}',
  date_value date,
  field_id integer,
  PRIMARY KEY (tenant_id, ruleset_id, id),
  FOREIGN KEY (tenant_id, ruleset_id) REFERENCES authz.rulesets (tenant_id, id) ON DELETE CASCADE,
  FOREIGN KEY (tenant_id, field_id) REFERENCES app.employee_fields (tenant_id, id),
  CONSTRAINT rules_custom_field_needs_field
    CHECK ((attribute = 'custom_field') = (field_id IS NOT NULL)),
  CONSTRAINT rules_date_operators
    CHECK ((operator IN ('before', 'after')) = (attribute = 'hired_on')),
  CONSTRAINT rules_date_value
    CHECK ((attribute = 'hired_on') = (date_value IS NOT NULL))
);

-- ============================================================================
-- Roles as tenant data.
--
-- Nothing here is a PostgreSQL role. Two tenants may both have a role named
-- "HR Manager" and mean incompatible things by it, and neither needs a
-- deployment to say so. Evaluation treats every role identically: template_key
-- only records which starter role the tenant began from.
-- ============================================================================

CREATE TABLE authz.roles (
  tenant_id text NOT NULL REFERENCES authz.tenants,
  id integer NOT NULL,
  name text NOT NULL,
  template_key text CHECK (template_key IN ('admin', 'manager', 'team_lead', 'everyone', 'self')),
  active boolean NOT NULL DEFAULT true,
  -- Who holds the role, beyond the explicit assignments below. A ruleset here is
  -- how "every contractor in Berlin" becomes a role holder without anyone
  -- maintaining a list.
  assigned_ruleset_id integer,
  -- Whose data the role reaches. NULL means the relation alone decides.
  affected_ruleset_id integer,
  PRIMARY KEY (tenant_id, id),
  FOREIGN KEY (tenant_id, assigned_ruleset_id) REFERENCES authz.rulesets (tenant_id, id),
  FOREIGN KEY (tenant_id, affected_ruleset_id) REFERENCES authz.rulesets (tenant_id, id)
);

CREATE TABLE authz.role_assignments (
  tenant_id text NOT NULL,
  role_id integer NOT NULL,
  user_id uuid NOT NULL,
  active boolean NOT NULL DEFAULT true,
  PRIMARY KEY (tenant_id, role_id, user_id),
  FOREIGN KEY (tenant_id, role_id) REFERENCES authz.roles (tenant_id, id) ON DELETE CASCADE,
  FOREIGN KEY (tenant_id, user_id) REFERENCES authz.memberships (tenant_id, user_id)
);

-- The permission bundle: one row per (role, edge, data class).
CREATE TABLE authz.role_grants (
  tenant_id text NOT NULL,
  role_id integer NOT NULL,
  relation text NOT NULL REFERENCES authz.relations,
  resource text NOT NULL REFERENCES authz.resources,
  level authz.access_level NOT NULL,
  PRIMARY KEY (tenant_id, role_id, relation, resource),
  FOREIGN KEY (tenant_id, role_id) REFERENCES authz.roles (tenant_id, id) ON DELETE CASCADE
);

-- Per-field grants for tenant-defined fields. Same shape as role_grants, one
-- level deeper, because the tenant invented the field after deployment.
CREATE TABLE authz.role_field_grants (
  tenant_id text NOT NULL,
  role_id integer NOT NULL,
  relation text NOT NULL REFERENCES authz.relations,
  field_id integer NOT NULL,
  level authz.access_level NOT NULL,
  PRIMARY KEY (tenant_id, role_id, relation, field_id),
  FOREIGN KEY (tenant_id, role_id) REFERENCES authz.roles (tenant_id, id) ON DELETE CASCADE,
  FOREIGN KEY (tenant_id, field_id) REFERENCES app.employee_fields (tenant_id, id)
);

CREATE TABLE authz.role_capabilities (
  tenant_id text NOT NULL,
  role_id integer NOT NULL,
  capability text NOT NULL REFERENCES authz.capabilities,
  PRIMARY KEY (tenant_id, role_id, capability),
  FOREIGN KEY (tenant_id, role_id) REFERENCES authz.roles (tenant_id, id) ON DELETE CASCADE
);

RESET ROLE;


-- FILE 040_decide.sql
-- ============================================================================
-- The decision layer.
--
-- Every question the application can ask about access is answered here, in SQL,
-- once. The RLS policies in 060_policies.sql are thin: they call these functions.
-- Nothing above the database re-implements any part of this, which is the point --
-- a second implementation is what lets a list view and a detail view disagree.
--
-- All of these are SECURITY DEFINER because authz.* configuration is private:
-- a session must not be able to read the rules that constrain it, only be
-- constrained by them. They are owned by authz_internal, a role with no login and
-- no membership in any principal class. None of them accepts a caller-supplied
-- identity -- the acting user always comes from authz.user_id().
-- ============================================================================

SET ROLE demo_owner;

-- ---------------------------------------------------------------------------
-- Context. Set per transaction by the backend after it has authenticated the
-- request. A custom setting is not authentication; it is how an already-trusted
-- decision is handed to the database.
-- ---------------------------------------------------------------------------

CREATE FUNCTION authz.user_id() RETURNS uuid
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT nullif(current_setting('app.user_id', true), '')::uuid
$$;

CREATE FUNCTION authz.tenant_id() RETURNS text
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT nullif(current_setting('app.tenant_id', true), '')
$$;

CREATE FUNCTION authz.is_member(target_tenant text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT target_tenant = authz.tenant_id() AND EXISTS (
    SELECT 1 FROM authz.memberships m
    WHERE m.tenant_id = target_tenant AND m.user_id = authz.user_id() AND m.active
  )
$$;

CREATE FUNCTION authz.setting(key text) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT CASE key
    WHEN 'manager_compensation_access' THEN s.manager_compensation_access::text
    WHEN 'manager_reach' THEN s.manager_reach
    WHEN 'roles_affect_self' THEN s.roles_affect_self::text
    WHEN 'retain_terminated_visibility' THEN s.retain_terminated_visibility::text
    WHEN 'support_access' THEN s.support_access::text
  END
  FROM authz.tenant_settings s WHERE s.tenant_id = authz.tenant_id()
$$;

-- ---------------------------------------------------------------------------
-- The viewer -> subject edge set.
--
-- Two tenant settings shape which edges exist at all: manager_reach decides
-- whether the reporting subtree counts, and retain_terminated_visibility decides
-- whether a departure severs the reporting edges. Configuring the grants is then
-- a separate decision from whether the relationship is recognised.
-- ---------------------------------------------------------------------------

CREATE FUNCTION authz.relations_to(subject uuid) RETURNS text[]
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH viewer AS (SELECT authz.user_id() AS id, authz.tenant_id() AS tenant),
  subject_row AS (
    SELECT e.* FROM app.employees e, viewer v
    WHERE e.tenant_id = v.tenant AND e.user_id = subject
  ),
  -- A departure severs the reporting edges unless the tenant keeps them.
  manager_edges_visible AS (
    SELECT NOT EXISTS (SELECT 1 FROM subject_row WHERE employment_status = 'terminated')
           OR authz.setting('retain_terminated_visibility') = 'true' AS ok
  ),
  edges AS (
    SELECT 'self' AS key WHERE subject = (SELECT id FROM viewer)
    UNION ALL
    SELECT 'direct_report' FROM app.reporting_edges re, viewer v
    WHERE re.tenant_id = v.tenant AND re.manager_user_id = v.id
      AND re.report_user_id = subject AND re.depth = 1
      AND (SELECT ok FROM manager_edges_visible)
    UNION ALL
    SELECT 'indirect_report' FROM app.reporting_edges re, viewer v
    WHERE re.tenant_id = v.tenant AND re.manager_user_id = v.id
      AND re.report_user_id = subject AND re.depth > 1
      AND (SELECT ok FROM manager_edges_visible)
      AND authz.setting('manager_reach') = 'direct_and_indirect'
    UNION ALL
    SELECT 'team_lead' FROM viewer v
    WHERE subject <> v.id AND EXISTS (
      SELECT 1 FROM app.team_members lead
      JOIN app.team_members member
        ON member.tenant_id = lead.tenant_id AND member.team_id = lead.team_id
      WHERE lead.tenant_id = v.tenant AND lead.user_id = v.id AND lead.is_lead
        AND member.user_id = subject
    )
    UNION ALL
    SELECT 'team_member' FROM viewer v
    WHERE subject <> v.id AND EXISTS (
      SELECT 1 FROM app.team_members mine
      JOIN app.team_members theirs
        ON theirs.tenant_id = mine.tenant_id AND theirs.team_id = mine.team_id
      WHERE mine.tenant_id = v.tenant AND mine.user_id = v.id AND NOT mine.is_lead
        AND theirs.user_id = subject
    )
  )
  SELECT CASE
    -- Only members of the active tenant have any edge at all.
    WHEN NOT authz.is_member(authz.tenant_id()) THEN '{}'::text[]
    WHEN NOT EXISTS (SELECT 1 FROM authz.memberships m
                     WHERE m.tenant_id = authz.tenant_id() AND m.user_id = subject)
      THEN '{}'::text[]
    -- Nobody stands in no relation: absent a closer edge, the edge is "anyone else".
    WHEN NOT EXISTS (SELECT 1 FROM edges) THEN ARRAY['other']
    ELSE (SELECT array_agg(key) FROM edges)
  END
$$;

-- ---------------------------------------------------------------------------
-- The rule engine.
--
-- One rule, evaluated against one subject. Values arrive from typed array columns
-- and are compared with ordinary operators. Nothing is concatenated, so a stored
-- rule has no path by which it could become SQL -- the whole class of injection
-- that comes with assembling WHERE clauses in application code is absent rather
-- than defended against.
-- ---------------------------------------------------------------------------

CREATE FUNCTION authz.rule_matches(rule authz.rules, subject uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  -- The active tenant, never rule.tenant_id: a composite value can be built by a
  -- caller, and reading the tenant off it would make this a cross-tenant oracle.
  WITH e AS (
    SELECT * FROM app.employees
    WHERE tenant_id = authz.tenant_id() AND user_id = subject
  ),
  hit AS (
    SELECT CASE rule.attribute
      WHEN 'user' THEN subject = ANY (rule.uuid_values)
      WHEN 'department' THEN (SELECT e.department_id = ANY (rule.int_values) FROM e)
      WHEN 'department_subtree' THEN EXISTS (
        SELECT 1 FROM e
        JOIN app.departments d ON d.tenant_id = e.tenant_id AND d.id = e.department_id
        JOIN app.departments root
          ON root.tenant_id = e.tenant_id AND root.id = ANY (rule.int_values)
        WHERE d.path OPERATOR(public.<@) root.path
      )
      WHEN 'location' THEN (SELECT e.location_id = ANY (rule.int_values) FROM e)
      WHEN 'legal_entity' THEN (SELECT e.legal_entity_id = ANY (rule.int_values) FROM e)
      WHEN 'employment_type' THEN (SELECT e.employment_type = ANY (rule.text_values) FROM e)
      WHEN 'employment_status' THEN (SELECT e.employment_status = ANY (rule.text_values) FROM e)
      WHEN 'manager' THEN (SELECT e.manager_user_id = ANY (rule.uuid_values) FROM e)
      WHEN 'team' THEN EXISTS (
        SELECT 1 FROM app.team_members tm
        WHERE tm.tenant_id = authz.tenant_id() AND tm.user_id = subject
          AND tm.team_id = ANY (rule.int_values)
      )
      -- Relative to whoever is asking. The same stored rule means something
      -- different for every viewer, which a static grant cannot express.
      WHEN 'reports_to_viewer' THEN EXISTS (
        SELECT 1 FROM app.reporting_edges re
        WHERE re.tenant_id = authz.tenant_id() AND re.manager_user_id = authz.user_id()
          AND re.report_user_id = subject
      )
      -- Structural facts about the subject rather than an attribute value. These
      -- are what let "whoever manages somebody" be a role holder set that nobody
      -- maintains by hand: promote a person and the role follows on the next query.
      WHEN 'has_reports' THEN EXISTS (
        SELECT 1 FROM app.reporting_edges re
        WHERE re.tenant_id = authz.tenant_id() AND re.manager_user_id = subject
      )
      WHEN 'leads_team' THEN EXISTS (
        SELECT 1 FROM app.team_members tm
        WHERE tm.tenant_id = authz.tenant_id() AND tm.user_id = subject AND tm.is_lead
      )
      WHEN 'hired_on' THEN (
        SELECT CASE rule.operator
          WHEN 'before' THEN e.hired_on < rule.date_value
          WHEN 'after' THEN e.hired_on > rule.date_value
        END FROM e
      )
      WHEN 'custom_field' THEN EXISTS (
        SELECT 1 FROM app.employee_field_values v JOIN e ON e.id = v.employee_id
        WHERE v.tenant_id = authz.tenant_id() AND v.field_id = rule.field_id
          AND v.value = ANY (rule.text_values)
      )
    END AS matched
  )
  SELECT CASE
    -- A subject with no employee record in this tenant matches no rule.
    WHEN NOT EXISTS (SELECT 1 FROM e) THEN false
    WHEN rule.operator IN ('not_in', 'is_false')
      THEN NOT coalesce((SELECT matched FROM hit), false)
    ELSE coalesce((SELECT matched FROM hit), false)
  END
$$;

-- An 'all' ruleset with no rules yields NULL from bool_and and therefore false:
-- an unfinished segment grants nothing rather than everything.
CREATE FUNCTION authz.ruleset_matches(target_ruleset integer, subject uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT CASE
    WHEN target_ruleset IS NULL THEN true
    WHEN (SELECT rs.combinator FROM authz.rulesets rs
          WHERE rs.tenant_id = authz.tenant_id() AND rs.id = target_ruleset) = 'any'
      THEN coalesce((SELECT bool_or(authz.rule_matches(r, subject)) FROM authz.rules r
                     WHERE r.tenant_id = authz.tenant_id() AND r.ruleset_id = target_ruleset), false)
    ELSE coalesce((SELECT bool_and(authz.rule_matches(r, subject)) FROM authz.rules r
                   WHERE r.tenant_id = authz.tenant_id() AND r.ruleset_id = target_ruleset), false)
  END
$$;

-- ---------------------------------------------------------------------------
-- Which roles the viewer holds. Either named explicitly, or matched by a
-- ruleset -- so "every contractor in Berlin holds this role" needs no list that
-- somebody has to remember to update when a contractor moves.
-- ---------------------------------------------------------------------------

CREATE FUNCTION authz.held_roles() RETURNS SETOF integer
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT r.id FROM authz.roles r
  WHERE r.tenant_id = authz.tenant_id() AND r.active
    AND authz.is_member(r.tenant_id)
    AND (
      EXISTS (
        SELECT 1 FROM authz.role_assignments ra
        WHERE ra.tenant_id = r.tenant_id AND ra.role_id = r.id
          AND ra.user_id = authz.user_id() AND ra.active
      )
      OR (r.assigned_ruleset_id IS NOT NULL
          AND authz.ruleset_matches(r.assigned_ruleset_id, authz.user_id()))
    )
$$;

CREATE FUNCTION authz.has_capability(target_capability text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT 1 FROM authz.role_capabilities rc
    WHERE rc.tenant_id = authz.tenant_id()
      AND rc.role_id IN (SELECT authz.held_roles())
      AND rc.capability = target_capability
  )
$$;

-- ---------------------------------------------------------------------------
-- The access level the viewer has on one data class of one subject.
--
-- Highest wins across every role held: roles add up, they do not override each
-- other. Two constraints narrow the result afterwards, and both are tenant
-- settings rather than grants, because an organisation wants them to hold no
-- matter how a role was configured:
--
--   manager_compensation_access  a global veto on pay reaching line managers
--   roles_affect_self            whether a segment role covers its own holder
-- ---------------------------------------------------------------------------

CREATE FUNCTION authz.user_level(subject uuid, target_resource text) RETURNS smallint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH edges AS (SELECT authz.relations_to(subject) AS keys)
  SELECT coalesce(max(g.level), 0)::smallint
  FROM authz.roles r
  JOIN authz.role_grants g ON g.tenant_id = r.tenant_id AND g.role_id = r.id
  CROSS JOIN edges
  WHERE r.tenant_id = authz.tenant_id()
    AND r.id IN (SELECT authz.held_roles())
    AND g.resource = target_resource
    AND g.level > 0
    -- An empty edge set means the subject is not a member of the active tenant, and
    -- the 'any' relation must not be read as "any person in the database". Requiring
    -- an edge is what keeps a tenant-wide grant tenant-wide: every member has at
    -- least the 'other' edge, and a non-member has none.
    AND cardinality(edges.keys) > 0
    AND (g.relation = 'any' OR g.relation = ANY (edges.keys))
    AND (r.affected_ruleset_id IS NULL OR authz.ruleset_matches(r.affected_ruleset_id, subject))
    -- A role scoped by a segment does not reach its own holder unless the tenant says so.
    AND (subject <> authz.user_id() OR r.affected_ruleset_id IS NULL
         OR authz.setting('roles_affect_self') = 'true')
    -- Organisation-wide veto: pay never reaches a line manager through the
    -- reporting line while this is off, however the role was configured.
    AND NOT (target_resource = 'compensation'
             AND g.relation IN ('direct_report', 'indirect_report')
             AND authz.setting('manager_compensation_access') = 'false')
$$;

-- Some data classes are not about a particular person: a vacancy has no subject
-- employee. Those are granted with relation 'any', which reads as tenant-wide.
CREATE FUNCTION authz.tenant_level(target_resource text) RETURNS smallint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT coalesce(max(g.level), 0)::smallint
  FROM authz.role_grants g
  WHERE g.tenant_id = authz.tenant_id()
    AND g.role_id IN (SELECT authz.held_roles())
    AND g.resource = target_resource
    AND g.relation = 'any'
$$;

CREATE FUNCTION authz.employee_level(target_tenant text, target_employee integer, target_resource text)
RETURNS smallint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT coalesce((
    SELECT authz.user_level(e.user_id, target_resource) FROM app.employees e
    WHERE e.tenant_id = target_tenant AND e.id = target_employee
      AND target_tenant = authz.tenant_id()
  ), 0)::smallint
$$;

-- Per-field access for tenant-defined fields. Same shape one level down: the
-- field is a row, so a grant on it is a row too.
CREATE FUNCTION authz.field_level(subject uuid, target_field integer) RETURNS smallint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  WITH edges AS (SELECT authz.relations_to(subject) AS keys)
  SELECT coalesce(max(g.level), 0)::smallint
  FROM authz.roles r
  JOIN authz.role_field_grants g ON g.tenant_id = r.tenant_id AND g.role_id = r.id
  CROSS JOIN edges
  WHERE r.tenant_id = authz.tenant_id()
    AND r.id IN (SELECT authz.held_roles())
    AND g.field_id = target_field
    AND g.level > 0
    AND cardinality(edges.keys) > 0
    AND (g.relation = 'any' OR g.relation = ANY (edges.keys))
    AND (r.affected_ruleset_id IS NULL OR authz.ruleset_matches(r.affected_ruleset_id, subject))
    AND (subject <> authz.user_id() OR r.affected_ruleset_id IS NULL
         OR authz.setting('roles_affect_self') = 'true')
$$;

CREATE FUNCTION authz.employee_field_level(target_tenant text, target_employee integer, target_field integer)
RETURNS smallint
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT coalesce((
    SELECT authz.field_level(e.user_id, target_field) FROM app.employees e
    WHERE e.tenant_id = target_tenant AND e.id = target_employee
      AND target_tenant = authz.tenant_id()
  ), 0)::smallint
$$;

RESET ROLE;

-- The helpers run as their owner, so the owner decides what they can reach. Handing
-- them to authz_internal keeps that authority away from the role that owns and can
-- write the tables they read.
DO $$
DECLARE fn text;
BEGIN
  FOR fn IN
    SELECT format('%I(%s)', p.proname, pg_get_function_identity_arguments(p.oid))
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'authz'
  LOOP
    EXECUTE format('ALTER FUNCTION authz.%s OWNER TO authz_internal', fn);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- What the decision layer exposes.
--
-- An RLS policy expression is evaluated with the privileges of the session that
-- triggered it, so every function a policy names must be executable by the
-- principal class -- this is not optional plumbing, it is part of the boundary.
-- The inner helpers are a different matter: they are only ever called from inside
-- a SECURITY DEFINER body, where privileges are checked against authz_internal,
-- so application classes get no EXECUTE on them at all.
--
-- That distinction matters. authz.rule_matches takes an authz.rules composite,
-- and a caller able to build one could ask "does this person match this arbitrary
-- predicate?" about anyone -- an oracle over department, location, hire date and
-- custom field values that no policy would allow reading directly. Keeping it
-- private is the difference between a rule engine and a disclosure channel.
-- ---------------------------------------------------------------------------

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA authz FROM PUBLIC;

-- The kernel reads whatever it must in order to decide. Explicit, and narrow:
-- it never needs the sensitive tables it protects, only the structure and the rules.
GRANT SELECT ON
  authz.memberships, authz.tenant_settings, authz.roles, authz.role_assignments,
  authz.role_grants, authz.role_field_grants, authz.role_capabilities,
  authz.rulesets, authz.rules
  TO authz_internal;
GRANT SELECT ON
  app.employees, app.departments, app.team_members, app.reporting_edges,
  app.employee_field_values
  TO authz_internal;

DO $$
DECLARE
  api text;
  cls text;
BEGIN
  FOREACH api IN ARRAY ARRAY[
    'user_id()', 'tenant_id()', 'is_member(text)', 'setting(text)',
    'relations_to(uuid)', 'held_roles()', 'has_capability(text)',
    'user_level(uuid,text)', 'employee_level(text,integer,text)',
    'field_level(uuid,integer)', 'employee_field_level(text,integer,integer)'
  ] LOOP
    FOREACH cls IN ARRAY ARRAY['authenticated', 'external_user', 'service_account'] LOOP
      EXECUTE format('GRANT EXECUTE ON FUNCTION authz.%s TO %I', api, cls);
    END LOOP;
  END LOOP;
END $$;

GRANT EXECUTE ON FUNCTION authz.tenant_id() TO anonymous, platform_support;
GRANT EXECUTE ON FUNCTION authz.setting(text) TO platform_support;


-- FILE 050_closure.sql
-- The reporting line is a graph, but a policy must not walk it per row. The
-- transitive closure is materialised instead, so "is this person somewhere below
-- me?" is an index lookup. A trigger keeps it true, which means no application
-- code can forget to maintain it -- the same argument as for the policies
-- themselves, applied to the data they read.
SET ROLE demo_owner;

CREATE FUNCTION app.rebuild_reporting_edges(target_tenant text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  DELETE FROM app.reporting_edges WHERE tenant_id = target_tenant;
  INSERT INTO app.reporting_edges (tenant_id, manager_user_id, report_user_id, depth)
  WITH RECURSIVE chain AS (
    SELECT e.manager_user_id, e.user_id AS report_user_id, 1 AS depth
    FROM app.employees e
    WHERE e.tenant_id = target_tenant AND e.manager_user_id IS NOT NULL
    UNION ALL
    -- depth is bounded so a reporting cycle introduced by bad data terminates
    -- instead of spinning; the closure is then simply incomplete, never hung.
    SELECT m.manager_user_id, c.report_user_id, c.depth + 1
    FROM chain c
    JOIN app.employees m ON m.tenant_id = target_tenant AND m.user_id = c.manager_user_id
    WHERE m.manager_user_id IS NOT NULL AND c.depth < 32
  )
  SELECT target_tenant, manager_user_id, report_user_id, min(depth)
  FROM chain
  GROUP BY manager_user_id, report_user_id;
END $$;

-- Rebuilding one tenant per change is ample at this scale and obviously correct.
-- A production system would maintain the closure incrementally; the trigger is
-- the part worth copying, not the rebuild.
CREATE FUNCTION app.reporting_edges_sync() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM app.rebuild_reporting_edges(coalesce(NEW.tenant_id, OLD.tenant_id));
  RETURN NULL;
END $$;

CREATE TRIGGER employees_reporting_edges
AFTER INSERT OR DELETE OR UPDATE OF manager_user_id, employment_status ON app.employees
FOR EACH ROW EXECUTE FUNCTION app.reporting_edges_sync();

RESET ROLE;
ALTER FUNCTION app.rebuild_reporting_edges(text) OWNER TO authz_internal;
ALTER FUNCTION app.reporting_edges_sync() OWNER TO authz_internal;
GRANT INSERT, DELETE, SELECT ON app.reporting_edges TO authz_internal;


-- FILE 060_grants.sql
-- ============================================================================
-- The statement envelope.
--
-- Grants answer a question RLS cannot: may a session of this principal class
-- MENTION this relation and this column at all? That distinction is the reason to
-- keep both mechanisms. A missing grant fails the statement with SQLSTATE 42501
-- before any row is considered; a policy that admits nothing returns an empty
-- result. "You asked something you are not allowed to ask" and "there is nothing
-- here for you" are different facts, and conflating them is how a UI ends up
-- showing an empty table where it should show an error, or vice versa.
--
-- Because a principal class means the same thing in every tenant, the envelope is
-- fixed at deploy time. Everything a tenant can reconfigure is inside it.
-- ============================================================================

GRANT USAGE ON SCHEMA app, authz
  TO anonymous, authenticated, external_user, service_account, platform_support;

-- ---------------------------------------------------------------------------
-- anonymous: a visitor who has not signed in. Public documents and the job board.
-- ---------------------------------------------------------------------------
GRANT SELECT ON app.documents TO anonymous;
GRANT SELECT (tenant_id, id, title, department_id, status) ON app.vacancies TO anonymous;

-- ---------------------------------------------------------------------------
-- directory_reader: the shared read envelope for principals who work here.
-- Structure only. Nothing sensitive travels through this role.
-- ---------------------------------------------------------------------------
GRANT SELECT (id, display_name) ON app.users TO directory_reader;
GRANT SELECT ON app.employees, app.departments, app.locations, app.legal_entities,
  app.teams, app.team_members, app.employee_fields TO directory_reader;
GRANT SELECT ON authz.memberships, authz.tenant_settings TO directory_reader;

-- ---------------------------------------------------------------------------
-- authenticated: a signed-in member of some tenant. The widest envelope, and
-- still narrower than the tenant can configure: every sensitive table is readable
-- here, which is precisely why the row decision has to be good.
-- ---------------------------------------------------------------------------
GRANT SELECT (email) ON app.users TO authenticated;
GRANT UPDATE (display_name) ON app.users TO authenticated;
GRANT SELECT ON app.employee_compensations, app.employee_terminations,
  app.emergency_contacts, app.employee_field_values, app.documents,
  app.vacancies, app.applicants, app.applicant_salary_expectations TO authenticated;

GRANT INSERT (tenant_id, id, user_id, department_id, location_id, legal_entity_id,
              manager_user_id, employment_type, employment_status, hired_on),
      UPDATE (department_id, location_id, legal_entity_id, manager_user_id,
              employment_type, employment_status, terminated_on)
  ON app.employees TO authenticated;
GRANT INSERT (tenant_id, id, name, parent_id, path), UPDATE (name)
  ON app.departments TO authenticated;
GRANT INSERT (tenant_id, employee_id, salary, currency, effective_from),
      UPDATE (salary, currency, effective_from)
  ON app.employee_compensations TO authenticated;
GRANT INSERT (tenant_id, employee_id, reason, note), UPDATE (reason, note)
  ON app.employee_terminations TO authenticated;
GRANT INSERT (tenant_id, employee_id, id, name, phone, relationship),
      UPDATE (name, phone, relationship), DELETE
  ON app.emergency_contacts TO authenticated;
GRANT INSERT (tenant_id, employee_id, field_id, value), UPDATE (value)
  ON app.employee_field_values TO authenticated;
GRANT INSERT (tenant_id, id, owner_user_id, department_id, classification, title),
      UPDATE (title, classification), DELETE
  ON app.documents TO authenticated;
GRANT INSERT (tenant_id, id, title, department_id, status), UPDATE (title, status)
  ON app.vacancies TO authenticated;
GRANT INSERT (tenant_id, id, vacancy_id, full_name, email, stage, owner_user_id),
      UPDATE (stage, owner_user_id)
  ON app.applicants TO authenticated;
GRANT INSERT (tenant_id, applicant_id, amount, currency), UPDATE (amount, currency)
  ON app.applicant_salary_expectations TO authenticated;

GRANT UPDATE (manager_compensation_access, manager_reach, roles_affect_self,
              retain_terminated_visibility)
  ON authz.tenant_settings TO authenticated;
-- support_access is deliberately absent: whether the vendor may look is not a
-- setting the tenant's own UI writes through this path.

-- A tenant administrator configures authorisation by writing rows. The
-- configuration is protected by the very mechanism it configures, so "can I edit
-- roles?" and "whose roles can I edit?" are answered in the same place as
-- everything else, and a tenant admin cannot reach across the boundary.
GRANT SELECT, INSERT, UPDATE, DELETE ON
  authz.roles, authz.role_assignments, authz.role_grants, authz.role_field_grants,
  authz.role_capabilities, authz.rulesets, authz.rules TO authenticated;
GRANT SELECT ON authz.relations, authz.resources, authz.capabilities, authz.tenants
  TO authenticated, external_user, service_account, platform_support;

-- ---------------------------------------------------------------------------
-- external_user: an agency recruiter or other outside collaborator. This is the
-- clearest payoff of keeping classes generic. There is no grant here on any
-- employee table, so "show me the salaries" is not a query that returns nothing --
-- it is a query that cannot be parsed into a plan. No tenant setting, no
-- misconfigured role, and no forgotten WHERE clause can widen this.
-- ---------------------------------------------------------------------------
GRANT SELECT (id, display_name) ON app.users TO external_user;
GRANT SELECT ON app.vacancies, app.applicants TO external_user;
GRANT UPDATE (stage) ON app.applicants TO external_user;

-- ---------------------------------------------------------------------------
-- service_account: a machine principal for an integration. Holds tenant roles
-- like anyone else, so its row access is configured, not hard-coded. What is
-- hard-coded is the shape: a payroll integration writes pay and reads structure,
-- and has DELETE on nothing at all.
-- ---------------------------------------------------------------------------
GRANT SELECT, INSERT (tenant_id, employee_id, salary, currency, effective_from),
      UPDATE (salary, currency, effective_from)
  ON app.employee_compensations TO service_account;
GRANT SELECT ON app.employee_field_values TO service_account;

-- ---------------------------------------------------------------------------
-- platform_support: the vendor's own staff, debugging a tenant's configuration.
-- Every authorisation table, and not one row of anybody's personal data -- no
-- grant on app.users, app.employees, pay, custom field values or documents. The
-- support boundary is structural rather than a promise about what someone opens.
-- ---------------------------------------------------------------------------
GRANT SELECT ON authz.memberships, authz.tenant_settings, authz.roles,
  authz.role_assignments, authz.role_grants, authz.role_field_grants,
  authz.role_capabilities, authz.rulesets, authz.rules TO platform_support;
GRANT SELECT ON app.departments, app.locations, app.legal_entities,
  app.employee_fields, app.teams TO platform_support;

-- ---------------------------------------------------------------------------
-- credential_reader holds the password_hash grant and is granted to nobody. The
-- withholding is therefore a catalog fact the matrix can show, rather than an
-- absence a reader has to infer. SELECT * from any web session fails on it.
-- ---------------------------------------------------------------------------
GRANT SELECT (password_hash) ON app.users TO credential_reader;

-- ---------------------------------------------------------------------------
-- lab_inspector renders the UI. Configuration and structure, never personal data
-- beyond the names needed to populate a context selector.
-- ---------------------------------------------------------------------------
GRANT USAGE ON SCHEMA app, authz TO lab_inspector;
GRANT SELECT (id, display_name) ON app.users TO lab_inspector;
GRANT SELECT ON authz.tenants, authz.memberships, authz.tenant_settings,
  authz.relations, authz.resources, authz.capabilities, authz.roles,
  authz.role_assignments, authz.role_grants, authz.role_field_grants,
  authz.role_capabilities, authz.rulesets, authz.rules TO lab_inspector;
GRANT SELECT ON app.departments, app.locations, app.legal_entities, app.teams,
  app.team_members, app.employee_fields TO lab_inspector;


-- FILE 070_policies.sql
-- ============================================================================
-- Row level security.
--
-- Every policy below is a call into 040_decide.sql. That is the whole design: the
-- interesting logic exists once, and the policies attach it to the tables. Read
-- down this file and you have read the complete set of row rules in the system --
-- there is nowhere else for one to hide, and no query anyone writes later can
-- omit one.
--
-- Two patterns recur:
--
--   A RESTRICTIVE tenant fence is AND-ed with every permissive policy on the same
--   table. Adding a broad permissive policy later cannot OR its way past tenant
--   isolation, so the worst a future mistake can do is over-share inside one
--   tenant rather than across all of them.
--
--   USING filters the rows a statement may see or change; WITH CHECK validates the
--   rows it proposes. Both are stated, so a member cannot move a row out of their
--   own reach -- writing a value you would not be allowed to read back is denied.
-- ============================================================================

SET ROLE demo_owner;

-- The vocabulary tables hold no tenant data, and RLS is enabled on them anyway so
-- that "every table in app and authz has row security" is an invariant with no
-- exceptions to remember. Their policy says, explicitly, that anyone may read them.
ALTER TABLE authz.relations ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.resources ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.capabilities ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.tenant_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.role_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.role_grants ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.role_field_grants ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.role_capabilities ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.rulesets ENABLE ROW LEVEL SECURITY;
ALTER TABLE authz.rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.employees ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.legal_entities ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.team_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.employee_compensations ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.employee_terminations ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.emergency_contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.employee_fields ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.employee_field_values ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.vacancies ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.applicants ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.applicant_salary_expectations ENABLE ROW LEVEL SECURITY;
ALTER TABLE app.reporting_edges ENABLE ROW LEVEL SECURITY;

-- ---------------------------------------------------------------------------
-- Tenancy. app.users is global: a person can belong to several tenants under one
-- identity, so there is no tenant column to fence on. Membership stands in for it.
-- ---------------------------------------------------------------------------

CREATE POLICY vocabulary_readable ON authz.relations FOR SELECT
  TO authenticated, external_user, service_account, platform_support, lab_inspector USING (true);
CREATE POLICY vocabulary_readable ON authz.resources FOR SELECT
  TO authenticated, external_user, service_account, platform_support, lab_inspector USING (true);
CREATE POLICY vocabulary_readable ON authz.capabilities FOR SELECT
  TO authenticated, external_user, service_account, platform_support, lab_inspector USING (true);

CREATE POLICY tenants_own ON authz.tenants FOR SELECT
  TO authenticated, external_user, service_account
  USING (authz.is_member(id));
CREATE POLICY tenants_support ON authz.tenants FOR SELECT TO platform_support
  USING (id = authz.tenant_id() AND authz.setting('support_access') = 'true');
CREATE POLICY tenants_inspector ON authz.tenants FOR SELECT TO lab_inspector USING (true);

CREATE POLICY memberships_fence ON authz.memberships AS RESTRICTIVE FOR ALL
  TO authenticated, external_user, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY memberships_own_tenant ON authz.memberships FOR SELECT
  TO authenticated, service_account
  USING (true);
CREATE POLICY memberships_support ON authz.memberships FOR SELECT TO platform_support
  USING (tenant_id = authz.tenant_id() AND authz.setting('support_access') = 'true');
CREATE POLICY memberships_inspector ON authz.memberships FOR SELECT TO lab_inspector USING (true);

CREATE POLICY settings_fence ON authz.tenant_settings AS RESTRICTIVE FOR ALL
  TO authenticated, external_user, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY settings_read ON authz.tenant_settings FOR SELECT
  TO authenticated, service_account USING (true);
CREATE POLICY settings_manage ON authz.tenant_settings FOR UPDATE TO authenticated
  USING (authz.has_capability('settings_manage'))
  WITH CHECK (authz.has_capability('settings_manage'));
CREATE POLICY settings_support ON authz.tenant_settings FOR SELECT TO platform_support
  USING (tenant_id = authz.tenant_id() AND authz.setting('support_access') = 'true');
CREATE POLICY settings_inspector ON authz.tenant_settings FOR SELECT TO lab_inspector USING (true);

-- ---------------------------------------------------------------------------
-- The authorisation configuration, protected by itself.
--
-- A tenant administrator holding roles_manage writes these rows directly. Two
-- things follow that are worth noticing: the fence means no administrator can
-- read or touch another tenant's configuration even though they share the tables,
-- and a member without the capability sees zero rows rather than an error -- the
-- rules constraining them are not merely unwritable but invisible.
-- ---------------------------------------------------------------------------

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['roles', 'role_assignments', 'role_grants',
                           'role_field_grants', 'role_capabilities', 'rulesets', 'rules'] LOOP
    EXECUTE format($f$
      CREATE POLICY config_fence ON authz.%1$I AS RESTRICTIVE FOR ALL
        TO authenticated, external_user, service_account
        USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
      CREATE POLICY config_manage ON authz.%1$I FOR ALL TO authenticated
        USING (authz.has_capability('roles_manage'))
        WITH CHECK (authz.has_capability('roles_manage'));
      CREATE POLICY config_support ON authz.%1$I FOR SELECT TO platform_support
        USING (tenant_id = authz.tenant_id() AND authz.setting('support_access') = 'true');
      CREATE POLICY config_inspector ON authz.%1$I FOR SELECT TO lab_inspector USING (true);
    $f$, t);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- People. Identity visibility is the 'profile' resource; the employment record is
-- 'job'. They are separate on purpose: a tenant can show the directory while
-- hiding where people sit, or the reverse.
-- ---------------------------------------------------------------------------

CREATE POLICY users_visible ON app.users FOR SELECT TO authenticated, service_account
  USING (authz.user_level(id, 'profile') >= 1);
CREATE POLICY users_self_update ON app.users FOR UPDATE TO authenticated
  USING (id = authz.user_id()) WITH CHECK (id = authz.user_id());
-- An outside collaborator sees exactly one identity: their own.
CREATE POLICY users_external_self ON app.users FOR SELECT TO external_user
  USING (id = authz.user_id());
CREATE POLICY users_inspector ON app.users FOR SELECT TO lab_inspector USING (true);

CREATE POLICY employees_fence ON app.employees AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY employees_read ON app.employees FOR SELECT TO authenticated, service_account
  USING (authz.employee_level(tenant_id, id, 'job') >= 1);
-- A new row has no subject level yet, so creation is a capability question.
CREATE POLICY employees_create ON app.employees FOR INSERT TO authenticated
  WITH CHECK (authz.has_capability('employees_create'));
-- The WITH CHECK here names manager_user_id directly, and that is deliberate.
-- authz.employee_level looks the employee up by id, and a STABLE function reads the
-- statement's snapshot -- so it answers about the row as it WAS, which makes it
-- useless for validating a change to the very column the decision depends on.
-- Without the second clause a manager could reassign a report to somebody else and
-- the check would still pass, because it would re-derive the old reporting line.
-- Any predicate meant to constrain a proposed row has to read that row's columns.
CREATE POLICY employees_edit ON app.employees FOR UPDATE TO authenticated
  USING (authz.employee_level(tenant_id, id, 'job') >= 2)
  WITH CHECK (
    authz.employee_level(tenant_id, id, 'job') >= 2
    AND (
      manager_user_id = authz.user_id()
      OR authz.has_capability('employees_create')
      OR authz.user_level(manager_user_id, 'job') >= 2
    )
  );

-- ---------------------------------------------------------------------------
-- Structure. Visible to anyone who works here; changed only with the capability.
-- ---------------------------------------------------------------------------

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['locations', 'legal_entities', 'teams', 'employee_fields'] LOOP
    EXECUTE format($f$
      CREATE POLICY structure_fence ON app.%1$I AS RESTRICTIVE FOR ALL
        TO authenticated, service_account
        USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
      CREATE POLICY structure_read ON app.%1$I FOR SELECT
        TO authenticated, service_account USING (true);
      CREATE POLICY structure_support ON app.%1$I FOR SELECT TO platform_support
        USING (tenant_id = authz.tenant_id() AND authz.setting('support_access') = 'true');
      CREATE POLICY structure_inspector ON app.%1$I FOR SELECT TO lab_inspector USING (true);
    $f$, t);
  END LOOP;
END $$;

CREATE POLICY departments_fence ON app.departments AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY departments_read ON app.departments FOR SELECT
  TO authenticated, service_account USING (true);
CREATE POLICY departments_manage ON app.departments FOR ALL TO authenticated
  USING (authz.has_capability('departments_manage'))
  WITH CHECK (authz.has_capability('departments_manage'));
CREATE POLICY departments_support ON app.departments FOR SELECT TO platform_support
  USING (tenant_id = authz.tenant_id() AND authz.setting('support_access') = 'true');
CREATE POLICY departments_inspector ON app.departments FOR SELECT TO lab_inspector USING (true);

CREATE POLICY team_members_fence ON app.team_members AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY team_members_read ON app.team_members FOR SELECT
  TO authenticated, service_account USING (true);
CREATE POLICY team_members_inspector ON app.team_members FOR SELECT TO lab_inspector USING (true);

-- The closure is kernel data. No principal class has a grant on it; RLS is
-- enabled with no policy so that even a mistaken future grant admits nothing.
-- authz_internal reads it as the definer of authz.relations_to.

-- ---------------------------------------------------------------------------
-- Sensitive data classes. Each is one line, because splitting the tables is what
-- did the work: the question "may I see this person's pay?" is already a question
-- about a row, so the policy has nothing left to do but ask it.
-- ---------------------------------------------------------------------------

CREATE POLICY compensations_fence ON app.employee_compensations AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY compensations_read ON app.employee_compensations FOR SELECT
  TO authenticated, service_account
  USING (authz.employee_level(tenant_id, employee_id, 'compensation') >= 1);
CREATE POLICY compensations_write ON app.employee_compensations FOR INSERT
  TO authenticated, service_account
  WITH CHECK (authz.has_capability('compensation_manage')
              AND authz.employee_level(tenant_id, employee_id, 'compensation') >= 2);
CREATE POLICY compensations_edit ON app.employee_compensations FOR UPDATE
  TO authenticated, service_account
  USING (authz.employee_level(tenant_id, employee_id, 'compensation') >= 2)
  WITH CHECK (authz.employee_level(tenant_id, employee_id, 'compensation') >= 2);

CREATE POLICY terminations_fence ON app.employee_terminations AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY terminations_read ON app.employee_terminations FOR SELECT TO authenticated
  USING (authz.employee_level(tenant_id, employee_id, 'termination') >= 1);
CREATE POLICY terminations_write ON app.employee_terminations FOR INSERT TO authenticated
  WITH CHECK (authz.employee_level(tenant_id, employee_id, 'termination') >= 2);
CREATE POLICY terminations_edit ON app.employee_terminations FOR UPDATE TO authenticated
  USING (authz.employee_level(tenant_id, employee_id, 'termination') >= 2)
  WITH CHECK (authz.employee_level(tenant_id, employee_id, 'termination') >= 2);

CREATE POLICY contacts_fence ON app.emergency_contacts AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY contacts_read ON app.emergency_contacts FOR SELECT TO authenticated
  USING (authz.employee_level(tenant_id, employee_id, 'emergency_contact') >= 1);
CREATE POLICY contacts_write ON app.emergency_contacts FOR ALL TO authenticated
  USING (authz.employee_level(tenant_id, employee_id, 'emergency_contact') >= 2)
  WITH CHECK (authz.employee_level(tenant_id, employee_id, 'emergency_contact') >= 2);

-- ---------------------------------------------------------------------------
-- Tenant-defined fields. The grant is per (role, edge, field) and the value is
-- per (employee, field), so one policy expresses a matrix that no fixed set of
-- columns or PostgreSQL roles could have been written to cover -- the tenant
-- invented the field after this file was deployed.
-- ---------------------------------------------------------------------------

CREATE POLICY field_values_fence ON app.employee_field_values AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY field_values_read ON app.employee_field_values FOR SELECT
  TO authenticated, service_account
  USING (authz.employee_field_level(tenant_id, employee_id, field_id) >= 1);
CREATE POLICY field_values_write ON app.employee_field_values FOR INSERT TO authenticated
  WITH CHECK (authz.employee_field_level(tenant_id, employee_id, field_id) >= 2);
CREATE POLICY field_values_edit ON app.employee_field_values FOR UPDATE TO authenticated
  USING (authz.employee_field_level(tenant_id, employee_id, field_id) >= 2)
  WITH CHECK (authz.employee_field_level(tenant_id, employee_id, field_id) >= 2);

-- ---------------------------------------------------------------------------
-- Documents. Access combines ownership, a classification on the row itself, and
-- the 'documents' level on whoever owns it -- three different kinds of input in
-- one predicate, which is the sort of condition that gets forgotten when it lives
-- in a controller.
-- ---------------------------------------------------------------------------

CREATE POLICY documents_fence ON app.documents AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY documents_read ON app.documents FOR SELECT TO authenticated
  USING (owner_user_id = authz.user_id()
         OR classification = 'public'
         OR (classification = 'internal' AND authz.user_level(owner_user_id, 'documents') >= 1)
         OR (classification = 'confidential' AND authz.user_level(owner_user_id, 'documents') >= 2));
CREATE POLICY documents_own_insert ON app.documents FOR INSERT TO authenticated
  WITH CHECK (owner_user_id = authz.user_id());
CREATE POLICY documents_own_update ON app.documents FOR UPDATE TO authenticated
  USING (owner_user_id = authz.user_id() OR authz.user_level(owner_user_id, 'documents') >= 2)
  WITH CHECK (owner_user_id = authz.user_id() OR authz.user_level(owner_user_id, 'documents') >= 2);
CREATE POLICY documents_own_delete ON app.documents FOR DELETE TO authenticated
  USING (owner_user_id = authz.user_id() OR authz.user_level(owner_user_id, 'documents') >= 2);
-- A visitor has no membership, so the fence above would exclude them; anonymous
-- carries its own explicit tenant check instead.
CREATE POLICY documents_anonymous ON app.documents FOR SELECT TO anonymous
  USING (tenant_id = authz.tenant_id() AND classification = 'public');

-- ---------------------------------------------------------------------------
-- Recruitment. A vacancy has no subject employee, so its grants are tenant-wide
-- (relation 'any'). The external collaborator reaches exactly the candidates
-- assigned to them, and the expectations table they have no grant on at all.
-- ---------------------------------------------------------------------------

CREATE POLICY vacancies_fence ON app.vacancies AS RESTRICTIVE FOR ALL
  TO authenticated, external_user, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY vacancies_read ON app.vacancies FOR SELECT TO authenticated
  USING (authz.tenant_level('recruitment') >= 1);
CREATE POLICY vacancies_manage ON app.vacancies FOR ALL TO authenticated
  USING (authz.has_capability('recruitment_manage'))
  WITH CHECK (authz.has_capability('recruitment_manage'));
CREATE POLICY vacancies_external ON app.vacancies FOR SELECT TO external_user
  USING (EXISTS (SELECT 1 FROM app.applicants a
                 WHERE a.tenant_id = vacancies.tenant_id AND a.vacancy_id = vacancies.id
                   AND a.owner_user_id = authz.user_id()));
CREATE POLICY vacancies_public ON app.vacancies FOR SELECT TO anonymous
  USING (tenant_id = authz.tenant_id() AND status = 'published');

CREATE POLICY applicants_fence ON app.applicants AS RESTRICTIVE FOR ALL
  TO authenticated, external_user, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY applicants_read ON app.applicants FOR SELECT TO authenticated
  USING (authz.tenant_level('recruitment') >= 1);
CREATE POLICY applicants_manage ON app.applicants FOR ALL TO authenticated
  USING (authz.has_capability('recruitment_manage'))
  WITH CHECK (authz.has_capability('recruitment_manage'));
CREATE POLICY applicants_external ON app.applicants FOR SELECT TO external_user
  USING (owner_user_id = authz.user_id());
CREATE POLICY applicants_external_stage ON app.applicants FOR UPDATE TO external_user
  USING (owner_user_id = authz.user_id()) WITH CHECK (owner_user_id = authz.user_id());

CREATE POLICY expectations_fence ON app.applicant_salary_expectations AS RESTRICTIVE FOR ALL
  TO authenticated, service_account
  USING (authz.is_member(tenant_id)) WITH CHECK (authz.is_member(tenant_id));
CREATE POLICY expectations_read ON app.applicant_salary_expectations FOR SELECT TO authenticated
  USING (authz.tenant_level('applicant_salary') >= 1);
CREATE POLICY expectations_manage ON app.applicant_salary_expectations FOR ALL TO authenticated
  USING (authz.tenant_level('applicant_salary') >= 2)
  WITH CHECK (authz.tenant_level('applicant_salary') >= 2);

RESET ROLE;


-- FILE 080_seed.sql
-- ============================================================================
-- Three tenants that disagree.
--
-- The point of the seed is that one deployment, one set of PostgreSQL roles and
-- one set of policies produce opposite answers in each tenant, because everything
-- that differs is data:
--
--   northwind  enterprise, 12 people. Line managers are trusted with pay and
--              their reach covers the whole reporting subtree. Payroll is scoped
--              to one legal entity. The vendor may read the configuration.
--   helios     growth, 8 people. Managers are deliberately blind to pay -- the
--              role grants it and a tenant setting vetoes it. A departure severs
--              the manager's access. Regional HR is scoped by location. The
--              vendor may see nothing.
--   atlas      core, 6 people plus an agency recruiter and a payroll integration.
--              Small and open; finance sees everything about pay, and roles apply
--              to their own holders.
--
-- Ravi Menon is one identity with membership in two tenants and different access
-- in each, which is what makes "roles are not people" concrete.
-- ============================================================================

INSERT INTO authz.tenants VALUES
  ('northwind', 'Northwind Group', 'enterprise'),
  ('helios', 'Helios Industrie', 'growth'),
  ('atlas', 'Atlas Collective', 'core');

INSERT INTO authz.tenant_settings
  (tenant_id, manager_compensation_access, manager_reach, roles_affect_self,
   retain_terminated_visibility, support_access) VALUES
  ('northwind', true,  'direct_and_indirect', false, true,  true),
  ('helios',    false, 'direct',              false, false, false),
  ('atlas',     true,  'direct',              true,  true,  true);

-- Identities are global and provisioned by authentication, never by a tenant.
INSERT INTO app.users (id, display_name, email, password_hash) VALUES
  ('00000000-0000-0000-0000-000000000001', 'Nadia Okoro',      'nadia@northwind.test',   'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000002', 'Tom Bauer',        'tom@northwind.test',     'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000003', 'Priya Raman',      'priya@northwind.test',   'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000004', 'Luis Ferreira',    'luis@northwind.test',    'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000005', 'Mei Chen',         'mei@northwind.test',     'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000006', 'Kofi Mensah',      'kofi@northwind.test',    'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000007', 'Sara Lindqvist',   'sara@northwind.test',    'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000008', 'Diego Alvarez',    'diego@northwind.test',   'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000009', 'Hannah Weiss',     'hannah@northwind.test',  'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000010', 'Yusuf Demir',      'yusuf@northwind.test',   'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000011', 'Ana Kovac',        'ana@northwind.test',     'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000012', 'Ravi Menon',       'ravi@contractor.test',   'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000013', 'Ingrid Haas',      'ingrid@helios.test',     'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000014', 'Oskar Lang',       'oskar@helios.test',      'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000015', 'Elena Petrova',    'elena@helios.test',      'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000016', 'Marco Rossi',      'marco@helios.test',      'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000017', 'Freya Nilsen',     'freya@helios.test',      'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000018', 'Aisha Bello',      'aisha@helios.test',      'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000019', 'Jonas Meyer',      'jonas@helios.test',      'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000020', 'Clara Fischer',    'clara@helios.test',      'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000021', 'Owen Pike',        'owen@atlas.test',        'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000022', 'Lucia Moretti',    'lucia@atlas.test',       'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000023', 'Femi Adeyemi',     'femi@atlas.test',        'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000024', 'Nora Haddad',      'nora@atlas.test',        'synthetic-not-a-real-hash'),
  ('00000000-0000-0000-0000-000000000025', 'Sven Bakke',       'sven@atlas.test',        'synthetic-not-a-real-hash'),
  -- An outside collaborator: employed by a hiring agency, not by the tenant.
  ('00000000-0000-0000-0000-000000000026', 'Talia Roth',       'talia@brighthire.test',  'synthetic-not-a-real-hash'),
  -- A machine principal. An identity like any other, with a class of its own.
  ('00000000-0000-0000-0000-000000000027', 'Payroll Integration', 'bot@atlas.test',      'synthetic-not-a-real-hash');

INSERT INTO authz.memberships (tenant_id, user_id, principal_class, active) VALUES
  ('northwind', '00000000-0000-0000-0000-000000000001', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000002', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000003', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000004', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000005', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000006', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000007', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000008', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000009', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000010', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000011', 'authenticated', true),
  ('northwind', '00000000-0000-0000-0000-000000000012', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000013', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000014', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000015', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000016', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000017', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000018', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000019', 'authenticated', true),
  ('helios', '00000000-0000-0000-0000-000000000020', 'authenticated', true),
  ('atlas', '00000000-0000-0000-0000-000000000021', 'authenticated', true),
  ('atlas', '00000000-0000-0000-0000-000000000022', 'authenticated', true),
  ('atlas', '00000000-0000-0000-0000-000000000023', 'authenticated', true),
  ('atlas', '00000000-0000-0000-0000-000000000024', 'authenticated', true),
  ('atlas', '00000000-0000-0000-0000-000000000025', 'authenticated', true),
  -- Same identity, second tenant, entirely separate access.
  ('atlas', '00000000-0000-0000-0000-000000000012', 'authenticated', true),
  ('atlas', '00000000-0000-0000-0000-000000000026', 'external_user', true),
  ('atlas', '00000000-0000-0000-0000-000000000027', 'service_account', true);

-- ---------------------------------------------------------------------------
-- Structure
-- ---------------------------------------------------------------------------

INSERT INTO app.locations VALUES
  ('northwind', 1, 'London', 'GB'), ('northwind', 2, 'Berlin', 'DE'),
  ('helios', 1, 'Berlin', 'DE'), ('helios', 2, 'Munich', 'DE'), ('helios', 3, 'Lyon', 'FR'),
  ('atlas', 1, 'Lisbon', 'PT');

INSERT INTO app.legal_entities VALUES
  ('northwind', 1, 'Northwind Ltd'), ('northwind', 2, 'Northwind GmbH'),
  ('helios', 1, 'Helios GmbH'),
  ('atlas', 1, 'Atlas Unipessoal');

INSERT INTO app.departments (tenant_id, id, name, parent_id, path) VALUES
  ('northwind', 1, 'Northwind', NULL, '1'),
  ('northwind', 2, 'Engineering', 1, '1.2'),
  ('northwind', 3, 'Platform', 2, '1.2.3'),
  ('northwind', 4, 'Sales', 1, '1.4'),
  ('northwind', 5, 'People', 1, '1.5'),
  ('helios', 1, 'Helios', NULL, '1'),
  ('helios', 2, 'Operations', 1, '1.2'),
  ('helios', 3, 'Finance', 1, '1.3'),
  ('helios', 4, 'Engineering', 1, '1.4'),
  ('helios', 5, 'People', 1, '1.5'),
  ('atlas', 1, 'Atlas', NULL, '1'),
  ('atlas', 2, 'Finance', 1, '1.2'),
  ('atlas', 3, 'Product', 1, '1.3');

INSERT INTO app.employees
  (tenant_id, id, user_id, department_id, location_id, legal_entity_id, manager_user_id,
   employment_type, employment_status, hired_on, terminated_on) VALUES
  -- northwind: a four-level reporting line, so direct and indirect differ.
  ('northwind', 1, '00000000-0000-0000-0000-000000000001', 1, 1, 1, NULL,
   'full_time', 'employed', '2015-02-01', NULL),
  ('northwind', 2, '00000000-0000-0000-0000-000000000002', 2, 2, 2, '00000000-0000-0000-0000-000000000001',
   'full_time', 'employed', '2017-06-12', NULL),
  ('northwind', 3, '00000000-0000-0000-0000-000000000003', 3, 1, 1, '00000000-0000-0000-0000-000000000002',
   'full_time', 'employed', '2019-03-04', NULL),
  ('northwind', 4, '00000000-0000-0000-0000-000000000004', 3, 1, 1, '00000000-0000-0000-0000-000000000003',
   'full_time', 'employed', '2021-09-01', NULL),
  ('northwind', 5, '00000000-0000-0000-0000-000000000005', 3, 2, 2, '00000000-0000-0000-0000-000000000003',
   'full_time', 'employed', '2022-01-17', NULL),
  ('northwind', 6, '00000000-0000-0000-0000-000000000006', 2, 1, 1, '00000000-0000-0000-0000-000000000002',
   'full_time', 'employed', '2020-11-02', NULL),
  ('northwind', 7, '00000000-0000-0000-0000-000000000007', 4, 1, 1, '00000000-0000-0000-0000-000000000001',
   'full_time', 'employed', '2018-04-09', NULL),
  ('northwind', 8, '00000000-0000-0000-0000-000000000008', 4, 1, 1, '00000000-0000-0000-0000-000000000007',
   'full_time', 'employed', '2023-02-20', NULL),
  ('northwind', 9, '00000000-0000-0000-0000-000000000009', 5, 2, 2, '00000000-0000-0000-0000-000000000001',
   'full_time', 'employed', '2019-08-05', NULL),
  ('northwind', 10, '00000000-0000-0000-0000-000000000010', 5, 1, 1, '00000000-0000-0000-0000-000000000009',
   'full_time', 'employed', '2022-05-30', NULL),
  -- A former employee. northwind keeps them visible to their old manager.
  ('northwind', 11, '00000000-0000-0000-0000-000000000011', 3, 2, 2, '00000000-0000-0000-0000-000000000003',
   'full_time', 'terminated', '2020-02-03', '2025-11-28'),
  ('northwind', 12, '00000000-0000-0000-0000-000000000012', 2, 1, 1, '00000000-0000-0000-0000-000000000002',
   'contractor', 'employed', '2024-07-15', NULL),
  -- helios
  ('helios', 1, '00000000-0000-0000-0000-000000000013', 1, 1, 1, NULL,
   'full_time', 'employed', '2012-01-09', NULL),
  ('helios', 2, '00000000-0000-0000-0000-000000000014', 2, 1, 1, '00000000-0000-0000-0000-000000000013',
   'full_time', 'employed', '2016-10-01', NULL),
  ('helios', 3, '00000000-0000-0000-0000-000000000015', 2, 1, 1, '00000000-0000-0000-0000-000000000014',
   'full_time', 'employed', '2021-04-12', NULL),
  ('helios', 4, '00000000-0000-0000-0000-000000000016', 2, 2, 1, '00000000-0000-0000-0000-000000000014',
   'part_time', 'employed', '2023-06-05', NULL),
  ('helios', 5, '00000000-0000-0000-0000-000000000017', 3, 1, 1, '00000000-0000-0000-0000-000000000013',
   'full_time', 'employed', '2018-09-17', NULL),
  ('helios', 6, '00000000-0000-0000-0000-000000000018', 5, 1, 1, '00000000-0000-0000-0000-000000000013',
   'full_time', 'employed', '2020-03-02', NULL),
  ('helios', 7, '00000000-0000-0000-0000-000000000019', 4, 3, 1, '00000000-0000-0000-0000-000000000013',
   'full_time', 'employed', '2022-11-14', NULL),
  -- A former employee. helios severs the reporting edge on departure.
  ('helios', 8, '00000000-0000-0000-0000-000000000020', 2, 2, 1, '00000000-0000-0000-0000-000000000014',
   'full_time', 'terminated', '2021-01-11', '2026-01-30'),
  -- atlas
  ('atlas', 1, '00000000-0000-0000-0000-000000000021', 1, 1, 1, NULL,
   'full_time', 'employed', '2021-05-04', NULL),
  ('atlas', 2, '00000000-0000-0000-0000-000000000022', 2, 1, 1, '00000000-0000-0000-0000-000000000021',
   'full_time', 'employed', '2022-02-14', NULL),
  ('atlas', 3, '00000000-0000-0000-0000-000000000023', 2, 1, 1, '00000000-0000-0000-0000-000000000022',
   'full_time', 'employed', '2024-01-08', NULL),
  ('atlas', 4, '00000000-0000-0000-0000-000000000024', 3, 1, 1, '00000000-0000-0000-0000-000000000021',
   'full_time', 'employed', '2023-03-27', NULL),
  ('atlas', 5, '00000000-0000-0000-0000-000000000025', 3, 1, 1, '00000000-0000-0000-0000-000000000021',
   'full_time', 'employed', '2024-09-02', NULL),
  ('atlas', 6, '00000000-0000-0000-0000-000000000012', 3, 1, 1, '00000000-0000-0000-0000-000000000024',
   'contractor', 'employed', '2025-04-21', NULL);

-- Teams cut across the reporting line, which is why team_lead and team_member are
-- separate edges from direct_report: leading a project team is not managing people.
INSERT INTO app.teams VALUES
  ('northwind', 1, 'Checkout rewrite'), ('northwind', 2, 'Hiring committee'),
  ('helios', 1, 'Cost review'),
  ('atlas', 1, 'Launch');

INSERT INTO app.team_members (tenant_id, team_id, user_id, is_lead) VALUES
  -- Kofi leads a team containing Luis and Mei, who report to Priya, not to him.
  ('northwind', 1, '00000000-0000-0000-0000-000000000006', true),
  ('northwind', 1, '00000000-0000-0000-0000-000000000004', false),
  ('northwind', 1, '00000000-0000-0000-0000-000000000005', false),
  ('northwind', 1, '00000000-0000-0000-0000-000000000012', false),
  ('northwind', 2, '00000000-0000-0000-0000-000000000009', true),
  ('northwind', 2, '00000000-0000-0000-0000-000000000003', false),
  ('northwind', 2, '00000000-0000-0000-0000-000000000007', false),
  ('helios', 1, '00000000-0000-0000-0000-000000000017', true),
  ('helios', 1, '00000000-0000-0000-0000-000000000015', false),
  ('helios', 1, '00000000-0000-0000-0000-000000000016', false),
  ('atlas', 1, '00000000-0000-0000-0000-000000000024', true),
  ('atlas', 1, '00000000-0000-0000-0000-000000000025', false),
  ('atlas', 1, '00000000-0000-0000-0000-000000000012', false);

-- ---------------------------------------------------------------------------
-- Tenant-defined fields. Invented by each tenant after deployment, which is why
-- neither a column grant nor a PostgreSQL role could have been named for them.
-- ---------------------------------------------------------------------------

INSERT INTO app.employee_fields (tenant_id, id, key, label, kind) VALUES
  ('northwind', 1, 'cost_center', 'Cost centre', 'text'),
  ('northwind', 2, 'visa_status', 'Visa status', 'select'),
  ('northwind', 3, 'shirt_size', 'Shirt size', 'select'),
  ('helios', 1, 'hr_region', 'HR region', 'select'),
  ('helios', 2, 'bank_last4', 'Bank account (last 4)', 'text'),
  ('atlas', 1, 'github_handle', 'GitHub handle', 'text');

INSERT INTO app.employee_field_values (tenant_id, employee_id, field_id, value) VALUES
  ('northwind', 1, 1, 'CC-100'), ('northwind', 1, 2, 'citizen'),   ('northwind', 1, 3, 'M'),
  ('northwind', 2, 1, 'CC-210'), ('northwind', 2, 2, 'citizen'),   ('northwind', 2, 3, 'L'),
  ('northwind', 3, 1, 'CC-211'), ('northwind', 3, 2, 'skilled_worker'), ('northwind', 3, 3, 'S'),
  ('northwind', 4, 1, 'CC-211'), ('northwind', 4, 2, 'citizen'),   ('northwind', 4, 3, 'M'),
  ('northwind', 5, 1, 'CC-211'), ('northwind', 5, 2, 'skilled_worker'), ('northwind', 5, 3, 'M'),
  ('northwind', 6, 1, 'CC-210'), ('northwind', 6, 2, 'citizen'),   ('northwind', 6, 3, 'XL'),
  ('northwind', 7, 1, 'CC-400'), ('northwind', 7, 2, 'citizen'),   ('northwind', 7, 3, 'S'),
  ('northwind', 8, 1, 'CC-400'), ('northwind', 8, 2, 'dependent_visa'), ('northwind', 8, 3, 'M'),
  ('northwind', 9, 1, 'CC-500'), ('northwind', 9, 2, 'citizen'),   ('northwind', 9, 3, 'M'),
  ('northwind', 10, 1, 'CC-500'), ('northwind', 10, 2, 'citizen'), ('northwind', 10, 3, 'L'),
  ('northwind', 12, 1, 'CC-210'), ('northwind', 12, 2, 'skilled_worker'), ('northwind', 12, 3, 'L'),
  ('helios', 1, 1, 'DACH'), ('helios', 1, 2, '4417'),
  ('helios', 2, 1, 'DACH'), ('helios', 2, 2, '9082'),
  ('helios', 3, 1, 'DACH'), ('helios', 3, 2, '3310'),
  ('helios', 4, 1, 'DACH'), ('helios', 4, 2, '7741'),
  ('helios', 5, 1, 'DACH'), ('helios', 5, 2, '1265'),
  ('helios', 6, 1, 'DACH'), ('helios', 6, 2, '8804'),
  ('helios', 7, 1, 'FR'),   ('helios', 7, 2, '5520'),
  ('helios', 8, 1, 'DACH'), ('helios', 8, 2, '6193'),
  ('atlas', 1, 1, 'owenpike'), ('atlas', 2, 1, 'lmoretti'),
  ('atlas', 3, 1, 'femi-a'),   ('atlas', 4, 1, 'norah'),
  ('atlas', 5, 1, 'svenb'),    ('atlas', 6, 1, 'ravim');

-- ---------------------------------------------------------------------------
-- Sensitive data
-- ---------------------------------------------------------------------------

INSERT INTO app.employee_compensations (tenant_id, employee_id, salary, currency, effective_from) VALUES
  ('northwind', 1, 265000, 'GBP', '2025-01-01'), ('northwind', 2, 185000, 'EUR', '2025-01-01'),
  ('northwind', 3, 142000, 'GBP', '2025-01-01'), ('northwind', 4, 98000,  'GBP', '2025-04-01'),
  ('northwind', 5, 101000, 'EUR', '2025-04-01'), ('northwind', 6, 105000, 'GBP', '2025-01-01'),
  ('northwind', 7, 178000, 'GBP', '2025-01-01'), ('northwind', 8, 84000,  'GBP', '2025-07-01'),
  ('northwind', 9, 133000, 'EUR', '2025-01-01'), ('northwind', 10, 76000, 'GBP', '2025-01-01'),
  ('northwind', 11, 96000, 'EUR', '2025-01-01'), ('northwind', 12, 120000, 'GBP', '2025-08-01'),
  ('helios', 1, 240000, 'EUR', '2025-01-01'), ('helios', 2, 156000, 'EUR', '2025-01-01'),
  ('helios', 3, 88000,  'EUR', '2025-01-01'), ('helios', 4, 52000,  'EUR', '2025-01-01'),
  ('helios', 5, 94000,  'EUR', '2025-01-01'), ('helios', 6, 91000,  'EUR', '2025-01-01'),
  ('helios', 7, 86000,  'EUR', '2025-01-01'), ('helios', 8, 79000,  'EUR', '2025-01-01'),
  ('atlas', 1, 140000, 'EUR', '2025-01-01'), ('atlas', 2, 112000, 'EUR', '2025-01-01'),
  ('atlas', 3, 68000,  'EUR', '2025-01-01'), ('atlas', 4, 95000,  'EUR', '2025-01-01'),
  ('atlas', 5, 71000,  'EUR', '2025-01-01'), ('atlas', 6, 104000, 'EUR', '2025-05-01');

INSERT INTO app.employee_terminations (tenant_id, employee_id, reason, note) VALUES
  ('northwind', 11, 'voluntary', 'Left for a competitor; eligible for rehire.'),
  ('helios', 8, 'performance', 'Two missed improvement plans. Do not rehire.');

INSERT INTO app.emergency_contacts (tenant_id, employee_id, id, name, phone, relationship) VALUES
  ('northwind', 1, 1, 'Ade Okoro', 'EXAMPLE-PHONE', 'spouse'),
  ('northwind', 4, 1, 'Marta Ferreira', 'EXAMPLE-PHONE', 'parent'),
  ('northwind', 5, 1, 'Wei Chen', 'EXAMPLE-PHONE', 'sibling'),
  ('helios', 3, 1, 'Dmitri Petrov', 'EXAMPLE-PHONE', 'parent'),
  ('atlas', 4, 1, 'Sami Haddad', 'EXAMPLE-PHONE', 'spouse');

INSERT INTO app.documents (tenant_id, id, owner_user_id, department_id, classification, title) VALUES
  ('northwind', 1, '00000000-0000-0000-0000-000000000009', 5, 'public', 'Northwind handbook'),
  ('northwind', 2, '00000000-0000-0000-0000-000000000009', 5, 'internal', 'Salary bands 2026'),
  ('northwind', 3, '00000000-0000-0000-0000-000000000003', 3, 'confidential', 'Platform performance notes'),
  ('northwind', 4, '00000000-0000-0000-0000-000000000004', 3, 'confidential', 'Luis: visa paperwork'),
  ('helios', 1, '00000000-0000-0000-0000-000000000013', 1, 'public', 'Helios code of conduct'),
  ('helios', 2, '00000000-0000-0000-0000-000000000017', 3, 'confidential', 'Payroll reconciliation Q4'),
  ('atlas', 1, '00000000-0000-0000-0000-000000000021', 1, 'public', 'Atlas onboarding'),
  ('atlas', 2, '00000000-0000-0000-0000-000000000022', 2, 'internal', 'Runway model');

-- ---------------------------------------------------------------------------
-- Recruitment, only in atlas. This is where the external_user class earns its keep.
-- ---------------------------------------------------------------------------

INSERT INTO app.vacancies VALUES
  ('atlas', 1, 'Senior Backend Engineer', 3, 'published'),
  ('atlas', 2, 'Financial Controller', 2, 'published'),
  ('atlas', 3, 'Head of Design', 3, 'draft');

INSERT INTO app.applicants (tenant_id, id, vacancy_id, full_name, email, stage, owner_user_id) VALUES
  ('atlas', 1, 1, 'Jae Park',       'jae@example.test',   'interview', '00000000-0000-0000-0000-000000000025'),
  ('atlas', 2, 1, 'Ida Berg',       'ida@example.test',   'screening', '00000000-0000-0000-0000-000000000026'),
  ('atlas', 3, 2, 'Tomas Silva',    'tomas@example.test', 'offer',     '00000000-0000-0000-0000-000000000025'),
  ('atlas', 4, 2, 'Grace Oyelaran', 'grace@example.test', 'applied',   '00000000-0000-0000-0000-000000000026'),
  ('atlas', 5, 3, 'Mira Solberg',   'mira@example.test',  'applied',   '00000000-0000-0000-0000-000000000025');

INSERT INTO app.applicant_salary_expectations VALUES
  ('atlas', 1, 98000, 'EUR'), ('atlas', 2, 105000, 'EUR'),
  ('atlas', 3, 82000, 'EUR'), ('atlas', 4, 79000, 'EUR');


-- FILE 085_seed_authz.sql
-- ============================================================================
-- The configuration a tenant administrator owns.
--
-- Nothing below required a deployment. Every row here could have been written
-- through the application by an administrator holding roles_manage, constrained by
-- the same policies that constrain everything else.
--
-- Read the three tenants side by side and the argument makes itself: identical
-- code, identical PostgreSQL roles, incompatible answers.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Segments. A ruleset is a stored predicate; a role points at one to say who
-- holds it, or whose data it covers, or both.
-- ---------------------------------------------------------------------------

INSERT INTO authz.rulesets (tenant_id, id, name, combinator) VALUES
  ('northwind', 1, 'Everyone currently working here', 'all'),
  ('northwind', 2, 'Anyone who manages somebody',     'all'),
  ('northwind', 3, 'UK entity only',                  'all'),
  ('northwind', 4, 'The People department and below', 'all'),
  ('northwind', 5, 'Contractors',                     'all'),
  ('helios', 1, 'Everyone currently working here', 'all'),
  ('helios', 2, 'Anyone who manages somebody',     'all'),
  ('helios', 3, 'Based in the DACH region',        'all'),
  ('helios', 4, 'The Finance department',          'all'),
  ('atlas', 1, 'Everyone currently working here', 'all'),
  ('atlas', 2, 'Anyone who manages somebody',     'all'),
  ('atlas', 3, 'The Finance department',          'all'),
  ('atlas', 4, 'Recruiters and hiring managers',  'any');

INSERT INTO authz.rules
  (tenant_id, ruleset_id, id, attribute, operator, int_values, uuid_values, text_values, date_value, field_id) VALUES
  ('northwind', 1, 1, 'employment_status', 'in', '{}', '{}', '{employed,hired}', NULL, NULL),
  ('northwind', 2, 1, 'has_reports', 'is_true', '{}', '{}', '{}', NULL, NULL),
  -- Payroll is scoped to one legal entity. Northwind GmbH pay is administered
  -- elsewhere, and no grant in this tenant can reach it.
  ('northwind', 3, 1, 'legal_entity', 'in', '{1}', '{}', '{}', NULL, NULL),
  -- department_subtree, so a new team created under People inherits the scope
  -- without anyone remembering to extend a list.
  ('northwind', 4, 1, 'department_subtree', 'in', '{5}', '{}', '{}', NULL, NULL),
  ('northwind', 5, 1, 'employment_type', 'in', '{}', '{}', '{contractor}', NULL, NULL),
  ('helios', 1, 1, 'employment_status', 'in', '{}', '{}', '{employed,hired}', NULL, NULL),
  ('helios', 2, 1, 'has_reports', 'is_true', '{}', '{}', '{}', NULL, NULL),
  -- A rule reading a tenant-defined field. The product shipped before this field
  -- existed, and the predicate still type-checks because the value is a row.
  ('helios', 3, 1, 'custom_field', 'in', '{}', '{}', '{DACH}', NULL, 1),
  ('helios', 4, 1, 'department', 'in', '{3}', '{}', '{}', NULL, NULL),
  ('atlas', 1, 1, 'employment_status', 'in', '{}', '{}', '{employed,hired}', NULL, NULL),
  ('atlas', 2, 1, 'has_reports', 'is_true', '{}', '{}', '{}', NULL, NULL),
  ('atlas', 3, 1, 'department', 'in', '{2}', '{}', '{}', NULL, NULL),
  -- combinator 'any': either of these makes you a holder. A named recruiter, OR
  -- anyone who manages people -- so a hiring manager needs no separate assignment.
  ('atlas', 4, 1, 'user', 'in', '{}', '{00000000-0000-0000-0000-000000000025}', '{}', NULL, NULL),
  ('atlas', 4, 2, 'has_reports', 'is_true', '{}', '{}', '{}', NULL, NULL);

-- ---------------------------------------------------------------------------
-- Roles.
--
-- template_key records which starter role a tenant began from and has no effect on
-- evaluation: "Line manager" is reached the same way as "Regional HR", through
-- grants keyed by an edge. A role held through assigned_ruleset needs no roster --
-- promote somebody in northwind and they hold "Line manager" on the next query.
-- ---------------------------------------------------------------------------

INSERT INTO authz.roles
  (tenant_id, id, name, template_key, active, assigned_ruleset_id, affected_ruleset_id) VALUES
  ('northwind', 1, 'Administrator',      'admin',     true, NULL, NULL),
  ('northwind', 2, 'Everyone',           'everyone',  true, 1,    NULL),
  ('northwind', 3, 'Themselves',         'self',      true, 1,    NULL),
  ('northwind', 4, 'Line manager',       'manager',   true, 2,    NULL),
  ('northwind', 5, 'Team lead',          'team_lead', true, NULL, NULL),
  -- A segment role: reaches only the UK entity, whoever holds it.
  ('northwind', 6, 'Payroll (UK)',       NULL,        true, NULL, 3),
  ('northwind', 7, 'People team',        NULL,        true, 4,    NULL),
  -- Configured but switched off. The grants still exist; the role contributes
  -- nothing while active is false, which is how a tenant parks a policy.
  ('northwind', 8, 'Contractor auditor', NULL,        false, NULL, 5),
  ('helios', 1, 'Administrator', 'admin',    true, NULL, NULL),
  ('helios', 2, 'Everyone',      'everyone', true, 1,    NULL),
  ('helios', 3, 'Themselves',    'self',     true, 1,    NULL),
  ('helios', 4, 'Line manager',  'manager',  true, 2,    NULL),
  ('helios', 5, 'Payroll cell',  NULL,       true, 4,    NULL),
  ('helios', 6, 'Regional HR',   NULL,       true, NULL, 3),
  ('atlas', 1, 'Administrator',    'admin',     true, NULL, NULL),
  ('atlas', 2, 'Everyone',         'everyone',  true, 1,    NULL),
  ('atlas', 3, 'Themselves',       'self',      true, 1,    NULL),
  ('atlas', 4, 'Line manager',     'manager',   true, 2,    NULL),
  ('atlas', 5, 'Team lead',        'team_lead', true, NULL, NULL),
  ('atlas', 6, 'Finance',          NULL,        true, 3,    1),
  ('atlas', 7, 'Hiring',           NULL,        true, 4,    NULL),
  -- Held by the agency recruiter, who runs as external_user. A tenant role on a
  -- principal class whose envelope excludes every employee table: configuration
  -- cannot widen it, because the grant it would need does not exist.
  ('atlas', 8, 'Agency recruiter', NULL,        true, NULL, NULL),
  -- Held by the payroll integration, which runs as service_account.
  ('atlas', 9, 'Payroll integration', NULL,     true, NULL, NULL);

INSERT INTO authz.role_assignments (tenant_id, role_id, user_id, active) VALUES
  ('northwind', 1, '00000000-0000-0000-0000-000000000001', true),
  ('northwind', 5, '00000000-0000-0000-0000-000000000006', true),
  ('northwind', 5, '00000000-0000-0000-0000-000000000009', true),
  ('northwind', 6, '00000000-0000-0000-0000-000000000010', true),
  -- Revoked without deleting the row, so the history survives and the effect stops.
  ('northwind', 6, '00000000-0000-0000-0000-000000000007', false),
  ('helios', 1, '00000000-0000-0000-0000-000000000013', true),
  ('helios', 6, '00000000-0000-0000-0000-000000000018', true),
  ('atlas', 1, '00000000-0000-0000-0000-000000000021', true),
  ('atlas', 5, '00000000-0000-0000-0000-000000000024', true),
  ('atlas', 8, '00000000-0000-0000-0000-000000000026', true),
  ('atlas', 9, '00000000-0000-0000-0000-000000000027', true);

-- ---------------------------------------------------------------------------
-- Grants: one row per (role, edge, data class, level). 1 is view, 2 is edit.
-- ---------------------------------------------------------------------------

INSERT INTO authz.role_grants (tenant_id, role_id, relation, resource, level) VALUES
  -- northwind / Administrator: everything, about everyone.
  ('northwind', 1, 'any', 'profile', 2), ('northwind', 1, 'any', 'job', 2),
  ('northwind', 1, 'any', 'compensation', 2), ('northwind', 1, 'any', 'termination', 2),
  ('northwind', 1, 'any', 'emergency_contact', 2), ('northwind', 1, 'any', 'documents', 2),
  ('northwind', 1, 'any', 'custom_field', 2), ('northwind', 1, 'any', 'recruitment', 2),
  ('northwind', 1, 'any', 'applicant_salary', 2),
  -- northwind / Everyone: an open directory. Names and placements for all.
  ('northwind', 2, 'any', 'profile', 1), ('northwind', 2, 'other', 'job', 1),
  ('northwind', 2, 'team_member', 'job', 1), ('northwind', 2, 'team_lead', 'job', 1),
  -- northwind / Themselves.
  ('northwind', 3, 'self', 'profile', 2), ('northwind', 3, 'self', 'job', 1),
  ('northwind', 3, 'self', 'compensation', 1), ('northwind', 3, 'self', 'emergency_contact', 2),
  ('northwind', 3, 'self', 'documents', 2), ('northwind', 3, 'self', 'custom_field', 1),
  -- northwind / Line manager: pay for direct reports, and because manager_reach is
  -- direct_and_indirect here, for the whole subtree as well.
  ('northwind', 4, 'direct_report', 'job', 2), ('northwind', 4, 'direct_report', 'compensation', 1),
  ('northwind', 4, 'direct_report', 'termination', 1), ('northwind', 4, 'direct_report', 'emergency_contact', 1),
  ('northwind', 4, 'direct_report', 'documents', 1),
  ('northwind', 4, 'indirect_report', 'job', 1), ('northwind', 4, 'indirect_report', 'compensation', 1),
  -- northwind / Team lead: placement only. Leading a project is not managing a person.
  ('northwind', 5, 'team_lead', 'job', 1),
  -- northwind / Payroll (UK): pay for anyone, narrowed to one legal entity by the
  -- role's affected segment rather than by the grant.
  ('northwind', 6, 'any', 'compensation', 2), ('northwind', 6, 'any', 'job', 1),
  -- northwind / People team.
  ('northwind', 7, 'any', 'profile', 2), ('northwind', 7, 'any', 'job', 2),
  ('northwind', 7, 'any', 'termination', 2), ('northwind', 7, 'any', 'emergency_contact', 1),
  ('northwind', 7, 'any', 'custom_field', 2), ('northwind', 7, 'any', 'documents', 1),
  -- northwind / Contractor auditor: inactive, so these contribute nothing.
  ('northwind', 8, 'any', 'compensation', 1), ('northwind', 8, 'any', 'job', 1),

  -- helios / Administrator.
  ('helios', 1, 'any', 'profile', 2), ('helios', 1, 'any', 'job', 2),
  ('helios', 1, 'any', 'compensation', 2), ('helios', 1, 'any', 'termination', 2),
  ('helios', 1, 'any', 'emergency_contact', 2), ('helios', 1, 'any', 'documents', 2),
  ('helios', 1, 'any', 'custom_field', 2),
  -- helios / Everyone: a closed directory. Names only -- no grant on 'job' for the
  -- 'other' edge, so a peer's placement is not visible at all.
  ('helios', 2, 'any', 'profile', 1),
  ('helios', 3, 'self', 'profile', 2), ('helios', 3, 'self', 'job', 1),
  ('helios', 3, 'self', 'compensation', 1), ('helios', 3, 'self', 'emergency_contact', 2),
  ('helios', 3, 'self', 'documents', 2), ('helios', 3, 'self', 'custom_field', 1),
  -- helios / Line manager. Note the compensation grant: it is configured exactly as
  -- northwind's is, and manager_compensation_access = false vetoes it. The tenant
  -- can turn managers' pay access on and off without editing a single grant.
  ('helios', 4, 'direct_report', 'job', 2), ('helios', 4, 'direct_report', 'compensation', 1),
  ('helios', 4, 'direct_report', 'termination', 1), ('helios', 4, 'direct_report', 'custom_field', 1),
  -- helios / Payroll cell: the only route to pay in this tenant.
  ('helios', 5, 'any', 'compensation', 2), ('helios', 5, 'any', 'job', 1),
  -- helios / Regional HR: everything about people in the DACH region, nothing at
  -- all about the one person in Lyon.
  ('helios', 6, 'any', 'profile', 2), ('helios', 6, 'any', 'job', 2),
  ('helios', 6, 'any', 'termination', 2), ('helios', 6, 'any', 'custom_field', 2),
  ('helios', 6, 'any', 'emergency_contact', 1),

  -- atlas / Administrator.
  ('atlas', 1, 'any', 'profile', 2), ('atlas', 1, 'any', 'job', 2),
  ('atlas', 1, 'any', 'compensation', 2), ('atlas', 1, 'any', 'termination', 2),
  ('atlas', 1, 'any', 'emergency_contact', 2), ('atlas', 1, 'any', 'documents', 2),
  ('atlas', 1, 'any', 'custom_field', 2), ('atlas', 1, 'any', 'recruitment', 2),
  ('atlas', 1, 'any', 'applicant_salary', 2),
  ('atlas', 2, 'any', 'profile', 1), ('atlas', 2, 'other', 'job', 1),
  ('atlas', 2, 'team_member', 'job', 1), ('atlas', 2, 'team_lead', 'job', 1),
  ('atlas', 3, 'self', 'profile', 2), ('atlas', 3, 'self', 'job', 1),
  ('atlas', 3, 'self', 'compensation', 1), ('atlas', 3, 'self', 'emergency_contact', 2),
  ('atlas', 3, 'self', 'documents', 2), ('atlas', 3, 'self', 'custom_field', 2),
  ('atlas', 4, 'direct_report', 'job', 2), ('atlas', 4, 'direct_report', 'compensation', 1),
  ('atlas', 4, 'direct_report', 'documents', 1),
  ('atlas', 5, 'team_lead', 'job', 1), ('atlas', 5, 'team_lead', 'custom_field', 1),
  -- atlas / Finance: pay for everyone, and candidate expectations too.
  ('atlas', 6, 'any', 'compensation', 2), ('atlas', 6, 'any', 'job', 1),
  ('atlas', 6, 'any', 'applicant_salary', 1),
  ('atlas', 7, 'any', 'recruitment', 2), ('atlas', 7, 'any', 'applicant_salary', 1),
  -- atlas / Agency recruiter: recruitment only. Even if somebody added a
  -- compensation grant here, external_user has no grant on the table to use it.
  ('atlas', 8, 'any', 'recruitment', 1),
  ('atlas', 9, 'any', 'compensation', 2), ('atlas', 9, 'any', 'job', 1);

-- ---------------------------------------------------------------------------
-- Per-field grants. This is the matrix that column privileges cannot express:
-- the same role reaches different fields depending on the edge, and the fields
-- themselves were invented by the tenant.
--
-- northwind: a line manager sees a report's cost centre and shirt size, and NOT
--   their visa status. Only the People team and the person themselves see that.
-- helios: bank_last4 is visible to the payroll cell alone -- not to Regional HR,
--   not to the administrator, and not even to the employee it belongs to.
-- ---------------------------------------------------------------------------

INSERT INTO authz.role_field_grants (tenant_id, role_id, relation, field_id, level) VALUES
  ('northwind', 1, 'any', 1, 2), ('northwind', 1, 'any', 2, 2), ('northwind', 1, 'any', 3, 2),
  ('northwind', 3, 'self', 1, 1), ('northwind', 3, 'self', 2, 1), ('northwind', 3, 'self', 3, 2),
  ('northwind', 4, 'direct_report', 1, 1), ('northwind', 4, 'direct_report', 3, 1),
  ('northwind', 4, 'indirect_report', 1, 1),
  ('northwind', 7, 'any', 1, 2), ('northwind', 7, 'any', 2, 2), ('northwind', 7, 'any', 3, 1),
  ('northwind', 2, 'other', 3, 1), ('northwind', 2, 'team_member', 3, 1),
  -- helios: the administrator is granted hr_region but NOT bank_last4.
  ('helios', 1, 'any', 1, 2),
  ('helios', 3, 'self', 1, 1),
  ('helios', 4, 'direct_report', 1, 1),
  ('helios', 5, 'any', 1, 1), ('helios', 5, 'any', 2, 2),
  ('helios', 6, 'any', 1, 2),
  ('atlas', 1, 'any', 1, 2), ('atlas', 2, 'other', 1, 1),
  ('atlas', 3, 'self', 1, 2), ('atlas', 5, 'team_lead', 1, 1);

-- ---------------------------------------------------------------------------
-- Capabilities: actions with no subject person.
-- ---------------------------------------------------------------------------

INSERT INTO authz.role_capabilities (tenant_id, role_id, capability) VALUES
  ('northwind', 1, 'employees_create'), ('northwind', 1, 'departments_manage'),
  ('northwind', 1, 'settings_manage'),  ('northwind', 1, 'roles_manage'),
  ('northwind', 1, 'compensation_manage'), ('northwind', 1, 'recruitment_manage'),
  ('northwind', 6, 'compensation_manage'),
  ('northwind', 7, 'employees_create'), ('northwind', 7, 'departments_manage'),
  ('helios', 1, 'employees_create'), ('helios', 1, 'departments_manage'),
  ('helios', 1, 'settings_manage'),  ('helios', 1, 'roles_manage'),
  ('helios', 1, 'compensation_manage'),
  ('helios', 5, 'compensation_manage'),
  ('helios', 6, 'employees_create'),
  ('atlas', 1, 'employees_create'), ('atlas', 1, 'departments_manage'),
  ('atlas', 1, 'settings_manage'),  ('atlas', 1, 'roles_manage'),
  ('atlas', 1, 'compensation_manage'), ('atlas', 1, 'recruitment_manage'),
  ('atlas', 6, 'compensation_manage'),
  ('atlas', 7, 'recruitment_manage'),
  ('atlas', 9, 'compensation_manage');

-- The helper owner has received its functions. Drop temporary setup privileges.
REVOKE CREATE ON SCHEMA app, authz FROM authz_internal;
COMMIT;
