# Resolve Docker containers by name in both directions

Create one user-defined bridge. Run the interactive containers in separate terminals.

```bash
docker network create glusternet
docker run -it --rm --net=glusternet --network-alias g1 ubuntu bash
docker run -it --rm --net=glusternet --network-alias g2 ubuntu bash
```

Inside `g1` try `getent hosts g2` and reverse the names inside `g2`. My original test used `ping` from `iputils-ping`. Neither test needs published ports. [Original discussion](https://stackoverflow.com/questions/25324860/)
