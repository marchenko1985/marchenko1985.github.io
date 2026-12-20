# Query remote JSON from PostgreSQL with PL/Python

I wanted to join data from a third-party service with local rows. For a throwaway test I installed the PL/Python package matching PostgreSQL and enabled `plpython3u`. The suffix means untrusted. The function can access resources as the database OS user. Only run this experiment in an isolated database with controlled egress.

```sql
CREATE EXTENSION IF NOT EXISTS plpython3u;

CREATE OR REPLACE FUNCTION get_remote_data()
RETURNS TABLE (user_id int, id int, title text)
LANGUAGE plpython3u AS $$
import json
from urllib.request import urlopen

with urlopen('https://jsonplaceholder.typicode.com/posts', timeout=5) as response:
    posts = json.load(response)
for post in posts:
    yield (post['userId'], post['id'], post['title'])
$$;

SELECT * FROM get_remote_data() LIMIT 3;
SELECT count(*) FROM get_remote_data();
```

The original count was 100. Each query caused another fetch. `LIMIT 3` did not reduce the downloaded JSON because the function parsed the whole response first. I also tried Python requests, which required another package in the server environment.

A slow endpoint holds a database worker while it waits. For repeated joins I would import into a staging table on a schedule and record the refresh time. A [foreign data wrapper](https://wiki.postgresql.org/wiki/Foreign_data_wrappers) is another option if the source supports useful filtering.
