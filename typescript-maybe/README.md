# A Go-style value and error pair in TypeScript

I wanted the little pause you get after calling a Go function. Get the result, check the error and decide what to do right there. In TypeScript I wanted the same call site for JSON parsing, a promise already in flight and an async function I hadn't called yet.

I tried both `const [value, err] = await maybe(work)` and `const { data, error } = await maybe(work)`. The tuple was closer to Go and easier to rename when there were several operations in a row. The object made it clearer which field meant success.

Here's a revised version of the tuple experiment.

```typescript
type Result<T> = [T, null] | [null, Error]

async function maybe<T>(
  work: PromiseLike<T> | (() => T | PromiseLike<T>)
): Promise<Result<T>> {
  try {
    const value = await (typeof work === "function" ? work() : work)
    return [value, null]
  } catch (reason) {
    return [null, reason instanceof Error
      ? reason
      : new Error("Operation failed", { cause: reason })]
  }
}

const [count, err] = await maybe(() => 0)
if (err !== null) {
  console.warn(err.message)
} else {
  console.log(count.toFixed())
}

const [parsed, parseErr] = await maybe(() => JSON.parse("foo"))
const [id, loadErr] = await maybe(Promise.resolve(42))
const [name, lookupErr] = await maybe(async () => "Ada")
```

The parentheses matter. In `maybe(JSON.parse("foo"))` the parser throws while evaluating the argument. The helper never gets control. Passing a function moves that evaluation inside the try block. The same applies to a function that might throw before it returns a promise.

My first version tested `instanceof Promise` twice and cast the caught value to a caller-selected error type. Await already handles ordinary values and thenables. The cast promised something JavaScript couldn't guarantee. Even `throw null` is legal and would have produced the ambiguous pair `[null, null]`. Wrapping non-errors preserves the reason in `cause` and leaves one reliable test for failure.

A trade-off I still notice is that even a synchronous parse now needs await. I'd use this where a caller has an actual recovery decision. For a chain of operations that all fail together, a single try block is simpler. Also remember that fetch resolves on HTTP 404. Throw on an unwanted response status inside the callback if that's a failure for your caller.
