# Run Elasticsearch 7.6 and Kibana alongside an existing 6.x installation

I kept the 6.x instance running and assigned the test stack separate names, ports and storage. Save as `compose.yaml` and start it with `docker compose -p es760 up -d`. These historical images are for an isolated test.

```yaml
services:
  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:7.6.0
    environment:
      discovery.type: single-node
      cluster.name: es760
    ports:
      - "127.0.0.1:9760:9200"
    volumes:
      - data:/usr/share/elasticsearch/data
  kibana:
    image: docker.elastic.co/kibana/kibana:7.6.0
    environment:
      ELASTICSEARCH_HOSTS: '["http://elasticsearch:9200"]'
    ports:
      - "127.0.0.1:5760:5601"
volumes:
  data: {}
```

The host reaches Elasticsearch at `http://127.0.0.1:9760` and Kibana at `http://127.0.0.1:5760`. Inside Compose, Kibana uses the service name and port 9200. Follow startup with `docker compose -p es760 logs -f`. The named volume survives `docker compose -p es760 down`. Never point two versions at the same data directory.
