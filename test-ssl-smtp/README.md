# Check an SMTP TLS connection from the command line

I tested `smtp.gmail.com` and `smtp.ukr.net` with implicit TLS on port 465. To inspect the handshake and advertised extensions without sending a message, use the hostname supplied by your provider.

```bash
host=smtp.gmail.com
openssl s_client -connect "$host:465" -servername "$host" \
  -verify_hostname "$host" -verify_return_error -crlf
```

After the `220` greeting, enter these lines one at a time.

```text
EHLO client.example
QUIT
```

A `250` response lists capabilities. This checks the TLS connection and SMTP greeting only. On a submission endpoint that requires STARTTLS, use `-starttls smtp` with the documented port, commonly 587.

My old notes included AUTH PLAIN examples. Base64 is reversible, so I removed the encoded values. Never paste a password into a shared terminal transcript or send credentials over a plain Telnet session.
