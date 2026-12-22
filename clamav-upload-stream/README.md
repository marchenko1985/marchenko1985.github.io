# Scanning an upload with ClamAV before saving it in Node.js

In September 2019 I talked to our security team about scanning uploaded files. Some of the commercial options we discussed cost a small fortune. Could we get useful results with a free scanner?

I built a small upload form, put ClamAV next to the Node.js application and tried it. I remember being pleasantly surprised by how well it worked. What survived from the experiment is the integration. I have no saved detection rates, timings or side-by-side comparison with the paid products.

## Where the scanner fits

I started with the usual multipart upload. The browser sent a single file in a field called `files`. Busboy parsed the request and gave me a readable stream for that part. I had a line to write it to disk. I ended up commenting it out and passing the same stream to the scanner instead.

Here is the relevant part of the demo, trimmed and with the three callback outcomes spelled out. It uses the 2019 APIs from Express 4, Busboy 0.3 and `clamav.js` 0.12.

```js
const express = require("express")
const Busboy = require("busboy")
const clamav = require("clamav.js")
const app = express()

app.post("/", (req, res) => {
  const parser = new Busboy({ headers: req.headers })
  parser.on("file", (field, file, filename) => {
    const scanner = clamav.createScanner(3310, "127.0.0.1")
    scanner.scan(file, (error, object, malicious) => {
      if (error) return res.status(503).json({ result: "Scan failed" })
      if (malicious) return res.json({ filename, result: malicious })
      res.json({ filename, result: "OK" })
    })
  })
  req.pipe(parser)
})

app.listen(3000)
```

The original handler returned errors in the same JSON field as the verdict. I separated them above because a caller needs to distinguish “nothing detected” from “the scanner couldn't finish.” With Busboy 1.x the factory is called without `new` and the third file callback argument is an info object containing `filename`.

I used one Docker container with Supervisor running three processes.

| Process | Job |
| --- | --- |
| `node server.js` | Accept the form on port 3000 and return the verdict |
| `clamd` | Keep the signatures loaded and scan the stream over TCP on port 3310 |
| `freshclam` | Keep the signature database current |

Node connected to loopback. If rebuilding this, I would explicitly set `TCPAddr 127.0.0.1` alongside `TCPSocket 3310` in `clamd.conf` and expose only the web endpoint. Check that the daemon has loaded its signatures before accepting uploads. Keeping those signatures fresh and the daemon available is part of the cost even with a free scanner.

## What I would check on a replay

```sh
printf 'ordinary text\n' > sample.txt
curl -F 'files=@sample.txt' http://localhost:3000/
```

For that file I would expect `{"filename":"sample.txt","result":"OK"}`. Then I would use the [harmless EICAR test file](https://www.eicar.org/download-anti-malware-testfile/) to check that a detection reaches the caller. Finally I would stop the scanner and check that the upload is rejected or held for retry. These checks exercise the plumbing. They say little about detection quality on real uploads.

## The file is gone when the verdict arrives

That was fine for a demo whose entire job was to answer “what did the scanner say?” A real upload endpoint usually has to keep the file. Trying to pipe the stream to storage inside the scan callback is too late. The scanner has already consumed it.

I would write the bytes to private quarantine while scanning, or scan the quarantined object afterwards. Release only the exact version that passed, after both the write and the scan have completed. Reject truncated uploads and treat timeouts and size-limit errors as incomplete scans.

The form also hid a second issue. The handler sends one HTTP response per file, which works only for the single file I picked in the browser. For multiple files, collect one verdict per stream and wait for both multipart parsing and all scanner callbacks before replying. The parser can finish while the scanner is still working.
