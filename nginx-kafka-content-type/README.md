# Check the Kafka REST Proxy Content-Type in Nginx

In June 2020 I wanted to enforce one rule in front of Kafka REST Proxy. Clients writing to a topic had to use the Avro v2 JSON media type. Clients listing topics or reading metadata could leave out the Content-Type header.

The easiest way to test it was to take Kafka out of the loop. I pointed Nginx at an HTTP echo server. If the echo server saw a request that should have been rejected, my rule was wrong.

## Three conditions and one word

The original configuration spelled out `BAD` one letter at a time. Here is the relevant part inside a location, with a shorter error message.

```nginx
set $bad "";
if ($request_method = POST) { set $bad B; }
if ($uri ~* /topics/.+) { set $bad "${bad}A"; }
if ($content_type != "application/vnd.kafka.avro.v2+json") {
    set $bad "${bad}D";
}
if ($bad = BAD) { return 400 "Unexpected Content-Type\n"; }
```

A GET with no header produced `AD`. A POST with the right header produced `BA`. Only a POST to a matching path with a missing or unexpected header produced all three letters.

## A version I would use for a replay

The original path expression also matched `/other/topics/demo` and nested routes. Here I restrict it to a single topic name, use a map for the two remaining conditions and return 415 for an unsupported media type. Save this in a file included from the `http` block. Port 18081 is a stand-in for the upstream.

```nginx
map "$request_method:$content_type" $reject_write {
    default 0;
    "POST:application/vnd.kafka.avro.v2+json" 0;
    ~^POST: 1;
}

server {
    listen 127.0.0.1:18080;

    location ~ ^/topics/[^/]+$ {
        if ($reject_write) { return 415; }
        proxy_pass http://127.0.0.1:18081;
    }

    location / {
        proxy_pass http://127.0.0.1:18081;
    }
}
```

An exact string entry in an Nginx map wins over a regular expression. Nginx compares those strings without regard to case, so the plus sign in `+json` is literal and `Application/Vnd.Kafka.Avro.V2+Json` also matches. The rule deliberately rejects parameters such as `; charset=utf-8`. The location uses the normalized path, so query parameters don't change the decision.

With both servers running, try these requests.

```sh
url=http://127.0.0.1:18080/topics/demo
curl -i "$url"
curl -i -X POST "$url"
curl -i -X POST -H 'Content-Type: application/json' "$url"
curl -i -X POST -H 'Content-Type: application/vnd.kafka.avro.v2+json' "$url"
```

The first and last requests reach the upstream. The middle two stop at Nginx. A POST to `/topics/` or `/topics/demo/partitions` also goes upstream because the rule leaves those routes alone.

The last request has no body. That is useful for testing the distinction between accepting a header and accepting a record. A real proxy still has to parse the payload and validate it against a schema. See the [Kafka message debugger example](/kafka-message-debugger/) for a request with a body.
