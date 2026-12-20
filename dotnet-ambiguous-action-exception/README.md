# Why ASP.NET Core could not choose between two PATCH actions

Both actions handled `PATCH /person/1`. One accepted `{"name":"Maria"}` and the other `{"age":30}`. MVC selected the route before binding the body, so the two parameter types still produced `AmbiguousActionException`. A common base class did not tell the binder which subtype to create.

In the [ASP.NET Core 2.1 experiment](Program.cs), `PatchFor` tried deserializing into each candidate type with unknown members rejected. It rewound the stream in `finally` so the next selector and the model binder could read it. The age action still ran annotation validation. Sending `30000` returned “The field Age must be between 1 and 99.”

This was fragile. An empty object can match both models, a mixed object can match neither, and Swagger needs one operation per path and method. I would expose one action, inspect the `JObject` for exactly one supported field, convert to the corresponding model and call `TryValidateModel` before applying the change. That also avoids reading the body synchronously for each candidate.
