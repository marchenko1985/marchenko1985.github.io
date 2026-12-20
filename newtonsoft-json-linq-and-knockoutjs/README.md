# Generate Knockout observables from a LINQ projection with Json.NET

The [C# example](converters.cs) wraps selected values in `Observable` or `ObservableArray` during projection. Its custom converters use `WriteRawValue` to surround serialized values with JavaScript calls.

```js
ko.observable("Alex")
ko.observableArray([1, 2])
```

![Converter output with Knockout calls](kojson2.png)

That output is JavaScript. `JSON.parse` cannot consume it. For data crossing an API boundary, return ordinary JSON and construct the observables in the client. Avoid evaluating generated code from untrusted values.
