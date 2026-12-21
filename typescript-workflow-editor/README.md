# Can a visual workflow editor use TypeScript as its file format?

I wanted an editor like n8n where I could also rename an action across dozens of workflows with ordinary TypeScript tooling, review the diff and run a script directly. Saving a graph as JSON would mean inventing another language for expressions and passing data between steps.

The September 2026 prototype let me edit a workflow on a diagram or in code. **The TypeScript file was the only definition I had to keep in sync.** The price was a restricted language. If somebody writes a perfectly valid program the editor doesn't understand, the editor has to refuse to change it.

## One workflow, two kinds of arrows

Here is a simplified version of a workflow that emails a list of open pull requests. The action implementations are omitted.

```ts
const pulls = await github.listPullRequests({ state: "open" });
if (pulls.error) { throw pulls.error; }
const ready = await array.filter({ list: pulls.data, where: (pull) => !pull.draft });
if (ready.length > 0) {
  const sent = await mail.send({ items: ready });
  if (sent.error) { throw sent.error; }
}
```

The order of statements and the two branches tell me **what can run next**. The expression `pulls.data` tells me **which result the filter consumes**. I need both. Dragging the filter above the request would leave it without an input. Deleting the request should also remove its own error check, but the filter's reference should block the deletion.

The parser resolved imported actions and identified references by scope. The callback parameter `pull` belongs to the predicate. Drawing it as another step would be a mistake.

## What the diagram needs from the parser

One 1.4 KB script produced 262 syntax nodes, about 42 KB of JSON with locations. The awkward part was that the UI would have to interpret all those nodes again. Instead the parser kept statements as a small tree and retained the original expressions with their source spans and references.

```ts
type Expr = { source: string, refs: string[], start: number, end: number }
type Item =
  | { step: string, action: string, input: Expr }
  | { condition: Expr, then: Item[], otherwise?: Item[] }
  | { error: Expr }
```

This simplified type leaves out switch branches. Keeping a branch as a nested list gives it an obvious join point at the next statement. For the filter, the action is `array.filter` and the input references `pulls`. A property editor can use the action's schema to offer fields and the source spans to change just one value.

## Try a diagram edit without building a UI

Download [tree.ts](tree.ts) into an empty directory. This reconstruction uses the TypeScript compiler API in place of the prototype's ESTree parser. It reads the example as text. It never contacts GitHub or sends mail.

```bash
npm install typescript@5.9.3
node tree.ts
```

I tested it with Node 24.22.3. It prints the statement tree and then changes `ready.length > 0` to `ready.length > 2`. The example recognizes a single guard shape and preserves raw input expressions. It doesn't resolve imports or check types.

The useful part is the boundary around a visual edit. Parse the current file, find exactly one matching guard, take the numeric literal's offsets and splice only that range.

```ts
const updated = text.slice(0, literal.getStart()) + minimum + text.slice(literal.end);
```

Reparse and check for the intended condition before accepting the edit. I checked that the rest of the text stayed byte-for-byte identical. A missing guard, an unfinished declaration and an unsupported top-level loop all failed instead of producing a partial graph.

Renaming a step needs more care. If `ready` becomes `reviewable`, the shorthand argument `{ ready }` must become `{ ready: reviewable }` to keep the action's input key. A global replacement would silently change the contract.

## What happens when the file changes?

A bug in the prototype came from treating the last saved file as the last good diagram. A person can save half an expression. Keep showing the last valid diagram, indicate that it's stale and refuse visual edits until the current source parses.

Test runs need a different snapshot. The prototype stored the source under its content hash, recorded the Git commit and dirty flag, and associated action spans with call sites. Opening an old run after a rename showed the diagram from that run's source, read-only. Otherwise an old failure could appear beside the wrong step.

This was an editor and a manually started runner. Viewing a recorded run did not repeat the actions. Scheduling, crash recovery and safely retrying a partially completed email workflow remained separate problems.
