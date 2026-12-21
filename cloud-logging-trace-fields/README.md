# Why a trace ID in a Ruby log can be missing from Google Cloud Trace links

I could find a request in Logs Explorer by its trace ID. The entry still had no trace link. The clue was **where** the ID appeared. It was inside `jsonPayload.named_tags` alongside the application’s other tags. The Cloud Logging entry had no top-level `trace`, `spanId` or `traceSampled` fields.

## Check the stored entry first

In Logs Explorer I looked for entries with the nested field and no promoted trace.

```text
resource.type="k8s_container"
jsonPayload.named_tags.trace_id:*
NOT trace:*
```

A match tells me the application had an ID when it logged the request. It leaves two questions open. Did the formatter emit the fields that the logging agent recognizes? Did the tracing pipeline actually store a span with that ID?

## A guard checked the wrong tags

In the Ruby formatter the guard came before the local assignment. Here is the reduced example.

```ruby
class Formatter
  def tags
    ["request"]
  end

  def format_entry(entry)
    return :skipped unless tags.is_a?(Hash)
    tags = entry[:named_tags]
    tags[:trace_id]
  end
end

p Formatter.new.format_entry(named_tags: {trace_id: "abc"}) # :skipped
```

At the guard Ruby has yet to encounter the local assignment and calls the `tags` method. I checked Semantic Logger 6.0.0 during this review. In `lib/semantic_logger/formatters/raw.rb`, `tags` handles the ordinary tag list while `named_tags` populates `hash[:named_tags]`. The original deployed gem version was not recorded. The example reproduces the failure mechanism, but I never verified a production fix.

## Promote a copy of the named fields

For the symbol-keyed hash returned by this formatter, call this helper before JSON serialization. The example assumes validated trace and span IDs and a boolean sampling flag.

```ruby
def link_trace(entry, project)
  named = entry[:named_tags]
  return entry unless named.is_a?(Hash) && !project.to_s.empty?
  trace = named[:trace_id]
  span = named[:span_id]
  return entry if trace.to_s.empty? || span.to_s.empty?

  result = entry.merge(
    "logging.googleapis.com/trace" => "projects/#{project}/traces/#{trace}",
    "logging.googleapis.com/spanId" => span,
    named_tags: named.except(:trace_id, :span_id, :trace_sampled)
  )
  if named.key?(:trace_sampled)
    result["logging.googleapis.com/trace_sampled"] = named[:trace_sampled]
  end
  result
end
```

The key-presence check preserves `false`. Copying the tags avoids changing the data seen by another appender. Check the [structured logging field names](https://cloud.google.com/logging/docs/structured-logging) against the emitted JSON, then inspect the stored log entry. The special input key ending in `trace_sampled` becomes `traceSampled` on the entry.

## Follow one sampled request

Every entry I checked had a false sampling flag. That observation alone cannot establish the sampling rate. The application used a generic OTLP exporter and I could not determine its destination from the repository.

For a repeat investigation, follow a known sampled request. Verify the project ID in the trace resource name, the effective OpenTelemetry sampler and the collector’s export destination. Look up the same trace ID in the destination backend. A correctly formatted log can point at a trace that was never exported or was sent to a different project.
