# Send a webhook to two handlers with Nginx

I had one webhook URL and a working ManyChat integration. I wanted to observe incoming requests in a second handler without asking the sender to deliver twice. Only the original handler should decide which response the sender sees.

The folder was called `nginx-mirror`, but the July 2023 configuration used `post_action`. That distinction matters if the second handler expects the first to have finished.

## What the original proxy did

Here is the local version of the two locations inside the server. I replaced the cloud function with a second loopback receiver.

```nginx
location / {
    proxy_pass http://127.0.0.1:18081;
    post_action @copy;
}

location @copy {
    rewrite (.*) /echo$1 break;
    proxy_pass http://127.0.0.1:18082;
}
```

The named location runs during finalization of the main request. The rewrite adds the function's `/echo` prefix and keeps the arguments. The second `proxy_pass` has no URI part because the location is named. This version passes request headers through. Use synthetic traffic only.

## What I would use to observe a request

When the copy can run independently of the primary response, Nginx has a documented [mirror module](https://nginx.org/en/docs/http/ngx_http_mirror_module.html). It creates a background subrequest and ignores its response. This is also a convenient way to compare a new parser with an existing one.

```nginx
events {}
http {
    server {
        listen 127.0.0.1:18080;

        location / {
            mirror /_copy;
            proxy_pass http://127.0.0.1:18081;
        }

        location = /_copy {
            internal;
            proxy_pass_request_headers off;
            proxy_set_header Content-Type $http_content_type;
            proxy_pass http://127.0.0.1:18082/echo$request_uri;
        }
    }
}
```

The copy location is internal. Without the explicit URI on its `proxy_pass`, it is easy to end up testing the wrong path. Here `$request_uri` includes the original query string.

## Reproduce the failure case

Save the configuration as `nginx.conf`. Run these two local receivers with Python 3 and start Nginx with `nginx -c "$PWD/nginx.conf" -g 'daemon off;'` in another terminal.

```python
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread

class Receiver(BaseHTTPRequestHandler):
    def do_POST(self):
        port = self.server.server_port
        body = self.rfile.read(int(self.headers.get("Content-Length", "0")))
        print(port, self.path, body, "cookie present", "Cookie" in self.headers)
        copy = port == 18082
        self.send_response(503 if copy else {"/foo": 404, "/bar": 500}.get(self.path, 200))
        self.end_headers()
        self.wfile.write(b"BBB" if copy else b"AAA")

def serve(port):
    ThreadingHTTPServer(("127.0.0.1", port), Receiver).serve_forever()

Thread(target=serve, args=(18082,), daemon=True).start()
serve(18081)
```

```sh
for path in 'acme?foo=bar' foo bar; do
    curl -i -b 'demo=yes' -d HELLO "http://127.0.0.1:18080/$path"
done
```

On Nginx 1.28.0 I saw the following with the mirror configuration.

| Primary path | Copy path | Copy status | Client status |
|---|---|---|---|
| /acme?foo=bar | /echo/acme?foo=bar | 503 | 200 |
| /foo | /echo/foo | 503 | 404 |
| /bar | /echo/bar | 503 | 500 |

Both receivers got a POST with `HELLO`. Only the primary got the cookie. I also tried the same header filtering with the old `post_action` locations and got the same paths, bodies and statuses. A copy arriving says nothing about whether the primary accepted the event.

## Where this stops working

- The mirror reads the request body by default before creating the subrequest. For a large streaming upload that can change buffering and latency. For metadata only, set `mirror_request_body off` in the main location and disable the body and clear `Content-Length` in the copy location.
- Dropping headers still leaves the body and query string. Both can contain private data. A webhook signature can also depend on the exact URL. Use an approved receiver and avoid forwarding real credentials or replaying side effects.
- No retry queue exists here. A primary success can hide a failed copy. A primary failure can cause the sender to retry and duplicate a successful copy. For guaranteed processing, persist the event first and deduplicate on a stable event ID.
