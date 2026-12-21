# Building an n8n-style workflow editor around TypeScript

I wanted to change the same thing in twenty workflows without opening twenty diagrams. Suppose every automation that sends an email needs a new sender policy. I'd like to find all the calls, change them together, let the compiler tell me which ones I missed, and review the diff. I'd also like someone to be able to open one of those workflows visually and move the email into a branch.

Those two ways of working were the point of this experiment. An agent can already read examples, write TypeScript, run ESLint and fix compiler errors. A person who wants to change the recipient of one message should be able to click the mail step. I wanted them to edit the same thing.

In September 2026 I built a local prototype where **the workflow is an executable TypeScript file**. The editor derives the diagram from it. A visual edit changes the source, and the next diagram comes from parsing that source again. The prototype had real integrations, an action catalog, a code editor, a visual editor, an agent and recorded test runs. I started runs manually. Scheduling and durable execution remained open.

The part I'd keep is the agreement between three pieces of the system. The workflow author agrees to use a subset of TypeScript. The parser tells both ESLint and the visual editor what that subset means. The action author can use ordinary implementation code behind a typed interface that the workflow can call and the editor can display.

## Where to start

- [Read the pull request digest and run the project](#read-a-workflow-before-looking-at-the-engine)
- [Enforce the subset in ESLint](#make-eslint-and-the-editor-agree) and [ask TypeScript what is in scope](#ask-typescript-what-can-go-in-a-field)
- [Build conditions and merge branches](#conditions-values-and-schemas-are-small-languages-too)
- [Iterate over lists](#helpers-that-made-real-workflows-practical) and [design parallel reads](#where-parallelism-belongs)
- [Combine calendars and update a focus block](#a-calendar-is-a-better-test-than-a-toy-branch)
- [Classify messages and suggest replies with a local model](#treat-a-local-language-model-like-another-integration)
- [Add an action, its UI and error handling](#extending-the-engine-with-an-action)
- [Edit a graph through source changes](#editing-the-graph-means-editing-source) or [try a bulk rename](#try-changing-several-workflows-at-once)
- [Inspect historical runs](#what-running-and-replaying-actually-meant) and [give a failed run to an agent](#let-an-agent-author-the-workflow)
- [Pick up the project again](#where-i-would-restart)

## Why use a programming language if we're going to restrict it?

JSON is perfectly capable of storing a graph. The problem I kept hitting was what to put **inside** the nodes. How do I take the output of a previous step, filter its rows, handle a missing value, or choose a branch based on a vendor error? Once the answer includes expressions in strings, the engine needs rules about names, scope, types, refactoring and error messages. An agent also has to learn those rules.

TypeScript already has names, scopes, narrowing, modules, a language service and tools for renaming symbols. Git can show a change to an expression in the same place a reviewer sees the action using it. I can use the same abstractions when there are three workflows and when there are hundreds.

There is a catch. Given an arbitrary JavaScript program, I cannot reliably show a useful, editable graph of what will run. A function can pick another function from a map at runtime. A loop can build an array of promises before awaiting any of them. A helper can hide three network calls. All three are reasonable implementation techniques. None gives a visual editor a simple answer to “which card do I edit to change this request?”

I drew the boundary at the workflow file. Give each visible operation a recognizable call site. Keep branching visible. Put unrelated complexity in the action implementation. When the language grows, add an example of reading the construct, drawing it, editing it and writing it back. A parser that can read a construct is only part of that work.

## Read a workflow before looking at the engine

The first useful example was a digest of open pull requests. This version follows `workflows/open-pulls.ts` with the defaults replaced. It is a project file, so the relative imports refer to the prototype. The account is illustrative. The final step really sends mail if connected.

```ts
import { z } from "zod";
import * as array from "../actions/array/index.ts";
import * as github from "../actions/github/index.ts";
import * as google from "../actions/google/index.ts";
import * as manual from "../actions/manual/index.ts";
import * as mustache from "../actions/mustache/index.ts";

const input = await manual.trigger({
  schema: z.object({
    owner: z.string(),
    repo: z.string(),
    to: z.string(),
  }),
});

const pulls = await github.listPullRequests({
  owner: input.owner,
  repo: input.repo,
  state: "open",
  sort: "updated",
  direction: "asc",
});
if (pulls.error) {
  throw pulls.error;
}

const ready = await array.filter({
  list: pulls.data,
  where: (pull) => !pull.draft,
});

if (ready.length > 0) {
  const message = await mustache.render({
    data: { repo: input.repo, pulls: ready },
    template: "Open in {{repo}}:\n{{#pulls}}#{{number}} {{title}}\n{{/pulls}}",
  });
  const sent = await google.sendEmail({
    account: "personal",
    to: input.to,
    subject: `Open pull requests in ${input.repo}`,
    text: message,
  });
  if (sent.error) {
    throw sent.error;
  }
}
```

Read that once as code and once as an editor. The trigger's schema describes the run form. Each imported namespace identifies an action family. The name on the left of a declaration becomes a useful handle for the result. `ready` means something to the next author. “Output of node 4” would require looking it up.

The main path is short. A failed list request stops the workflow. A successful request can return an empty array. A nonempty array can still contain only drafts. The check for whether to send belongs after filtering. Moving it earlier would send empty digests. This is the sort of behavior I want to be able to see in a diff.

```mermaid
flowchart TD
  I[Read input] --> P[List open pull requests]
  P --> E{Request failed?}
  E -->|Yes| X[Throw request error]
  E -->|No| F[Exclude drafts]
  F --> R{Any ready?}
  R -->|No| D[Done]
  R -->|Yes| M[Render digest]
  M --> S[Send email]
  S --> B{Send failed?}
  B -->|Yes| Y[Throw send error]
  B -->|No| D
```

There are two kinds of relationships here. The diagram shows **what can run next**. The references in the source show **which earlier results a step needs**. The mail action reads `input.to` and `message`. It doesn't need a direct data connection to the filter even though the filter controls whether it runs. Moving a step requires checking both relationships.

### How to pick up the original project

The prototype used Node 26 or later to run TypeScript directly. The archived package scripts are more useful than a list of individual development tools.

```bash
npm install
npm run check
npm run workflow -- graph workflows/open-pulls.ts
npm run ui
```

`npm run check` runs lint, formatting checks, TypeScript checks for both the project and UI, then Vitest. The graph command is a good first check before connecting any vendors. The development UI used `http://localhost:5190`. The installation also has a Lefthook prepare script.

The ordinary script entry point took JSON through `WORKFLOW_INPUT`. This is how I would supply the values for a controlled test with a test repository and a test mailbox. Replace the placeholders and inspect the selected account before running it.

```bash
WORKFLOW_INPUT='{"owner":"example","repo":"demo","to":"tester@example.invalid"}' \
  node workflows/open-pulls.ts
```

Running that command executes the actions. Drawing the graph doesn't. This distinction becomes important when an agent wants to find out whether its change works.

If the project isn't available, jump to the [standalone parser example](tree.ts). It embeds a smaller version as plain text and requires no provider accounts. The examples below that import project modules are excerpts, not packages to install from npm.

## The subset is a product decision

A useful way to design the subset was to ask what somebody would see after typing a line into the code pane. Start with a declaration, a direct call to an imported action and a named options object. The editor can offer a list of actions, show a field per option and refer to the result later.

```ts
const both = await array.concat({ list: personal.data, with: work.data });
```

The two inputs have names. A form can show where each comes from. If I introduce a third option later, a workflow that supplies arguments by name doesn't need to remember a new position.

Compare that with an expression like this.

```ts
const send = providers[input.channel];
await send(buildMessage(await loadEvents()));
```

This could be fine inside an action. A static editor now has to determine which provider to display, whether the inner call needs its own error path and where to put a breakpoint between loading and sending. I'd extract the load and render operations, then use an explicit branch for the channels or define one action that owns the routing decision. The choice depends on which decisions the workflow author needs to see and change.

That gives a practical test for introducing another helper. If authors repeatedly put a transformation inside a vendor action just to get past the editor, the language is probably missing something. If every workflow inlines a vendor's pagination protocol, the integration is probably missing something.

## Make ESLint and the editor agree

The most important file for remembering how this worked is `lint/workflow-shape.ts`. I could have implemented a list of banned constructs in ESLint and written a separate parser for the diagram. Every extension would then have needed two implementations. Worse, lint could go green on a file that lost a step when opened visually.

Instead, the ESLint rule passes the program it receives to `analyzeProgram` from `parser/index.ts`. Here is the central part of the rule as a function inside the ESLint rule factory.

```ts
function Program(program) {
  const { problems } = analyzeProgram(program, context.sourceCode.text, {
    filename: path.resolve(context.cwd, context.filename),
    root: context.cwd,
  });
  for (const { loc, messageId, data } of problems) {
    context.report({ loc, messageId, ...(data && { data }) });
  }
}
```

The parser can give a source location and a reason for a refusal. This matters for agents. “Unsupported syntax” is an invitation to try random alternatives. A diagnostic that identifies a native list operation and points to an action gives the author something to do.

There is a second check in the same rule. With TypeScript parser services available, `droppedResults` looks for an unbound action whose result has a value. A bare `await array.forEach(...)` is intentional. A bare `await google.sendEmail(...)` that discards the result also discards the chance to see the vendor error. Looking only at the call syntax cannot distinguish them. Without type information this additional check is skipped.

The workflow-specific part of the ESLint configuration was small.

```ts
const workflowConfig = {
  files: ["workflows/**/*.ts"],
  plugins: { workflows },
  rules: {
    "workflows/workflow-shape": "error",
    "@typescript-eslint/no-unused-vars": "off",
    "no-empty": "off",
    "@typescript-eslint/require-await": "off",
  },
};
```

Each exception tells a little of the history of the language.

- A step can have a name even if no later step consumes its result. It is still a useful location in the diagram and run log.
- An empty branch is a valid intermediate state when inserting a condition and then adding its first step. An empty error handler is also possible. Review whether ignoring that failure is intentional.
- The body of a list operation is async even when this particular version only returns a field. Adding an awaited step later doesn't change the callback convention.

These exceptions apply to workflow files. I still want ordinary implementation checks on the rest of the application.

### What the parser has to recognize

The useful distinction when debugging a failure is whether the editor can represent the expression or the expression has the right type. They fail for different reasons.

| Source shape | What the editor can do with it |
| --- | --- |
| Named result of an awaited action | Resolve the import, draw a step, display its options and expose its result. |
| `if` with a block, `switch`, `throw` | Draw explicit control flow, including a branch that stops. |
| A field path, literal, object or supported template | Load the value into the corresponding field editor. |
| `where: (item) => !item.draft` | Open a condition builder with the item in scope. |
| `each: async (item) => { ... }` | Open a nested workflow with its own statements and returns. |
| A spread in the action options | Refuse it. A field might have come from the spread or been overridden later. |
| Native `for`, `for...of`, `while`, `try/catch`, local function or class declarations | Refuse them in workflows. Use a supported operation or implement the behavior inside an action. |

A concrete example is `const labels = pulls.data.map(p => p.title)`. That can type-check perfectly. The workflow editor needs to know how to open the mapping and what belongs in its body. The supported equivalent is an `array.map` step, shown below.

Conversely, `google.sendEmail({ to: ready.length, ... })` can have an entirely recognizable step and field shape while passing a number to a text field. That is a type problem. Keeping the graph available makes it possible to correct the recipient in the form.

I wouldn't describe this as a proof that a workflow is safe or correct. The rule covers files matched by the config, and a person can run a TypeScript file without linting it. A correctly typed call can still send an email to the wrong person. The subset is a contract for authoring and editing trusted code.

### Where the checks live

When adding a feature, these are the places I would look before creating another abstraction.

| Change | Starting point |
| --- | --- |
| New statement or branch | `parser/statements.ts` and the workflow tree types |
| New kind of action input | `parser/steps.ts`, then the appropriate value, condition or schema parser |
| New expression or reference rule | `parser/expressions.ts` and the import and scope logic |
| New diagnostic | `parser/messages.ts`, the corresponding parser test and `lint/workflow-shape.spec.ts` |
| A step whose return value can be ignored | The action signature and `analyzer/results.ts` |
| A provider implementation that doesn't fit the conventions | `lint/action-shape.ts`, `lint/action-errors.ts` and `lint/action-index.ts` |

The last three rules apply to action implementations and their indexes. They are a separate concern from the subset accepted in a workflow. A new provider shouldn't require changes to `parser/statements.ts` just because it calls a new API.

## Give the diagram a small tree and keep the original expressions

In one early measurement a 1.4 KB workflow gave me 262 syntax nodes. Serializing the raw tree took about 19 KB, or 42 KB with locations. The size was manageable. The problem was that a UI receiving this tree would still need to resolve imports, recognize which calls are steps, decide which names are data dependencies and work out where branches rejoin.

The parser already knew those answers. I kept the structure of the allowed statements and attached the source expression, its references and location where needed. This shortened type illustrates the split. It leaves out switch cases, assignments, schemas and body fields.

```ts
type Expr = {
  source: string;
  refs: string[];
  start: number;
  end: number;
};

type Item =
  | { step: string; action: string; input: Expr }
  | { condition: Expr; then: Item[]; otherwise?: Item[] }
  | { error: Expr };
```

For the pull request filter, the action is `array.filter`. The list expression is `pulls.data`. It refers to `pulls`. The predicate parameter `pull` has its own scope. A search for identifiers would also find `data`, `pull` and `draft`. None of those is a preceding step.

Keeping each branch as a nested list made the join straightforward. If the branch finishes normally, continue with the next statement in its enclosing list. A `throw` ends that path. There is no extra join node to keep synchronized with a closing brace. When somebody inserts an `else` the editor can create the missing block as part of the insertion.

### Ask TypeScript what can go in a field

This was one of the more reusable ideas in the project. Suppose the user clicks the list field of the filter. The editor needs to know which earlier results are available **here**, including whether a particular error check has already succeeded.

Before this check, `pulls.data` can be undefined.

```ts
if (pulls.error) {
  throw pulls.error;
}
```

After it, execution can only continue through the success case. A field picker that just reads the declared return type of `listPullRequests` misses that narrowing. A picker that lists every declaration in the file will also offer results from a sibling branch or a later step.

The analyzer kept a TypeScript language service alive over the project's `tsconfig.json`. To ask about one position, it made an in-memory copy with a probe statement at that position. Here is the idea using three candidate names.

```ts
void [input, pulls, ready] /*@scope*/;
```

The checker can answer questions about each identifier at the probe. Drop names declared later and those outside the block, ask for the type at that location, then discard the temporary text. No probe goes to disk. This is an analyzer technique, so the generated statement doesn't need to be legal workflow syntax.

For an insertion, the analyzer used the editor's own insertion logic. If the operation would create a new `else` block, the probe goes inside that same new block. Otherwise autocomplete would describe the scope before the condition and the author would only discover the mistake after clicking Apply.

The first measurements were around half a second for a cold check and a tenth of a second for an incremental one. Real API types made a difference. The pull request list produced roughly 480 paths even with a depth limit of five, a response around 400 KB and about 1.2 seconds cold versus 0.2 seconds warm. If I revisit performance, I would start by showing direct fields first and expanding nested paths on demand.

For diagnostics the reverse lookup was useful. Find the innermost node whose span contains the diagnostic. A mistake in the condition belongs on the branch. A mistake in the mail recipient inside the branch belongs on the mail card. Both may be inside the same outer source range.

## Conditions, values and schemas are small languages too

A visual editor is only partly useful if every text field ends with “write a JavaScript expression here”. It also becomes frustrating if typing an ordinary expression closes the door to visual editing. I needed a way to read a supported expression into a model, edit it and print valid code again.

For conditions the model groups rules with `all` or `any`. The UI chooses the operators from the type on the left. The parser and printer live under `conditions/`. A few examples show why the type information matters.

| What I want in the form | Source |
| --- | --- |
| There are results | `ready.length > 0` |
| This is not a draft | `!pull.draft` |
| The subject contains a word | `subject.includes("invoice")` |
| The record has an ID | `record.id !== undefined` |
| The action failed | `sent.error` |
| The action failed for a particular reason | `sent.error?.code === "not_connected"` |

The last two checks have different effects. Handling only `not_connected` leaves every other error possible. If I use `sent.data` afterwards, TypeScript is right to complain. Nor does the presence of a visible error branch tell me it stops execution. A branch containing a logging call can fall through.

The same distinction applies to empty values. A missing field, an empty string and a boolean false are different states. If the UI offers “is set”, print an explicit test for the intended missing value. A truthiness check would change the meaning of a valid zero or false.

### The trigger's schema doubles as settings

The manual trigger takes a Zod object. I can put the usual values in defaults and override them for an individual run. That avoids maintaining a separate form definition alongside the script.

```ts
const input = await manual.trigger({
  schema: z.object({
    zone: z.string().default("Europe/Kyiv"),
    account: z.string().default("personal"),
  }),
});
```

The workflow schema builder only accepts shapes it can edit. The trigger's top level has to be an object because the run input is an object. The code under `schemas/` reads a supported Zod expression and prints modifiers in a stable order. Types used in the implementation of an action are a different matter. Restricting a trigger form doesn't mean the provider must express its whole response using the form builder.

An early design exposed several ways of naming a value. In practice an expression assigned to a `const` and a variable with a starting value looked like the same thing to a person inserting a step. The visual menu settled on defining a variable and setting a variable. Existing value declarations remained readable. It's fine for the editor to understand more source shapes than it offers as new menu choices.

### Merging paths without duplicating the remaining workflow

Suppose I want to find a user, create one if missing, then continue with the same ID. Keeping the result inside each branch would force me to duplicate every later step. This is the motivating example from the variable design, with an illustrative CRM integration.

```ts
import { variable } from "../runtime/variable.ts";

const userId = variable(z.string());
if (lookup.error?.code === "not_found") {
  const created = await crm.createUser({ email: input.email });
  if (created.error) {
    throw created.error;
  }
  userId.set(created.data.id);
} else if (lookup.error) {
  throw lookup.error;
} else {
  userId.set(lookup.data.id);
}

const tagged = await crm.tagUser({ id: userId.value, tag: "vip" });
if (tagged.error) {
  throw tagged.error;
}
```

The variable object itself is a `const`. Its schema checks the assigned value at runtime. Its `.value` is an ordinary path for the field picker. The interesting analysis is whether all paths reaching the read have assigned it. A path that throws doesn't reach the read. An `if` without an `else` might do so. A loop that sets a value on every iteration can still run zero times.

That last example is why I would test a branch merge with missing input and empty collections before testing the happy path. A single successful execution tells me very little about definite assignment.

The project initially rejected an edit that left an assignment missing. That made it impossible to add the eventual read first and fill in the branches afterwards. The check moved to a warning displayed alongside type issues. I would keep the distinction. A dangling data requirement in a diagram the editor still understands can be shown to the author. A statement that would disappear from the diagram can't be treated that way.

## Helpers that made real workflows practical

It was tempting to support arbitrary JavaScript expressions in a field and call the editor finished. Working through actual examples forced a better question. Which operations need their own step, which fit in a condition, and which are just a way of presenting data?

### Predicates and nested workflows

Filtering out drafts requires a predicate. The editor can use the condition builder with one extra name in scope. Fetching each message and then running a model on it requires a sequence of steps. That needs a body.

The final list helpers are actions under `actions/array`. Some earlier sketches had a special loop statement. When reading the project, start with the action files and `parser/steps.ts`. The earlier `runtime/lists.ts` design was superseded.

Take a search result from Gmail. One API wants a list of IDs. Another wants an individual message ID. The tidy-inbox example used both shapes. Here is the ID extraction followed by a batch call.

```ts
const ids = await array.map({
  list: found.data,
  each: async (message) => {
    return message.id;
  },
});
const read = await google.modifyMessages({
  account: input.account,
  ids: ids,
  removeLabelIds: ["UNREAD"],
});
if (read.error) {
  throw read.error;
}
```

The caller has already checked `found.error` and that the result is nonempty. Removing the `UNREAD` label changes real mail. If the goal is just to collect IDs, stop after the first step.

For a per-message operation the body can contain its own calls, checks and branches. This excerpt from the other inbox workflow reads a small selection of fields.

```ts
await array.forEach({
  list: unread.data,
  each: async (item) => {
    const message = await google.getMessage({
      account: input.account,
      id: item.id,
      format: "metadata",
      metadataHeaders: ["Subject", "From"],
    });
    if (message.error) {
      throw message.error;
    }
    // The classification and routing steps go here.
  },
});
```

`map` returns a list in order. The signature constrains the result of the callback so a path accidentally returning `undefined` can't quietly add a hole. `forEach` ignores the body result. Both delegate to `inOrder`. The body is a nested workflow with the surrounding scope and an item name. A two-parameter body can also represent an accumulator and item for a reduction.

The parser declares the parameters as workflow names. The project deliberately asked for unique names across the workflow, including nested items. That costs an occasional longer name but avoids ambiguity when a visual rename reaches into another body. A `return` inside the body finishes that item. A thrown failure can stop the enclosing operation. If the first five iterations have changed mail already, a failure on the sixth doesn't roll them back.

| Need | Building block I would look for |
| --- | --- |
| Keep a subset, find a record, test membership by condition | `array.filter`, `find`, `findIndex`, `some`, `every` with a predicate |
| Compute one result for each input | `array.map` with a body that returns a value on every completing path |
| Perform an effect per item | `array.forEach`, with explicit error handling in the body |
| Combine lists or order records | `array.concat` and `array.sortBy` |
| Calculate one value across items | A reduction with a named running total and item |
| Build a digest with repeated sections | `mustache.render` with an object of named values |
| Convert between text and lists | `text.split` and `array.join` |
| Narrow an unknown value in a branch | A synchronous type guard such as `is.number(x)` in the condition |

The condition operator `.includes(...)` was allowed in the right context. That didn't give the author permission to call any native method in any field. A rejected method was also a useful record of a missing building block. Before adding a special case to the parser, try expressing it as a reusable action with a form.

### Where parallelism belongs

The calendar example makes this concrete. Reading two calendars for the same time window is independent. Producing the digest depends on both reads. In the archived file the second read waits for the first and its error check. The list helpers also processed items in sequence. I found parallelism in the design discussions, but no general parallel workflow primitive in this snapshot.

If I pick this up again I would start with two named read branches and a join. This diagram is a proposed change to the agenda workflow.

```mermaid
flowchart LR
  W[Compute time window] --> P[Read personal]
  W --> B[Read work]
  P --> J[Join results]
  B --> J
  J --> C{Both succeeded?}
  C -->|Yes| S[Sort and render]
  C -->|No| E[Report incomplete agenda]
```

Before choosing syntax I would settle the following with tests.

1. If the work calendar fails, is an incomplete digest acceptable? If it is, show which source is missing. Returning an empty array makes an outage look like a free day.
2. If the first branch fails while the second is running, do we wait for both? Cancelling a local wait doesn't undo an external effect.
3. Are results ordered by branch declaration, by input index or by completion time? A delayed response should not randomly reorder the next step's input.
4. How many calls may run at once? Two calendars and a thousand messages should have different limits. The API rate limit and the local model's actual throughput matter.
5. How will two simultaneous calls appear on the diagram? The trace needs to identify the branch or item as well as the action name.

A dedicated operation would give those decisions a place to live. The fact that the action implementation can use `Promise.all` doesn't make arbitrary promise graphs editable in a workflow. For the email example I would still prefer one batch API call where that already expresses the desired effect.

## A calendar is a better test than a toy branch

### Build an agenda from two accounts

The small detail I would otherwise forget is to calculate the window once. If each calendar independently asks for “today”, two calls around midnight can disagree. The workflow accepts a zone, derives one start and end, and passes the same values to both list operations.

```ts
const now = await datetime.now({ zone: input.zone });
const from = await datetime.startOf({ date: now, unit: "day" });
const to = await datetime.endOf({ date: now, unit: "day" });

const personal = await google.listEvents({
  account: "personal", timeMin: from, timeMax: to,
  singleEvents: true, orderBy: "startTime",
});
if (personal.error) {
  throw personal.error;
}
const work = await google.listEvents({
  account: "work", timeMin: from, timeMax: to,
  singleEvents: true, orderBy: "startTime",
});
if (work.error) {
  throw work.error;
}
const both = await array.concat({ list: personal.data, with: work.data });
const agenda = await array.sortBy({
  list: both,
  by: (event) => event.start?.dateTime,
});
```

Each response can already be sorted. Concatenating two sorted lists doesn't give a sorted agenda. The final sort is why a 09:00 work meeting precedes a 16:00 personal appointment.

For a first test add one timed event to each test calendar and reverse the order of the accounts. For a second test add an all-day event. Calendar can give that event a `date` without a `dateTime`. The original sort key and template used `dateTime`. I would decide where all-day events belong and normalize offsets before relying on that order across zones. The sample also deserves a test across a daylight-saving transition.

Rendering the message took one extra action.

```ts
const message = await mustache.render({
  data: { events: agenda },
  template: "Today:\n{{#events}}• {{start.dateTime}} {{summary}}\n{{/events}}{{^events}}Nothing on the calendar.\n{{/events}}",
});
```

The positive section repeats for the list. The inverted section covers an empty day. The earlier alternative required mapping entries to lines, keeping an intermediate result and joining the lines. The template made both the normal and empty cases visible in one field.

The template editor could suggest fields from the current item inside a section and from the outer data object elsewhere. The renderer in this project was for unescaped text. If this output goes into HTML, handle escaping for that destination explicitly.

### Create tomorrow's focus block without duplicating it on every run

A more interesting test was writing a calendar event. The sample computed tomorrow in a chosen zone, derived a start and end and formatted the day as `yyyy-MM-dd`. The first instinct was to find the existing event by title or time. Both can change. I wanted the second run to find the event even if I changed the hours in the workflow.

```ts
const key = `focus-${day}`;
const found = await google.listEvents({
  account: input.account,
  privateExtendedProperty: [`workflowKey=${key}`],
  singleEvents: true,
  orderBy: "startTime",
});
if (found.error) {
  throw found.error;
}
const existing = await array.at({ list: found.data, index: 0 });
if (existing?.id) {
  const moved = await google.updateEvent({
    account: input.account,
    eventId: existing.id,
    event: {
      summary: "Focus time",
      start: { dateTime: start },
      end: { dateTime: end },
    },
  });
  if (moved.error) {
    throw moved.error;
  }
} else {
  const created = await google.createEvent({
    account: input.account,
    event: {
      summary: "Focus time",
      start: { dateTime: start },
      end: { dateTime: end },
      transparency: "opaque",
      extendedProperties: { private: { workflowKey: key } },
    },
  });
  if (created.error) {
    throw created.error;
  }
}
```

The reusable piece is the distinction between **how the provider stores a key** and **what makes two events the same for this automation**. The Google module exposes list, create and update. The workflow owns the decision that there should be one focus block per day. A second automation could choose a project and date, or a source record ID, without changing the provider.

This is a useful sequential rerun pattern. It doesn't make the lookup and create atomic. Two runs can both see no result and create duplicates. Taking the first match also hides existing duplicates. Before putting this on a schedule I'd check for multiple matches, define which calendar owns the key and test what happens when the create succeeds remotely but the caller doesn't get a response.

## Treat a local language model like another integration

I wanted to know whether using a model would force a new kind of workflow. The two operations I needed initially were quite different. Classification chooses which branch to take. Generation produces text for another step. Both fit the ordinary action interface.

This was the same local Apple model I explored in [the fm experiments](../fm-serve-structured-output/README.md). The model runs locally. A workflow that retrieves mail or sends a suggestion still talks to the mail provider, and the run recorder can still store the text. Local inference describes one step.

### Give the model a choice the rest of the program understands

The pull request triage example classified a title and description before deciding whether to add a label. This is the decision inside the loop.

```ts
const kind = await apple.classify({
  inputs: { title: pull.title, body: pull.body },
  labels: ["bug fix", "not a bug fix"],
  instructions: "Classify whether this pull request is a bug fix.",
});
if (kind.error) {
  throw kind.error;
}
if (kind.data === "bug fix") {
  const labeled = await github.addLabels({
    owner: input.owner,
    repo: input.repo,
    number: pull.number,
    labels: ["Bug"],
  });
  if (labeled.error) {
    throw labeled.error;
  }
}
```

The decision label `bug fix` and the GitHub label `Bug` serve different purposes. Mapping one to the other in the workflow avoids having the model invent a vendor payload. I would start a new classification workflow by recording proposed labels against a small set of known examples before enabling any writes.

The implementation of `apple.classify` reused the same label list three times. Its TypeScript signature captures a generic string union. The CLI receives an enum built from the list. After decoding, the action checks that the returned label is actually a member.

```ts
const schema = {
  title: "Classification",
  type: "object",
  additionalProperties: false,
  required: ["label"],
  "x-order": ["label"],
  properties: { label: { type: "string", enum: labels } },
};
const told = [
  `Classify the input into exactly one of these labels: ${labels.join(", ")}.`,
  instructions,
].filter(Boolean).join("\n");
```

The action writes the schema to a temporary file, invokes `fm respond --no-stream --greedy --schema <file> -i <instructions>` with the named input sections and removes the file. Non-text values are formatted as JSON under their input names. The transport can be substituted in tests. After a successful process exit, the essential validation is this.

```ts
const parsed = JSON.parse(answer.stdout) as { label?: unknown };
const label = parsed.label;
if (typeof label !== "string" || !labels.includes(label)) {
  throw fail("unhandled", "Unexpected classification result");
}
return label;
```

The actual action also caught malformed JSON. A constrained response helps with the shape. It still takes a real evaluation to know whether the model picked the right label. In particular, a compulsory two-way choice has no way to express “the input is too vague”. Adding a review label and handling it explicitly is often cheaper than undoing a bad decision.

### The inbox example used both classification and generation

For each unread message the experiment fetched selected headers and a snippet, then used these inputs.

```ts
const kind = await apple.classify({
  inputs: {
    headers: message.data.payload?.headers,
    text: message.data.snippet,
  },
  labels: ["needs a reply", "newsletter", "notification", "personal"],
  instructions: "Classify this email for a busy software developer.",
});
if (kind.error) {
  throw kind.error;
}
```

A switch on `kind.data` routed newsletters to an operation removing the `UNREAD` and `INBOX` labels. The “needs a reply” branch took another step.

```ts
const draft = await apple.generate({
  prompt: "Draft a short, polite reply to this email.",
  inputs: {
    headers: message.data.payload?.headers,
    text: message.data.snippet,
  },
  instructions: "2–3 sentences, in the email's language.",
});
if (draft.error) {
  throw draft.error;
}
const suggested = await google.sendEmail({
  account: input.account,
  to: input.me,
  subject: "Suggested reply",
  text: draft.data,
});
if (suggested.error) {
  throw suggested.error;
}
```

The recipient was the person reviewing the suggestion. The model never selected the destination. A snippet can omit the question at the bottom of the thread. I would be quite happy to receive an incomplete suggestion and very unhappy to have that suggestion sent automatically to somebody else.

There were two distinct tests in the archive. The standalone classification trial included an extra `invoice` label. It classified six synthetic messages correctly in 0.7–2.4 seconds per message. One draft agreeing to a new call time took 1.5 seconds. The actual workflow above has four labels. It would be a mistake to quote the six results as an accuracy figure for that four-way routing policy on a real mailbox.

The provider distinguished an unavailable model, context overflow and refusal. A free-text answer saying it won't do the task can still arrive as successful text. Check how that looks to a reviewer. Also test a very long thread, a missing subject, and a request that belongs to two categories. A newsletter that asks a direct question is a better routing test than another obvious newsletter.

## Extending the engine with an action

The first version of “add an action” sounded like exporting a function. That is enough for a script. For an editor I also need to know what input to offer, what comes out, how it can fail, how to draw it and which credentials it uses.

The runtime in `runtime/action.ts` attaches the input and output schemas to the callable function. It validates the raw input, calls the implementation with the parsed value, then validates the returned value. That last check matters even if the implementation is written in TypeScript. A provider can change its response without changing my source code.

### Two calling conventions

The digest had both of them. `array.filter` produced a list directly. `github.listPullRequests` produced an object whose success case held the list. The action definition determines the convention.

```ts
type Result<T, E> =
  | { data: T; error: undefined }
  | { data: undefined; error: E };
```

An action with a declared `errors` map returns this kind of result. The runtime adds `invalid_input` and `invalid_output`. The definition supplies an `unhandled` case and can add specific codes. A plain action has no such map. It returns its value and throws on failure.

I would use a declared error when there is something useful the workflow can do about it. “No record found” can lead to creating one. “Provider unavailable” might lead to deferring the run. An invalid internal template is usually a reason to stop and fix the workflow. Making every string operation require a visible error branch would bury the useful decisions.

Here is a small action I would use to illustrate the interface. It is an example for extension, separate from the archived catalog. Assume the input contains a provider status and the workflow needs a normalized priority. A new provider value should be visible to the author.

```ts
import { z } from "zod";
import { action } from "../../../runtime/action.ts";

export const priority = action({
  input: z.object({ status: z.string() }),
  output: z.enum(["normal", "urgent"]),
  errors: {
    unknown_status: "No priority rule for this status",
    unhandled: "Could not classify priority",
  },
  run: async ({ status }, { fail }) => {
    if (status === "open") return "normal";
    if (status === "escalated") return "urgent";
    throw fail("unknown_status", "Unrecognized provider status");
  },
});
```

Throwing from the implementation and checking a returned error in the workflow may look inconsistent. The adapter in between is the reason. The implementation uses the typed `fail` helper. The runtime turns the failure into a declared result. The workflow can choose to handle it or deliberately `throw` it to stop the run.

### What files have to travel together?

For the example I would start with this layout.

```text
actions/support/
  index.ts
  icon.svg
  priority/
    action.ts
    card.tsx
    editor.tsx
    playground.tsx
```

- `action-shape` checks for the named action export and corresponding card, editor and icon. The module can supply a shared icon. Private implementation helpers can stay in the file.
- `action-index` keeps the public surface predictable. The entry in `index.ts` is `export { priority } from "./priority/action.ts";`. No unrelated exports or aliases in that index.
- `action-errors` directs explicit failures through `fail`. Misspelling a declared error code then becomes a type error.
- The playground is optional. It lets somebody exercise the action by itself before wiring it into a longer workflow.

There was a change of direction here that's easy to miss in the design notes. An early plan was to derive most of the UI from schemas and add field metadata for special cases. The final layout gave each action its own React card and editor built from a shared kit. The core owns the meaning of a branch, a variable and a workflow. The template action owns the experience of inserting a field inside a Mustache section.

The card and editor solve different problems. A collapsed mail step should tell me where the message goes and roughly what it says. The editor needs account selection, recipient fields, subject, body and a way to choose prior results. A generic dump of every schema field would be a poor card even if it made an acceptable starting form.

The playground uses fixed values from the workflow as initial inputs. A field referring to a previous step may need a sample value because that step hasn't run. For a classifier, try a known message and inspect its label. For a calendar write or mail action, a playground invocation can still change real data. The original UI warned about real calls and labelled the run button accordingly.

### Keep the vendor boundary small

The Google integration supported several accounts. A step stores an account selection. The vendor code resolves it to a client. Keeping tokens out of the step's options means the workflow source can be reviewed without copying a credential. It doesn't make the inputs and outputs public. A calendar response or a message body can be sensitive by itself.

I would keep list, create and update operations close to the underlying API. Put “make tomorrow's focus block” in a workflow that composes them. That gives an agent something small it can change when the definition of tomorrow, the time window or the duplicate policy changes.

### Wrappers and the difference between timing out and stopping

`runtime/wrappers.ts` contained retry, timeout and fallback wrappers for actions that return a result with an error. These are runtime helpers. Their existence doesn't mean the visual workflow parser accepts arbitrary nested wrapper calls.

The retry settings count the initial call in `attempts`. An optional `on` list selects which codes to retry. Without that filter it retries every returned error. Retrying an invalid input with the same arguments is wasted work. Falling back to an empty list when a calendar cannot be reached can be worse than an explicit failure.

The timeout wrapper races an action against a timer. The action itself keeps running. If sending mail times out, the message can still arrive. Retrying immediately could send it twice. The calendar key helps with some sequential reruns but doesn't solve the general problem of two requests in flight. I would set retry policy per effect, even if the wrapper can technically be applied to many actions.

## Editing the graph means editing source

Consider changing the digest to send only when there are more than two ready pull requests. I want one small change in Git.

```diff
-if (ready.length > 0) {
+if (ready.length > 2) {
```

The prototype's editing operations worked from source positions. An insertion, deletion or rename first checked whether the current file could be parsed. The operation computed a set of minimal text edits, cleaned up unused imports and parsed the result again. Then it checked a postcondition specific to the operation. Valid TypeScript with the wrong number in a different branch is still a failed edit.

When inserting the first action from a vendor, the editor might have to add an import. If the module was already imported under another name, reuse that binding. If an action is deleted, check what still reads it. In the common case the immediately following error check belongs to that action. An author may have changed the check to do real work. Deleting it silently would lose that work.

A step rename has a particularly good test case. Suppose the input contains `{ ready }` and the result variable is renamed to `reviewable`. The correct value is `{ ready: reviewable }`. Renaming the property as well changes the receiving action's input. The same rule protects `object.ready` and label text containing the word “ready”.

### Try a single edit without the project

Download [tree.ts](tree.ts) and [rename.ts](rename.ts) into an empty directory. These are small reconstructions I tested with Node 24.22.3 and TypeScript 5.9.3. The full project used a different toolchain and an ESTree-based workflow parser. Neither demonstration needs a token, browser or vendor library.

```bash
npm install typescript@5.9.3
node tree.ts
node rename.ts
```

`tree.ts` parses an embedded script as text. It recognizes a narrow set of statements, prints a tree and changes the numeric guard. The key is to take the offsets of the numeric literal from the freshly parsed file.

```ts
const updated = text.slice(0, literal.getStart()) + minimum + text.slice(literal.end);
```

I checked that everything outside the intended change stayed identical. A missing guard, a half-written declaration and an unsupported top-level loop were rejected. The small example doesn't resolve provider imports or type-check the workflow. It also expects one specific form of the condition. Those limits make it easy to see where the project parser and printer would take over.

### Try changing several workflows at once

`rename.ts` addresses the original reason for doing this. It builds a TypeScript language service over four in-memory files. One module declares `sendEmail`. Two workflows refer to it using different namespace names. A fourth file has an unrelated method and a string with the same spelling.

The interesting call is made at the declaration.

```ts
const changes = service.findRenameLocations(declaration, start, false, false);
```

The last two flags exclude strings and comments. For each file, apply replacements from the greatest offset down so a longer name doesn't invalidate the later offsets. The example asserts that exactly three locations changed.

```diff
-export declare function sendEmail(input: { to: string }): void;
+export declare function deliverEmail(input: { to: string }): void;
-google.sendEmail({ to: "demo@example.invalid" });
+google.deliverEmail({ to: "demo@example.invalid" });
-mail.sendEmail({ to: "demo@example.invalid" });
+mail.deliverEmail({ to: "demo@example.invalid" });
```

`other.sendEmail()` and the string `"sendEmail"` remain untouched. Searching only for `google.sendEmail` would miss the second workflow. Replacing all occurrences of `sendEmail` would damage the fourth file.

The example deliberately uses a direct export and simple namespace references. The real project also has filesystem conventions, re-exports and UI registration. A compiler rename doesn't move the action folder or know that an old run still refers to the previous name. For a real migration I'd use this order.

1. Find the declaration and enumerate affected workflows, including aliases and imports through the vendor index. Record the expected set before changing anything.
2. Change the implementation and its public export together. If the action name changes, align the folder, index path, card, editor, tests and any optional playground.
3. Apply symbol edits to callers. For a change to the options object, inspect each call and decide what value belongs there. An added required sender is a policy decision. A rename tool cannot infer the right account.
4. Run the subset checks and both TypeScript builds. Review changes in Git. Look for unexpected changes to templates, unrelated actions and comments.
5. Reopen representative workflow diagrams. Check that field pickers and action cards still identify the correct provider. Compare the generated graph before and after when a change is supposed to preserve behavior.
6. Exercise a controlled example with the intended effects disabled or pointed at test accounts. A clean type check doesn't establish that the correct person will receive mail.

This is where having a source language pays off. I can make one reviewed change across a directory. The visual UI can still be the most convenient place to check that a recipient, a condition or an error branch is right.

## Keeping two editing surfaces usable

The difficult states are the ones between valid programs. A person selects a node, starts typing, deletes half the file, switches tabs and comes back. Meanwhile an agent or an external editor may save a different version.

I would keep four things distinct in the UI.

| State | What it is for |
| --- | --- |
| Current editor buffer | Preserve what the person is typing, including incomplete text. |
| Current saved source | Check whether a visual edit still refers to the version on disk. |
| Last source that parsed | Keep a meaningful diagram visible while the new text has a syntax problem. |
| Source captured by an earlier run | Explain what actually executed, even after several edits. |

A save can succeed on disk even when parsing fails. The project had a bug where that save became the new “last good” document. Another bug came from applying marker ranges for the saved text to the live editor buffer. With a node selected, select all and delete. A marker could now point past the end of the document and bring down the UI. The fix cleared stale markers while the text differed and dropped the selected-line decoration on an edit.

This suggests a good regression test for every new feature that stores source positions. Open a valid workflow, select a nested step, erase the buffer, restore the text, change the file externally and try to apply the old form. The source version should be checked before using the old offsets. The UI should offer a way to recover the draft even if the diagram can't update.

A second practical issue had nothing to do with TypeScript. The UI used separate event streams for catalog changes, files, runs and connections. With four long-lived streams per tab, the browser's six-connection limit in the tested setup was enough to prevent another tab loading. One shared `/api/events` stream per app instance with listeners for each kind of event fixed it. I would test a development server restart with several tabs open too.

## What running and replaying actually meant

A workflow is a module. Its top-level statements execute when imported. Re-importing it in the same process can hit the module cache. The recorder used one run per process and installed OpenTelemetry before importing the workflow. The run became a root span, each action invocation a child span, and logs were associated with the active execution.

`runtime/telemetry.ts` looked for the first call site outside the runtime. The recorder matched the location to the innermost step containing it. A named result gave the step its name. An unnamed operation could use the vendor and action name. The source location matters when the same vendor action appears twice in one file.

A reduced view of the storage layout is enough to understand why it could show an old run.

```text
.runs/
  <workflow>/
    <run>.jsonl
    sources/
      <version>.ts
```

The version was derived from the source text. The recorder also captured the Git revision and dirty flag where available. Git alone would be insufficient for a test run that included uncommitted changes. A source snapshot preserves the workflow file. It doesn't freeze every imported action, dependency, model version or external account.

One detail worth copying is `workflow.step.started`. A span exporter normally sees a completed span. If I stop a run during a slow request, the most interesting step hasn't completed. Recording the input at the start lets me see which call was in flight. I still can't conclude that the remote effect didn't happen.

For a loop, a single source location can account for many calls. Keep their order and individual results when inspecting the run. If message six fails, the diagram should let me distinguish the first five successes from a sixth attempt and the messages that were never attempted.

**Replay in this prototype means inspecting recorded activity against the source it ran.** It can show an old diagram without sending the mail again. Recovering an interrupted process and continuing exactly once would need a separate design for persisted state, effects and reconciliation.

The project also kept a bounded history of files that parsed, with up to 50 versions per workflow in the recorded design. Run history served a different purpose and had no rotation policy at the time of review. The local run files can include real message text and outputs. Before turning this into a shared service I would decide what to omit, how long to retain it, and who may read an old run.

## Let an agent author the workflow

The agent was useful because the deliverable already looked like ordinary source. It could inspect a nearby workflow, read an action's signature, edit a file and ask the same tools a person would use what was wrong. I didn't need to describe a canvas or teach it a sequence of mouse gestures.

There were two versions of the integration. The first asked for a complete file in the reply. The later version let the agent edit on disk so that it could actually run type checking and ESLint in the repository. The application still parsed and checked the result and could show problems. Version history mattered because a proposed edit could be saved with issues.

The prototype used Claude through a CLI adapter. Asking for an explanation used read-only tools. A change request supplied the workflow and, when relevant, a selection or a run report. A session ID allowed a follow-up. The implementation deliberately kept the agent adapter separate from the parser and editor. I would want another coding agent to work against exactly the same repository contract.

Here is a request I would use to test that contract today. This is an example instruction, not a transcript.

```text
Change the digest workflows so drafts never count towards the send threshold.
Reuse the existing list helpers. Check every caller of the digest action.
Keep the current recipient, provider account and send behavior otherwise.
Show which workflows changed and explain what happens with zero ready items.
Run the parser, ESLint and type checks. Do not run vendor workflows.
```

The last line follows the division of responsibility in the prototype. The person starts a real run. The agent gets the recorded inputs, results, timings, errors, logs and an indication of whether the source has changed. It can diagnose a failed step without repeating all preceding side effects. In a production integration I would also minimize what part of a recorded mail or calendar response goes into the agent's context.

The tool list in the prototype wasn't a filesystem sandbox. If that boundary matters, enforce it outside the prompt. Being able to recover a source file from Git doesn't undo an external call.

## Where I would restart

I'd keep this project because a lot of the work is in the interaction between the pieces. Reading the small parser demo alone would make the project look like an exercise in drawing boxes. The interesting question is how far a real automation can go before the editor and code stop agreeing.

My first session back would be a small end-to-end exercise.

1. Open `workflows/open-pulls.ts` in both views. Change the threshold visually and inspect the source diff. Change it back in code and check the diagram.
2. Follow `workflow-shape` into `analyzeProgram`. Try a deliberately unsupported construct and a separate type error. Make sure they have different diagnostics and that the type error remains editable.
3. Inspect `agenda.ts` and `focus-time.ts` for the distinction between composing reads and reconciling a write. Use a disposable calendar before exercising the second example.
4. Follow `triage-inbox.ts` into the Apple classifier. Substitute the model transport and try an invalid label, an unavailable model and a successful response. Verify which branches would run without sending anything.
5. Open an old recorded run after changing the workflow. Locate the step by its original source. Check what survives if a run stops before the last action returns.
6. Try a change across several workflows in a branch. Count the files the agent found, the call sites the compiler found and the diagrams that still open.

The next design question I would take up is bounded parallel reads with a visible join and explicit failure behavior. The two-calendar example is small enough to specify completely. It would exercise the parser, the editor, the runtime and the trace together. A scheduler can wait until the behavior of a manual rerun is clear.
