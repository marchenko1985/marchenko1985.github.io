# Parse bounced Postfix deliveries from journald with Fluent Bit

I replayed a saved systemd journal before sending any rows to BigQuery. The Postfix SMTP client logged `status=bounced` in `MESSAGE`. The parser extracted the queue ID, recipient, relay, delays, DSN and diagnostic text.

Save this parser as `bounced.conf`. The [other Postfix parsers](parsers.conf) cover different message shapes.

```ini
[PARSER]
    name postfix_smtp_bounced
    format regex
    regex (?<id>[^:]+): to=<(?<to>[^>]+)>, relay=(?<relay>(none|[^\[]+))(\[(?<ip>[^\]]+)\]:(?<port>\d+))?, delay=(?<delay>[^,]+), delays=(?<receive>[^\/]+)\/(?<queue>[^\/]+)\/(?<conn>[^\/]+)\/(?<send>[^,]+), dsn=(?<dsn>[^,]+), status=(?<status>[^ ]+) \((?<msg>[^\)]+)\)
```

For the first pass I used JSON lines on stdout. The unit name and journal directory are specific to the host. Use a private test environment because messages can contain addresses and diagnostic data.

```ini
[SERVICE]
    Parsers_File bounced.conf

[INPUT]
    Name systemd
    Path /data/
    Systemd_Filter _SYSTEMD_UNIT=postfix@-.service
    Systemd_Filter _COMM=smtp
    Systemd_Filter_Type And
    Read_From_Tail Off
    Tag smtp

[FILTER]
    Name grep
    Match smtp
    Regex MESSAGE status=bounced

[FILTER]
    Name parser
    Match smtp
    Key_Name MESSAGE
    Parser postfix_smtp_bounced
    Reserve_Data Off
    Preserve_Key Off

[FILTER]
    Name grep
    Match smtp
    Exclude MESSAGE .+

[OUTPUT]
    Name stdout
    Match smtp
    Format json_lines
```

The useful diagnostic was to change `Exclude MESSAGE .+` to `Regex MESSAGE .+`. Successful parses remove the source field. Records that retain it reveal formats the regex missed. Test nested parentheses in SMTP replies because the original expression stops at a closing parenthesis.

After checking those cases I routed the `smtp` tag to the BigQuery output and table `postfix`. I used five retries and allowed unknown fields and skipped invalid rows. Those options can hide schema drift. Compare source and inserted counts and avoid replaying the same journal into a live table.

Postfix `header_checks = regexp:/etc/postfix/header_checks` can also log selected headers at cleanup time. Correlate them with delivery messages by queue ID on the same host. Avoid storing subjects or addresses unless needed.
