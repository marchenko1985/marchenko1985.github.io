# Why a global JSON string trimmer changed login behavior

Comparing local and cloud databases exposed email addresses with stray whitespace. I tried a Newtonsoft.Json converter registered in ASP.NET Core MVC to avoid repeating `Trim()`. The login example showed why applying it globally was dangerous.

```json
{"username":" foo ","password":" 123 "}
```

The model received `foo` and `123`. The converter also trimmed strings when writing JSON. That silently changed the password in both directions, and a response could hide untrimmed database values.

Normalize only fields whose contract permits it, for example `model.Email = model.Email?.Trim();` before validation and lookup. Keep passwords, signed payloads and free-form text intact. A form model binder does not cover every JSON input formatter. Use a field-specific converter or an explicit mapping step when inputs arrive through several paths. Never echo the password in a real response.
