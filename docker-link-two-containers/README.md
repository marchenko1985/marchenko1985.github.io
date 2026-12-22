# Resolve Docker containers by name in both directions

Create one user-defined bridge. Run the interactive containers in separate terminals.

```bash
docker network create glusternet
docker run -it --rm --net=glusternet --network-alias g1 ubuntu bash
docker run -it --rm --net=glusternet --network-alias g2 ubuntu bash
```

Inside `g1` try `getent hosts g2` and reverse the names inside `g2`. My original test used `ping` from `iputils-ping`. Neither test needs published ports. [Original discussion](https://stackoverflow.com/questions/25324860/)

## Why the network was called glusternet

I found the same aliases in a September 2016 GlusterFS lab. Two containers, `g1` and `g2`, were storage peers. A third, `c2`, was the client. The names mattered beyond the initial connection because the client needed to resolve the storage addresses returned by the server.

These are the commands I kept. They assume Gluster is already running on both servers, each with its own empty brick directory at `/mnt/repl`. The client needs the GlusterFS mount helper and permission to mount a FUSE filesystem. The plain Ubuntu shells above only demonstrate name resolution.

```sh
# On g1
gluster peer probe g2
gluster peer status
gluster volume create repl replica 2 transport tcp g1:/mnt/repl g2:/mnt/repl
gluster volume start repl
gluster volume info repl

# On c2, attached to the same Docker network
getent hosts g1 g2
mkdir -p /mnt/repl
mount -t glusterfs g1:/repl /mnt/repl
seq 1 10 | while read -r n; do
    echo "This is File$n" > "/mnt/repl/file$n"
done
ls /mnt/repl
```

The spelling is easy to mix up. `g1:/repl` names the logical volume used to fetch the configuration. `g1:/mnt/repl` names one server's backing directory. The identical local directory name on the client was just a mount point. Write through the mount and leave the brick directories alone.

The old setup forced volume creation on disposable container storage. I omitted that override here. Use dedicated storage if recreating it. The transcript stops during a reconnect attempt, so I can't say whether the files healed after a peer returned. Two containers on one Docker host also share a failure domain.
