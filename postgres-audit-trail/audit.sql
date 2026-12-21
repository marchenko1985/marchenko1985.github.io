-- Run in a fresh psql session. All objects disappear on disconnect.
\set ON_ERROR_STOP on
SET plpgsql.check_asserts = on;
SET TIME ZONE 'UTC';

CREATE TEMP TABLE tickets (
  tenant_id integer NOT NULL,
  id integer NOT NULL,
  status text NOT NULL,
  private_note text,
  PRIMARY KEY (tenant_id, id)
);
INSERT INTO tickets VALUES (7, 42, 'open', 'example'), (7, 43, 'open', NULL);

CREATE TEMP TABLE changes (
  seq bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  tenant_id integer NOT NULL,
  ticket_id integer NOT NULL,
  operation text NOT NULL,
  old_status text,
  new_status text,
  actor text NOT NULL,
  initiator text,
  trace_id text NOT NULL
);

CREATE FUNCTION pg_temp.capture_status() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  ctx jsonb;
  tenant integer;
  ticket integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    tenant := OLD.tenant_id;
    ticket := OLD.id;
  ELSE
    tenant := NEW.tenant_id;
    ticket := NEW.id;
  END IF;

  IF TG_OP = 'UPDATE' THEN
    IF (OLD.tenant_id, OLD.id) IS DISTINCT FROM (NEW.tenant_id, NEW.id) THEN
      RAISE EXCEPTION 'Ticket identity is immutable';
    END IF;
    IF OLD.status IS NOT DISTINCT FROM NEW.status THEN
      RETURN NULL;
    END IF;
  END IF;

  ctx := nullif(current_setting('demo.audit', true), '')::jsonb;
  IF (ctx->>'tenant')::integer IS DISTINCT FROM tenant
     OR nullif(btrim(ctx->>'actor'), '') IS NULL
     OR nullif(btrim(ctx->>'trace'), '') IS NULL THEN
    RAISE EXCEPTION 'Missing or inconsistent audit context' USING ERRCODE = '23514';
  END IF;

  -- OLD is null on INSERT, NEW is null on DELETE. Never copy private_note.
  INSERT INTO pg_temp.changes
    (tenant_id, ticket_id, operation, old_status, new_status, actor, initiator, trace_id)
  VALUES
    (tenant, ticket, TG_OP, OLD.status, NEW.status,
     ctx->>'actor', ctx->>'initiator', ctx->>'trace');
  RETURN NULL;
END $$;

CREATE TRIGGER log_status AFTER INSERT OR UPDATE OR DELETE ON tickets
FOR EACH ROW EXECUTE FUNCTION pg_temp.capture_status();

BEGIN;
SET LOCAL demo.audit = '{"tenant":7,"actor":"user:9","trace":"req:1"}';
UPDATE tickets SET status = 'queued' WHERE tenant_id = 7;
UPDATE tickets SET private_note = 'not logged' WHERE tenant_id = 7;
UPDATE tickets SET status = status;

-- Save the outer value in a psql variable before overriding it.
SELECT current_setting('demo.audit') AS outer_ctx \gset
SAVEPOINT inner_work;
SET LOCAL demo.audit = '{"tenant":7,"actor":"job:route","initiator":"user:9","trace":"req:1"}';
UPDATE tickets SET status = 'assigned' WHERE tenant_id = 7 AND id = 42;
RELEASE SAVEPOINT inner_work;
DO $$
BEGIN
  ASSERT current_setting('demo.audit')::jsonb->>'actor' = 'job:route',
         'RELEASE keeps the inner setting';
END $$;
SELECT set_config('demo.audit', :'outer_ctx', true);

SAVEPOINT abandoned;
SET LOCAL demo.audit = '{"tenant":7,"actor":"user:99","trace":"req:1"}';
DELETE FROM tickets WHERE tenant_id = 7 AND id = 43;
ROLLBACK TO SAVEPOINT abandoned;
RELEASE SAVEPOINT abandoned;
-- Rolling back the savepoint restored both the row and the previous setting.
UPDATE tickets SET status = 'closed' WHERE tenant_id = 7 AND id = 43;
COMMIT;

-- Same connection, new transaction, no inherited identity.
DO $$
BEGIN
  ASSERT nullif(current_setting('demo.audit', true), '') IS NULL;
  BEGIN
    UPDATE tickets SET status = 'unattributed';
    RAISE EXCEPTION 'Missing context accepted';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
  BEGIN
    PERFORM set_config('demo.audit', '{"tenant":8,"actor":"user:9","trace":"req:2"}', true);
    UPDATE tickets SET status = 'wrong tenant';
    RAISE EXCEPTION 'Tenant mismatch accepted';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
END $$;

BEGIN;
SET LOCAL demo.audit = '{"tenant":7,"actor":"user:9","trace":"req:3"}';
INSERT INTO tickets VALUES (7, 44, 'open', NULL);
DELETE FROM tickets WHERE tenant_id = 7 AND id = 44;
DO $$
BEGIN
  ASSERT (SELECT count(*) FROM changes WHERE ticket_id = 44) = 2;
  ASSERT EXISTS (SELECT FROM changes WHERE operation = 'INSERT' AND old_status IS NULL AND new_status = 'open');
  ASSERT EXISTS (SELECT FROM changes WHERE operation = 'DELETE' AND old_status = 'open' AND new_status IS NULL);
END $$;
ROLLBACK;

DO $$
BEGIN
  ASSERT (SELECT count(*) FROM changes) = 4;
  ASSERT (SELECT count(*) FROM changes WHERE new_status = 'queued' AND actor = 'user:9') = 2;
  ASSERT EXISTS (SELECT FROM changes WHERE ticket_id = 42 AND actor = 'job:route'
                 AND initiator = 'user:9' AND new_status = 'assigned');
  ASSERT EXISTS (SELECT FROM changes WHERE ticket_id = 43 AND actor = 'user:9'
                 AND old_status = 'queued' AND new_status = 'closed');
END $$;

SELECT seq, ticket_id, old_status, new_status, actor, initiator, trace_id, recorded_at
FROM changes ORDER BY seq;
