# Connect to self-hosted Kafka 2.6.1 with SASL_SSL and a trusted certificate

When moving development workloads off Confluent Cloud I wanted the same Java client settings to work against a self-hosted broker. I used Kafka 2.6.1 with ZooKeeper and tested three pieces separately. A successful TCP connection to the bootstrap address was only the first check.

## Check the advertised host

`listeners` chooses where the broker binds. `advertised.listeners` supplies the addresses clients receive in metadata. A remote client can reach the bootstrap server and then fail when Kafka advertises localhost. Each broker needs an address reachable by the clients that use that listener.

```mermaid
sequenceDiagram
    Client->>Broker: Connect to bootstrap address
    Broker-->>Client: Metadata with broker and partition leader addresses
    Client->>Leader: Connect to advertised host
```

I temporarily used port 9093 for a separate plaintext listener and 9092 for the encrypted one. Advertising loopback does not restrict the bind address. Bind any local test listener explicitly to loopback and remove it afterward.

## Check TLS without changing authentication

A self-signed certificate worked only after the client trusted its issuer. I then used a Let’s Encrypt certificate for the broker FQDN. The client JVM already trusted that chain. Connecting as `localhost` failed because that name was absent from the certificate.

For this setup I combined the matching private key and full chain into a PKCS#12 keystore. The export command prompts for a password. Keep the output readable only by the broker account.

```bash
umask 077
openssl pkcs12 -export -in fullchain.pem -inkey privkey.pem   -name kafka -out server.keystore.p12
```

Certbot’s standalone HTTP challenge needed port 80. Renewing the PEM files alone does not replace the exported keystore. Rebuild it as part of renewal, then reload or restart the broker as appropriate and check the served certificate.

## Add SASL

PLAIN is the SASL mechanism. TLS supplies confidentiality and server authentication. `SASL_PLAINTEXT` was useful for isolating the login configuration in a local lab but exposes credentials on the wire.

These are the non-secret fields from the final single-broker setup, with the keystore type made explicit.

```properties
listeners=SASL_SSL://:9092
advertised.listeners=SASL_SSL://kafka.example.org:9092
security.inter.broker.protocol=SASL_SSL
sasl.mechanism.inter.broker.protocol=PLAIN
sasl.enabled.mechanisms=PLAIN
ssl.keystore.type=PKCS12
ssl.keystore.location=/etc/kafka/server.keystore.p12
```

The broker also needs the keystore and key passwords and `listener.name.sasl_ssl.plain.sasl.jaas.config`. The historical `PlainLoginModule` configuration included the broker’s login for outbound connections and `user_<name>` entries for accepted inbound users. Keep the real values in protected configuration. In a multiline Java properties file a continuation backslash must be the last character on its line.

My client used these settings plus a private `sasl.jaas.config` for its own identity.

```properties
bootstrap.servers=kafka.example.org:9092
security.protocol=SASL_SSL
ssl.endpoint.identification.algorithm=https
sasl.mechanism=PLAIN
```

```bash
bin/kafka-topics.sh --bootstrap-server kafka.example.org:9092   --command-config client.properties --list
```

Check TLS trust and hostname errors before SASL login errors, then check ACLs if authentication succeeds but a topic operation is denied. Authorization needs its own policy. Schema Registry, REST Proxy and Connect configuration were left for later.
