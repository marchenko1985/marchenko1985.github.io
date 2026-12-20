# Serve one shell script through Nginx and fcgiwrap

Nginx passed a request to a FastCGI process. On Alpine I installed `fcgiwrap` and `spawn-fcgi`. The CGI response needs a blank line after the headers. Save this as `/site/demo.sh` outside the static document root and mark it executable.

```sh
#!/bin/sh

echo 'Content-Type: text/plain'
echo ''
echo 'Hello, world!'
```

With both processes in the same container, start the wrapper from an executable entrypoint script before Nginx starts. Let the Nginx worker group access the socket.

```sh
#!/bin/sh
spawn-fcgi -s /var/run/fcgiwrap.socket -U nginx -G nginx -M 660 -u nginx -g nginx /usr/bin/fcgiwrap
```

```nginx
location = /demo {
    include fastcgi_params;
    fastcgi_param SCRIPT_FILENAME /site/demo.sh;
    fastcgi_pass unix:/var/run/fcgiwrap.socket;
}
```

`curl -i http://localhost:8081/demo` should return `Hello, world!` if port 8081 maps to port 80. Keep the target fixed. Never turn a request path into an arbitrary executable name.

I also tried status codes, JSON and route parameters. Print `Status: 404 Not Found` before the blank line to change the status. Read `REQUEST_METHOD` and `QUERY_STRING` as data and bound POST reads using `CONTENT_LENGTH`. For content negotiation inspect `HTTP_ACCEPT` and emit the corresponding Content-Type. Avoid dumping the entire environment.

In a separate container I used `spawn-fcgi -n -p 8080 /usr/bin/fcgiwrap`. The absolute script path belongs to the FastCGI container. Restrict access to the FastCGI port. The [ingress-nginx variant](https://kubernetes.github.io/ingress-nginx/user-guide/fcgi-services/) used a FastCGI backend and parameter ConfigMap.
