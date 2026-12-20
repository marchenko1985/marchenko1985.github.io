# Listen for HTTP and UDP on the same port in Node.js

I was exploring UDP discovery for a service that also served HTTP. TCP and UDP have separate port spaces, so the same number works for both listeners without `reuseAddr`. This local version replaces the LAN broadcast with a datagram sent directly to the server.

```js
const http = require('http')
const dgram = require('dgram')
const port = Number(process.env.PORT || 3000)
const host = '127.0.0.1'

http.createServer((req, res) => {
  res.setHeader('Content-Type', 'application/json')
  res.end(JSON.stringify({ success: true, message: 'ok' }))
}).listen(port, host)

const socket = dgram.createSocket('udp4')
socket.on('message', (data, sender) => {
  socket.send(data.toString().toUpperCase(), sender.port, sender.address)
})
socket.bind(port, host)
```

Run the server and try `curl http://127.0.0.1:3000/`. This separate Node client should receive `HI` on its own ephemeral UDP port.

```js
const socket = require('dgram').createSocket('udp4')
socket.once('message', data => {
  console.log(data.toString())
  socket.close()
})
socket.send('hi', Number(process.env.PORT || 3000), '127.0.0.1')
```

The original discovery client enabled broadcast with `setBroadcast(true)` after binding. Broadcast depends on the network and may elicit more than one response. A discovery client needs a timeout even if no server answers.
