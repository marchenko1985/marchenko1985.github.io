# wrapper to send logs of any program to bigquery

Imagine you have some service running somewhere on VM

This service has json logs which you want to have in BigQuery

To do so usually we are start fighting with things like [logstash](https://marchenko1985.github.io/logstash-decode-mime-mail-subject), [fluentbit](https://marchenko1985.github.io/fluentbit-postfix-bounced-bigquery), etc

Which at the end may be written as a simple tools that reads file, stores offset, parses lines and send them to BigQuery

But the question is: why at all we need to touch disk and do all that?

Why not instead wrap service and mirror its stdout

Here is pseudo code of what it might look like:

```go
cmd := exec("/usr/bin/some-service", "arg1")
cmd.Stdout = io.MultiWriter(os.Stdout, mirror) // here is the trick
cmd.Run()
```

For example lets have small http server

`server/server.go`

```go
package main

import (
	"fmt"
	"log"
	"net/http"
	"os"
)

func main() {
  fmt.Println("Starting server")

  http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
    q := r.URL.Query()
    name := q.Get("name")
    if name != "" {
      fmt.Fprintf(os.Stdout, `{"name":"%s","message":"request","level":"info"}` + "\n", name)
      w.Write([]byte("Hello " + name + "!\n"))
    } else {
      fmt.Fprintln(os.Stderr, `{"name":"unknown","message":"request","level":"warn"}`)
      w.Write([]byte("Hello World!\n"))
      fmt.Println("got request without name")
    }
  })

  err := http.ListenAndServe(":8080", nil)
  if err != nil {
    log.Fatal(err)
  }
  fmt.Println("Listening localhost:8080")
}
```

By intent it is trying to behave like an app writing json logs but from time to time there are non json output

And here is our mirrorer:

[Full example `wrapper/wrapper.go`](wrapper/wrapper.go)

Notes to consider:

- `io.Pipe` is blocking, which means if we have non buffered channel everything will be blocked till data is processed and if child process is dependant on stdout it will also be blocked, that's why we are creating buffered channel
- from my experiments it seems that it does eat predictable amount of memory which may be even better, e.g. won't grow forewer and cause OOM

Having that we may wrap call to our service with this wrapper and have all our logs being send directly to BigQuery without need to touch disk at all

To check how it works i ran something like:

```bash
for i in {1..20}
do
curl "http://localhost:8080/?name=$i"
done
```

as expected stdout on both sides was written immediatelly and little bit later i see desired

```
Starting server
{"name":"1","message":"request","level":"info"}
...
{"name":"20","message":"request","level":"info"}
saved batch of 5 entries, 5 total
saved batch of 5 entries, 10 total
saved batch of 5 entries, 15 total
saved batch of 5 entries, 20 total
```

The only thing left is to modify systemd config to run wrapper instead of actual program and we are done
