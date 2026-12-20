# Golang WireGuard Console Client from scratch

> Have ended up with [following](https://github.com/mac2000/wireguard)

In previous [note](https://marchenko1985.github.io/kubernetes-wireguard) I had real fun with building custom web UI for WireGuard being deployed to Kubernetes with help of FastCGI and plain shell scripts

The idea was to protect access to UI with help of OAuth2 proxy configured against GitHub

But the problem overall is that created keys will be valid forever and need to managed somehow

Instead of dealing with that we are going to do everything in reverse, so keys will be ephemeral

Imagine that whenever our WireGuard server starts it does generate its own pair of keys, there is no peers yet and alongside there is an small API which we will talk about later

On a client side we will have really small console application which will act as an VPN client

The flow will be following:

- whenever console app starts - we are going to authenticate user with help of openid connect device flow (here we will have fancy 2FA if needed and may use any provider we want like Google, Microsoft, ...)
- after successfull registration we are going to create our own key pair
- ther we are going to send access key whih we received after registration and our public key to the server
- server will check access token against user info endpoint to check if it is walid
- then server may check if user should have access and if so add its public key as peer so user may proceed and connect
- after successfull communication with our api console app will create tunnel and configure it
- if everything succeed we will configure interface ip address, routing table and dns

[Azure Device Flow Authentication in Go](https://moiaune.dev/2021/10/22/azure-device-flow-authentication-in-go/) - really awesome article with details and sample of how can it be done

Also [here](https://marchenko1985.github.io/microsoft-graph-aad-users) at bottom you may found curl examples for device flow which is pretty straight forward

For the console app itself here is an starting point example:

[Full example `main.go`](main.go)

Notes:

- ofcourse it is not completed client but it is an starting point, it is possible to build anything with it
- for windows to work i needed to download [wintun.dll](https://www.wintun.net/) and put it somewhere where it will be accessible (for example to system32) after that it did worked out as well
- because of how everything configured keys are ephemeral and will be created each time
- to cleanup old keys, on server side, by schedule we will just remove keys that has big last handshake time
- we do not care about revoking keys anymore
