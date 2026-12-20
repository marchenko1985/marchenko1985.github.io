# Compare server-rendered and AJAX task lists on Google App Engine

Moving rendering to the browser also changed which tasks were visible. The first Python 2 prototype queried unfinished tasks for the signed-in author. The second queried every task. Signing in alone didn’t make the AJAX list private.

## Server-rendered version

![Server-rendered to-do list](126.png)

I started from a [Vogella App Engine example](http://www.vogella.de/articles/GoogleAppEngine/article.html). The [server example](server.txt) uses the Users API, `webapp` and Datastore. The list query binds the author.

```sql
WHERE author = :author and finished=false
```

The **Done** handler deletes the entity despite the presence of a `finished` flag. Both email and deletion used GET. A replacement should use protected state-changing requests and verify ownership for each task ID.

## AJAX version

![Task list updated through AJAX](213.png)

In the [jQuery example](ajax.txt), the active route is `/tasks`. GET returns JSON with `id`, `title` and `isDone` for each task. POST creates a task, PUT changes it and DELETE removes it. The alternative handler in a triple-quoted string never runs.

The manual body parser splits on `&` and `=`. A title like `A & B` is sent with encoded characters and needs form decoding. Use a form parser or JSON and insert titles as text. To restore the first version’s privacy, store an owner and enforce it on reads and writes.

These listings retain the original license notices and legacy runtime configuration for comparison. Neither is suitable for deployment as written.
