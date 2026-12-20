# WebRTC one to one without signaling server

To make peer to peer connection users should exchange so called `sdp` which determines a way to exchange data directly between browsers without servers

Usually in all demos there is websocket server which is used to handle this exchange but for better understanding of how it works we are going to exchange this by hands

## How WebRTC connection established

![wertc one to one without signaling server flow](https://www.plantuml.com/plantuml/svg/TP113i8W44Ntd6BIlHTmOLgyWR5nZNHQ9w5WXcbxVMabIXDTaVpXVTvGHp4iq-YK4XA7KDtmVhcU8NW42Tkna3p2911fyCQH7o0YpyYLKiPAOAZQ541JWOdGDhjGlqEjLDl0uPJ6S0JBQ0GXz3rocKSK85a15wnnq66qJ4-Xu3-ytkxvBjCg1TzOWD4YpOXvldOnZY6zLfOLK7OnFYwhpBxjlumkf9DCndylyqD0rObAl_u2)

Note that this is kind of simplified (there is no exchange of ice candidates) but in general it is how it works

![wertc one to one without signaling server demo](webrtc.gif)

[Download the complete WebRTC demo source](demo.html.txt). Save it as `demo.html` to try it locally.

So from initiator side we are:

```js
const offer = await connection.createOffer()
await connection.setLocalDescription(offer)
```

Then sending this `offer` to peer and on his side we are:

```js
await connection.setRemoteDescription(offer)
const answer = await connection.createAnswer()
await connection.setLocalDescription(answer)
```

Then sending this `answer` back to initiator and on his side we are:

```js
await connection.setRemoteDescription(answer)
```

Note that I have missed ice candidates exchanges here to reduce example size and give better understanding of what is going on
