# Batch database reads across React Server Components with DataLoader

My list component had todo IDs. Each child needed its own todo, so rendering 100 children could add 100 queries to the original list query. If the parent already knows every field, fetching the rows there is simpler. I wanted independently rendered children to share a batch, as GraphQL resolvers do.

## Create one loader per server render

Install `dataloader` and define the cached factory once at module scope. This example assumes a request-aware Supabase client and string IDs. Supply the application’s `createClient` and `Todo` type.

```typescript
import { createClient } from "@/utils/supabase/server";
import DataLoader from "dataloader";
import { cache } from "react";

const getTodoLoader = cache(
  () =>
    new DataLoader<string, Todo | null>(async (ids) => {
      const supabase = await createClient();

      const { data, error } = await supabase.from("todos").select("*").in("id", ids);

      if (error) throw error;

      const map = new Map(data.map((todo) => [todo.id, todo]));
      return ids.map((id) => map.get(id) ?? null);
    })
);
```

```tsx
async function TodoItem({ id }: { id: string }) {
  const todo = await getTodoLoader().load(id);
  return todo ? <li>{todo.title}</li> : null;
}
```

React’s `cache` shares the loader within the server request. A global loader could reuse one user’s results for another. DataLoader deduplicates keys by default and dispatches pending loads together. Six sibling components can share one query if they reach `load` within the same scheduling window. A Suspense boundary or a sequential `await` can split that work.

## Preserve key order

SQL does not promise to return rows in the order of the input IDs. Given `[b, missing, a]` and rows `[a, b]`, return `[b, null, a]`. Returning the database result directly can put a valid todo under the wrong component. Throw for a failed query. Return an `Error` in one slot to reject just that key.

## Limit concurrency separately

`maxBatchSize` caps keys per call. It does not cap concurrent calls. For unrelated tasks I ran chunks in sequence and collected each outcome. Pass functions so the work starts only when its chunk is reached.

```typescript
type Result<T> = { success: true; data: T } | { success: false; error: Error };

export async function batchedPromisesSettled<R>(tasks: (() => Promise<R>)[], limit = 5): Promise<Result<R>[]> {
  if (!Number.isInteger(limit) || limit < 1) throw new RangeError("Invalid limit");
  const results: Result<R>[] = [];

  for (let i = 0; i < tasks.length; i += limit) {
    const batch = tasks.slice(i, i + limit);
    const batchResults = await Promise.allSettled(batch.map((fn) => Promise.resolve().then(fn)));

    results.push(...batchResults.map((result) => (result.status === "fulfilled" ? { success: true as const, data: result.value } : { success: false as const, error: result.reason instanceof Error ? result.reason : new Error(String(result.reason)) })));
  }

  return results;
}
```
