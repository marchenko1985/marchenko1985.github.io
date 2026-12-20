# What an MX lookup can tell an ASP.NET registration form

The original goal was to filter bogus sign-ups by checking whether the domain in an email address could receive mail. A DNS lookup can catch some typos. Only a confirmation message tests whether the person registering can read mail at that address.

For a manual check with a known domain:

```text
nslookup -type=MX example.com
```

The 2010 prototype split the input at `@`, passed the suffix to `cmd /c` and parsed English output from `nslookup`. That let untrusted input reach a shell and confused a missing record with a missing domain. In application code, parse the address and use a DNS resolver that returns structured answers.

| DNS result | Interpretation |
|---|---|
| Ordinary MX records | The domain advertises mail exchangers. The mailbox may still be absent. |
| No MX records | SMTP can fall back to the domain's address records. |
| A single null MX (`0 .`) | The domain explicitly declines mail. |
| NXDOMAIN | The queried domain does not exist. |
| Timeout or SERVFAIL | The lookup was inconclusive. Allow a retry. |

The [SMTP routing rules](https://www.rfc-editor.org/rfc/rfc5321#section-5.1) explain address fallback. [Null MX](https://www.rfc-editor.org/rfc/rfc7505) was standardized after the original experiment.
