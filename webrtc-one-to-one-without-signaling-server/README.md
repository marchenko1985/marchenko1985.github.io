# Exchange WebRTC offers and answers manually between two browsers

I replaced the signaling server with copy and paste to see what each peer actually needed. The [demo source](demo.html.txt) uses a STUN server and waits for ICE gathering before displaying the local description. Save it as `demo.html` and open it in two browser tabs.

```mermaid
sequenceDiagram
    participant A as Initiator
    participant B as Peer
    A->>A: Create offer, set local description, gather ICE candidates
    A->>B: Copy local description
    B->>B: Set remote offer, create answer, gather candidates after setting it locally
    B->>A: Copy local description
    A->>A: Set remote answer
```

The initiator starts negotiation after preparing the data channel.

```js
const offer = await connection.createOffer()
await connection.setLocalDescription(offer)
```

Wait for the final `icecandidate` event with a null candidate. Send `JSON.stringify(connection.localDescription)` to the peer. The earlier `offer` object can lack the candidates gathered later. The peer parses the copied JSON as `offer`.

```js
await connection.setRemoteDescription(offer)
const answer = await connection.createAnswer()
await connection.setLocalDescription(answer)
```

After gathering completes on the peer, copy its local description back as `answer`.

```js
await connection.setRemoteDescription(answer)
```

![Manual exchange between two browsers](webrtc.gif)

Copying the descriptions is still signaling. Some networks require a TURN relay for connectivity. The demo only configures STUN, so success in two local tabs does not guarantee a direct connection between networks.

## Add a camera and microphone to the same exchange

My other version used `addStream` and `onaddstream`. Here is the equivalent with tracks. Serve the demo from localhost or HTTPS, add these elements before its script and use headphones if both tabs run on one machine.

```html
<video id="localVideo" autoplay muted playsinline></video>
<video id="remoteVideo" autoplay controls playsinline></video>
```

Add this after creating `connection` in both tabs. Install the listener before applying any remote description.

```js
connection.ontrack = ({ streams }) => {
  document.querySelector('#remoteVideo').srcObject = streams[0]
}

async function addCamera() {
  const stream = await navigator.mediaDevices.getUserMedia({
    audio: true, video: true
  })
  document.querySelector('#localVideo').srcObject = stream
  for (const track of stream.getTracks()) {
    connection.addTrack(track, stream)
  }
}
```

Insert `await addCamera()` just before `createOffer()` in step 1 and just before `createAnswer()` in step 3. The offer must include audio and video for the answer to accept them. If you already exchanged a data-only offer and answer, adding tracks requires another negotiation.

The second argument to `addTrack` groups the tracks into a stream on the receiving side. That is why the handler can use `streams[0]`. If autoplay is blocked, press play on the remote video.
