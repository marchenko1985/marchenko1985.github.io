# Separate public and admin APIs with PostgREST and PostgreSQL schemas

The blog experiment used PostgreSQL 17 and two PostgREST instances for login, moderation, likes and bans. The useful part was separating the public and admin APIs by schema while keeping the underlying tables together.

## Replay the experiment

The [local demo](blog-demo.zip) includes the eight dbmate migrations, seed data, Compose file and eleven Hurl files recovered from the April archive. I compared the archived Compose file and both linked SQL migrations with the original excerpts. All three matched byte for byte.

Unpack the ZIP into a fresh directory and run this from the directory containing `compose.yml` with Docker Compose v2.

```bash
docker compose --profile test run --rm tests
```

This starts PostgreSQL, applies the migrations, seeds the blog, starts both APIs and runs the tests. A clean replay of the ZIP passed **11 files and 52 requests** with PostgreSQL 17.12 and PostgREST 16.8. The images use floating tags, so record their versions if you repeat it.

Try `curl http://localhost:3000/articles` while the services are still running. Tests change the data. To repeat from the original seed, discard **only this disposable demo’s** containers and volumes with `docker compose --profile test down -v` from the same directory.

Keep this experiment local. The database owner connection, signing keys and user passwords are public demo values. The packaged version binds ports to loopback, runs Hurl serially and disables dbmate’s schema dump so the migrations can be mounted read-only. In my cloud environment Hurl initially got HTTP 403 while the same login worked on localhost. Adding the Compose service names `external,internal` to the test container’s `NO_PROXY` and `no_proxy` fixed it.

## Three schemas, two PostgREST instances

```
public    → tables, triggers, helpers (no direct API routes)
external  → views + functions for public-facing API (port 3000)
internal  → views + functions for admin/intranet API (port 3001)
```

In the [Compose configuration](compose.yml.txt), the public instance sets `PGRST_DB_SCHEMAS=external` and the admin instance sets `PGRST_DB_SCHEMAS=internal`. This kept newly created tables and helper functions in `public` out of the automatically generated routes.

Exposed views and functions can still reach those tables. Check their privileges and the roles allowed to call them. The two instances also use separate JWT signing secrets so that a public token fails signature verification on the admin API.

## Scopes instead of Postgres roles

The API switched between two request roles, `anonymous` and `authenticated`. Instead of creating a role per permission level (client, moderator, admin...), permissions live as JWT scopes:

```sql
CREATE TABLE public.user_scopes (
  user_id    INTEGER NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  scope      TEXT NOT NULL,
  granted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  granted_by INTEGER REFERENCES public.users(id),
  PRIMARY KEY (user_id, scope)
);
```

Adding a new permission = inserting a row, no DDL. Scopes are checked in views and triggers via a helper:

```sql
CREATE FUNCTION public.has_scope(scope text) RETURNS BOOLEAN AS $$
  SELECT coalesce(
    (current_setting('request.jwt.claims', true)::jsonb->'scopes') ? scope,
    false
  );
$$ LANGUAGE sql STABLE;
```

Login collects scopes from the table and bakes them into the JWT. Refresh re-reads from db, so scope changes take effect on next refresh without waiting for token expiry.

## Views as the API layer

This is where it gets interesting. Same table, different views per audience:

```sql
-- external: filtered, safe for public
CREATE VIEW external.articles AS
  SELECT p.id, p.title, u.username AS author,
         p.created_at, p.updated_at, p.views, p.likes_count
  FROM public.posts p
  JOIN public.users u ON u.id = p.created_by
  WHERE NOT p.is_deleted AND NOT u.is_banned AND NOT u.is_deleted
    AND (public.has_scope('moderation:write')    -- 👈 moderators see everything
         OR p.is_approved = true                  -- 👈 public sees only approved
         OR p.created_by = public.current_user_id()); -- 👈 authors see own pending

-- internal: everything, no filters
CREATE VIEW internal.articles AS
  SELECT p.id, p.title, u.username AS author,
         p.is_approved, p.is_deleted, p.views, p.likes_count,
         p.created_at, p.updated_at
  FROM public.posts p
  JOIN public.users u ON u.id = p.created_by;
```

See the [article views and write triggers](articles.sql). Start with `external.articles` and follow a write through `external.articles_insert()`.

## RPC for multi-table operations

Where views are not enough -- stored functions. `like_article` does insert + counter increment atomically, `ban_user` sets a flag and recalculates likes_count only for affected articles.

The [likes migration](likes.sql) includes `external.like_article()`, `external.unlike_article()` and the counter recalculation helper.

Ban is reversible -- `is_banned` is just a filter in the view. Unban flips the flag, recalculates likes, everything reappears.

## JWT signing with pgjwt

PostgREST only validates tokens, it does not sign them. The stock postgres image does not include [pgjwt](https://github.com/michelp/pgjwt) as an extension, so you copy the SQL functions. Login is a stored function in each schema that signs with its own secret:

```sql
CREATE FUNCTION public.build_jwt(p_user public.users, p_secret_setting text) RETURNS TEXT AS $$
DECLARE _scopes JSONB;
BEGIN
  SELECT coalesce(jsonb_agg(scope), '[]'::jsonb) INTO _scopes
  FROM public.user_scopes WHERE user_id = p_user.id;

  RETURN public.sign(json_build_object(
    'role', 'authenticated', 'user_id', p_user.id,
    'username', p_user.username, 'scopes', _scopes,
    'exp', extract(epoch FROM now())::integer + 3600
  ), current_setting(p_secret_setting));  -- 👈 reads from ALTER DATABASE ... SET
END;
$$ LANGUAGE plpgsql STABLE;
```

Key rotation works via JWKS -- `PGRST_JWT_SECRET` accepts `{"keys":[...]}` with multiple keys. PostgREST tries all keys when JWT has no `kid` claim. Add new key, update signing secret, remove old after tokens expire.

## Testing with hurl

Three cases explain why I kept the database design alongside the endpoints.

- In `tests/external/02-articles.hurl` an anonymous reader sees two approved articles. Alice sees a third, her own pending article. When Bob tries to update Alice’s hidden draft, the view filters it out. The test only asserts HTTP 204. To prove the draft stayed unchanged, read it back as Alice and check the title.
- In `tests/external/04-permissions.hurl` the public API returns 404 for four internal routes. In `tests/internal/03-moderation.hurl` the route exists but Alice gets 403. These assertions check schema exposure and action permissions separately.
- In `tests/internal/04-ban-user.hurl` the test records an article’s likes, bans Bob, verifies that his articles disappear and the count drops, then unbans him. To follow the change, read migrations 6 and 7 together. Filtering the article list alone would leave stale counters.

Here is a shortened example of passing a login result into the next request.

```hurl
# Anonymous: sees only approved articles
GET {{external_url}}/articles
HTTP 200
[Asserts]
jsonpath "$" count == 2

# Login, capture token
POST {{external_url}}/rpc/login
Content-Type: application/json
{"email": "alice@example.com", "pass": "alice123"}
HTTP 200
[Captures]
alice_token: jsonpath "$"

# Alice creates article
POST {{external_url}}/articles
Authorization: Bearer {{alice_token}}
Content-Type: application/json
Prefer: return=representation
{"title": "Test article"}
HTTP 201
[Asserts]
jsonpath "$[0].author" == "alice"
```

```bash
docker compose --profile test run --rm tests
```

## Adding a migration

Add the next timestamped SQL file under `db/migrations` with dbmate’s `-- migrate:up` and `-- migrate:down` sections. Put disposable examples in `db/seeds/dev.sql`. The Hurl command lists filenames explicitly, so add a new test file to `compose.yml` as well. Rebuild from an empty demo database to check the full sequence.

## Notes

- PostgREST switches roles per request. By default PostgreSQL checks access to underlying tables using the view owner. A `security_invoker` view uses the caller instead. Check function execution grants separately and review each `SECURITY DEFINER` function’s owner and search path.
- GET requests in PostgREST = read-only transactions. Cannot do side effects (view counter increment) during reads. Only through RPC (POST)
- Column-level SELECT grants technically work in PostgreSQL, but PostgREST does `SELECT *` on bare GET which breaks everything if any column is restricted. Use views to control visible columns instead
- `PGRST_OPENAPI_SERVER_PROXY_URI=http://localhost:3000` -- without this Swagger UI tries to hit `0.0.0.0:3000` and the browser blocks it
- `PGRST_OPENAPI_SECURITY_ACTIVE=true` -- enables the Authorize button in Swagger
- PostgREST container has no curl, wget, nc, or bash -- healthchecks with these tools are impossible. Use hurl's `--retry` for test startup ordering
- A `DELETE` can return 204 after matching zero rows. A row filtered out by the view never reaches the row-level `INSTEAD OF` trigger. The ownership check in `articles_delete()` protects visible rows. If the API needs an explicit failure for zero matches, check the affected row count in an RPC and avoid disclosing whether a hidden row exists.
- Impersonate function signs with the *external* secret intentionally -- the returned token only works on the public API, preventing privilege escalation to the admin API
