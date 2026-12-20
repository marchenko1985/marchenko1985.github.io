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
