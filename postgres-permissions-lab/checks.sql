-- Run as the bootstrap administrator in the fresh lab only.
-- Switch session identity before assuming an application role.
-- The only changes to the seed are rolled back.
\set ON_ERROR_STOP on
SET plpgsql.check_asserts = on;
SET SESSION AUTHORIZATION lab_runner;

BEGIN;
SET LOCAL ROLE authenticated;
DO $$
BEGIN
  ASSERT current_user = 'authenticated' AND session_user = 'lab_runner';
  ASSERT NOT EXISTS (SELECT FROM app.employee_compensations), 'Missing context';
END $$;
SET LOCAL app.tenant_id = 'northwind';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000003';

-- No application filter. The expected IDs are independent of the policy functions.
SELECT tenant_id, employee_id FROM app.employee_compensations ORDER BY employee_id;
DO $$
DECLARE
  expected int[] := ARRAY[3,4,5,11];
  candidate int;
  allowed boolean;
BEGIN
  ASSERT (SELECT array_agg(employee_id ORDER BY employee_id)
          FROM app.employee_compensations) = expected, 'List';
  ASSERT NOT EXISTS (SELECT FROM app.employee_compensations WHERE tenant_id <> 'northwind');
  ASSERT (SELECT count(*) FROM app.employee_compensations) = 4, 'Count';
  ASSERT (SELECT array_agg(employee_id ORDER BY employee_id)
          FROM (SELECT employee_id FROM app.employee_compensations
                ORDER BY employee_id LIMIT 2 OFFSET 1) page) = ARRAY[4,5], 'Page';
  FOR candidate IN 1..12 LOOP
    allowed := candidate = ANY(expected);
    ASSERT (SELECT count(*) FROM app.employee_compensations WHERE employee_id = candidate)
           = allowed::int, 'Lookup';
    ASSERT EXISTS (SELECT FROM app.employee_compensations WHERE employee_id = candidate)
           = allowed, 'Exists';
    ASSERT (authz.employee_level('northwind',candidate,'compensation') >= 1)
           = allowed, 'Decision';
  END LOOP;
  ASSERT (SELECT array_agg(c.employee_id ORDER BY c.employee_id)
          FROM app.employees e JOIN app.employee_compensations c
            ON (c.tenant_id,c.employee_id) = (e.tenant_id,e.id)) = expected, 'Join';
  PERFORM id, display_name FROM app.users;
  BEGIN
    PERFORM * FROM app.users WHERE false;
    RAISE EXCEPTION 'Wildcard unexpectedly allowed';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'Forbidden column even with WHERE false: %', SQLSTATE;
  END;
  ASSERT (SELECT array_agg(f.key ORDER BY f.key) FROM app.employee_field_values v
          JOIN app.employee_fields f ON (f.tenant_id,f.id) = (v.tenant_id,v.field_id)
          WHERE v.employee_id = 4) = ARRAY['cost_center','shirt_size'], 'Manager fields';
END $$;
COMMIT;

-- The same physical session, with no new identity yet.
BEGIN;
SET LOCAL ROLE authenticated;
DO $$
BEGIN
  ASSERT authz.tenant_id() IS NULL AND authz.user_id() IS NULL, 'Leaked settings';
  ASSERT NOT EXISTS (SELECT FROM app.employee_compensations), 'Stale rows';
END $$;
SET LOCAL app.tenant_id = 'helios';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000014';
DO $$
BEGIN
  ASSERT (SELECT array_agg(employee_id) FROM app.employee_compensations) = ARRAY[2], 'Pay veto';
END $$;
ROLLBACK;

BEGIN;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'helios';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000013';
DO $$
BEGIN
  ASSERT (SELECT count(*) FROM app.employee_compensations) = 8, 'Admin salaries';
  ASSERT NOT EXISTS (SELECT FROM app.employee_field_values WHERE field_id = 2), 'Bank digits';
END $$;
ROLLBACK;

BEGIN;
SET LOCAL ROLE external_user;
SET LOCAL app.tenant_id = 'atlas';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000026';
DO $$
BEGIN
  PERFORM salary FROM app.employee_compensations;
  RAISE EXCEPTION 'Recruiter unexpectedly allowed';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'No table privilege for recruiter: %', SQLSTATE;
END $$;
ROLLBACK;

BEGIN;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'northwind';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000004';
DO $$
BEGIN
  UPDATE app.employee_field_values SET value = 'XL' WHERE employee_id = 4 AND field_id = 3;
  ASSERT FOUND, 'Own shirt size is editable';
  UPDATE app.employee_field_values SET value = 'example' WHERE employee_id = 4 AND field_id = 2;
  ASSERT NOT FOUND, 'Own visa status is read-only';
  ASSERT EXISTS (SELECT FROM app.employee_field_values WHERE employee_id = 4 AND field_id = 2);
  BEGIN
    INSERT INTO app.employee_field_values VALUES ('helios',4,1,'example');
    RAISE EXCEPTION 'Cross-tenant insert unexpectedly allowed';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'Proposed row refused: %', SQLSTATE;
  END;
END $$;
ROLLBACK;
RESET SESSION AUTHORIZATION;

-- Controlled configuration changes by the lab administrator. Revert all of them.
BEGIN;
UPDATE authz.tenant_settings SET manager_compensation_access = true WHERE tenant_id = 'helios';
INSERT INTO authz.role_field_grants VALUES ('northwind',4,'direct_report',2,1);
INSERT INTO app.employee_fields VALUES ('northwind',4,'clearance','Clearance','select');
INSERT INTO app.employee_field_values VALUES ('northwind',4,4,'level_2');

SET LOCAL SESSION AUTHORIZATION lab_runner;
SET LOCAL ROLE authenticated;
SET LOCAL app.tenant_id = 'helios';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000014';
DO $$
BEGIN
  ASSERT (SELECT count(*) FROM app.employee_compensations) = 3, 'Manager after setting';
END $$;

SET LOCAL app.tenant_id = 'northwind';
SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000003';
DO $$
BEGIN
  ASSERT (SELECT array_agg(field_id ORDER BY field_id) FROM app.employee_field_values
          WHERE employee_id = 4) = ARRAY[1,2,3], 'Direct report after grant';
END $$;

SET LOCAL app.user_id = '00000000-0000-0000-0000-000000000009';
DO $$
BEGIN
  ASSERT NOT EXISTS (SELECT FROM app.employee_field_values WHERE field_id = 4), 'New field closed';
END $$;
RESET SESSION AUTHORIZATION;
INSERT INTO authz.role_field_grants VALUES ('northwind',7,'any',4,2);
SET LOCAL SESSION AUTHORIZATION lab_runner;
SET LOCAL ROLE authenticated;
DO $$
BEGIN
  ASSERT (SELECT value FROM app.employee_field_values WHERE employee_id = 4 AND field_id = 4)
         = 'level_2', 'People team after grant';
END $$;
ROLLBACK;
\echo All checks passed. Seed restored.
