# Connect to CloudSQL via proxy

[https://cloud.google.com/sql/docs/mysql/connect-docker](https://cloud.google.com/sql/docs/mysql/connect-docker)

```bash
docker run -it --rm -v $PWD/rabota-f483df6f6774.json:/config -p 3306:3306 gcr.io/cloudsql-docker/gce-proxy /cloud_sql_proxy -instances=majestic-cairn-171208:europe-west1:matching=tcp:3306 -credential_file=/config

docker run -it --rm mysql mysql -h192.168.0.101 -uroot -p******** -D mysql -e 'select 1'
```

NOTICE: Do not forget to change 192.168.0.101
