# Decode an RFC 2047 mail subject in Logstash

Our mail logs were JSON, but the subject still looked like `=?UTF-8?B?0K7RgNC40YHRgiAo0JrQuNC10LIpICjQvdC+0LI=?=`. A JSON parser cannot decode MIME encoded words. I used the Ruby mail gem inside Logstash before sending the result to BigQuery.

```text
filter {
  json { source => "message" }
  if [header_Subject] {
    ruby {
      init => "require 'mail'"
      code => "event.set('[subject]', Mail::Encodings.value_decode(event.get('[header_Subject]')))"
    }
  }
}
```

Ensure `mail` is installed in the Logstash JRuby environment. Compare `subject` with the original `header_Subject` for plain text, Base64, Q encoding and missing fields before dropping the source field. Keep real mail subjects out of debug logs.
