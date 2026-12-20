# Which Redis Pub/Sub subscribers receive a message sent to a replica?

In my two-instance experiment, publishing on the primary reached both subscribers. Publishing on the replica reached only its own subscriber. This was ordinary Redis replication, outside Redis Cluster.

```bash
docker network create pubsub-demo
docker run -d --rm --network pubsub-demo --name r1 redis:alpine
docker run -d --rm --network pubsub-demo --name r2 redis:alpine
docker exec r2 redis-cli REPLICAOF r1 6379
docker exec r2 redis-cli INFO replication
```

Wait for `master_link_status:up`. In separate terminals subscribe on `r1` and `r2` with `docker exec -it r1 redis-cli SUBSCRIBE mypubsub`, changing the container name for the second terminal. Wait for both acknowledgements.

```bash
docker exec r1 redis-cli PUBLISH mypubsub HelloFromMaster
```

```bash
docker exec r2 redis-cli PUBLISH mypubsub HelloFromSlave
```

Compare the messages printed by both subscribers. The integer returned by `PUBLISH` on the primary does not count subscribers reached through replication. Pub/Sub has no stored history for clients that reconnect later.
