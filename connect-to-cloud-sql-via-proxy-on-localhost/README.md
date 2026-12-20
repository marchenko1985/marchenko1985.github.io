# Connect a local MySQL client through the Cloud SQL Auth Proxy in Docker

I wanted a local TCP endpoint for Cloud SQL. The original command used the first-generation proxy. With [Cloud SQL Auth Proxy v2](https://cloud.google.com/sql/docs/mysql/connect-auth-proxy), bind the proxy to the container network and publish the port only on the host loopback interface.

```bash
docker run --rm -p 127.0.0.1:3306:3306 \
  -v "$GOOGLE_APPLICATION_CREDENTIALS:/config/key.json:ro" \
  gcr.io/cloud-sql-connectors/cloud-sql-proxy:2 \
  --address=0.0.0.0 --port=3306 --credentials-file=/config/key.json \
  PROJECT:REGION:INSTANCE
```

Set the environment variable to an absolute credential file path readable by the container user. The identity needs Cloud SQL Client access. Keep the container on a trusted network. Connect with `mysql -h 127.0.0.1 -P 3306 -u USER -p` to force TCP. The proxy authenticates the connection to the instance. MySQL still checks the database login.
