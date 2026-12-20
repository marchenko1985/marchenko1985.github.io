# Mirror a child process’s NDJSON stdout into Go batches

Instead of writing logs to disk for a collector, I tried a wrapper around a service running on a VM. Use `exec.Command` to launch the child and connect stdout to both the terminal and a pipe.

```go
reader, writer := io.Pipe()
cmd.Stdout = io.MultiWriter(os.Stdout, writer)
cmd.Stderr = os.Stderr
```

In the [Go prototype](wrapper/wrapper.go), a scanner reads one JSON object per line. A channel feeds batches of five events or a two-second timer. The sample starts `go run ./server/server.go`, so substitute your own command. The BigQuery insert is commented out. This tested batching, not durable delivery.

`io.Pipe` has no internal buffer. When the consumer falls behind, the queue can fill and eventually block the child. The sample queue holds up to a million maps, so stable memory in one run says little about peak use. Limit record size deliberately, check `scanner.Err()` and handle non-JSON startup messages. On exit close the pipe writer, drain the scanner and channel, flush the last batch and wait for the uploader before returning the child’s exit status.
