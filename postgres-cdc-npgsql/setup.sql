CREATE TABLE public.events (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ingested_at timestamptz NOT NULL DEFAULT now(),
  amount numeric NOT NULL,
  price numeric NOT NULL,
  currency text NOT NULL
);
CREATE TABLE public.applied_events (id bigint PRIMARY KEY);
CREATE TABLE public.minute_totals (
  bucket timestamptz NOT NULL,
  currency text NOT NULL,
  n bigint NOT NULL,
  native_value numeric NOT NULL,
  PRIMARY KEY (bucket, currency)
);
CREATE PUBLICATION demo_pub FOR TABLE public.events WITH (publish = 'insert');
SELECT * FROM pg_create_logical_replication_slot('demo_slot', 'pgoutput');
