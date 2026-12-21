# Why a SELECT list limit rejected even one column

A PostgreSQL query editor walked each `SelectStmt` in the parsed tree to limit the number of output expressions. The original JavaScript condition looked reasonable at a glance.

```js
if (path.node.targetList?.length ?? 0 > options.maxSelectExpressions) {
  throw new Error("Too many select expressions")
}
```

The comparison binds more tightly than `??`. For a list with one element, `1 ?? (0 > 20)` evaluates to `1`. The branch runs because that number is truthy. Give the count a name so the fallback and comparison are unambiguous.

```js
const count = path.node.targetList?.length ?? 0
if (count > options.maxSelectExpressions) {
  throw new Error("Too many select expressions")
}
```

I checked both expressions in Node.js with a limit of 20. Missing and empty lists passed both checks. Lengths 1 and 20 failed only the original check. Length 21 failed both. The parser can still reject an empty list separately.

## A nested query can fail for the wrong reason

The archived tests included a one-column outer query with three columns inside and expected the error above. With a limit of two, the outer query alone could trigger that error even if the walker never reached the inner query.

```sql
-- Both lists are within the limit. This must pass.
SELECT a FROM (SELECT a, b FROM example) AS t;

-- Only the inner list exceeds the limit.
SELECT a FROM (SELECT a, b, c FROM example) AS t;
```

Run the pair together and include the offending count in the error assertion. That's the regression test I'd add when restoring the editor. I checked the JavaScript expression in isolation and haven't rerun the full tree traversal.
