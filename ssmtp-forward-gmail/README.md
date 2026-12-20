# How a Bash script relayed mail through Gmail with sSMTP

I wanted to send notifications from a Linux job without operating a mail server. In the old setup `mailutils` supplied the `mail` command and sSMTP forwarded the message to Gmail. These were the transport settings in `/etc/ssmtp/ssmtp.conf`.

```ini
mailhub=smtp.gmail.com:587
UseSTARTTLS=YES
FromLineOverride=YES
```

The local user mapping in `/etc/ssmtp/revaliases` selected a sender. The authenticated account still had to be allowed to send as that address. I tested the sendmail-compatible interface with a single message.

```bash
printf '%s\n' 'Job finished' | mail -s 'Relay test' recipient@example.org
```

This is a record of the old routing setup. sSMTP is obsolete and Gmail’s sign-in requirements have changed. Use a maintained relay client with supported authentication and keep credentials out of scripts. See also [the PHP mail configuration](../../../2018/12/ssmtp/README.md).
