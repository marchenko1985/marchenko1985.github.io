# Bringing a reviewer picker into Claude with MCP Apps

How many chat windows do I want? Every website seems to be getting one. If I already have a conversation open with Claude about a design review, I'd like to pick reviewers there and carry on with the discussion.

I could ask Claude to list everyone, read the names, type a few back, ask for people in another department and try to remember who I had already picked. A search box and a handful of checkboxes do that job very well. Then I want to ask a question that actually benefits from the conversation. **Who am I missing?**

In September 2026 I tried putting those controls inside Claude with [MCP Apps](https://apps.extensions.modelcontextprotocol.io/). One server supplied four views. I used a fake roster for a dashboard, a reviewer picker and time-off approvals. A stock chart exercised the same idea against a live API.

The most revealing test was to tell Claude I'd picked **two** people when the screen showed **three**. In the Claude Code tab, the widget context contained the three names on screen. How they got there was the interesting part.

## What Claude could see

First I asked for the team dashboard. Claude called `show_team_dashboard` and the host displayed the result inline. I clicked Engineering. The dashboard called the very same tool with a department filter and redrew itself. Nothing appeared in the conversation. When I asked which department I was looking at, Claude didn't know.

Then I tried the reviewer picker. Typing in the search box also called the server without a model turn. This time, ticking a checkbox updated the context available to Claude. I could ask who I'd picked without typing a single name.

The difference was one deliberate decision in the view.

| What I wanted | What the view called | What happened in the tested host |
| --- | --- | --- |
| Filter the roster | `callServerTool` | The result came back to the view. Claude didn't have to process each search. |
| Make the selection available for a follow-up | `updateModelContext` | The host stored a snapshot Claude could read later. No reply started. |
| Ask Claude to review the selection | `sendMessage` | The host filled the message box. I could edit the draft and send it. |

The host mediates these calls. The model doesn't automatically see the DOM, the click history or every result returned to the iframe. Even when the view and the model can call the same tool, they can have different information about its most recent use.

## How a tool acquired a UI

The UI was a small HTML page in a sandboxed iframe. I bundled each view's HTML, CSS, JavaScript and dependencies into one file with Vite and `vite-plugin-singlefile`. The MCP server exposed the file as a resource. The tool pointed to that resource using the same `ui://` URI.

Here is a reduced version of the registration using the `@modelcontextprotocol/ext-apps` 2.x API from the experiment. Assume an existing MCP server, a roster lookup and a built HTML file.

```js
import { readFile } from "node:fs/promises"
import {
  registerAppResource, registerAppTool, RESOURCE_MIME_TYPE
} from "@modelcontextprotocol/ext-apps/server"

const uri = "ui://mcp-app-demo/picker.html"

registerAppResource(server, uri, uri, {
  mimeType: RESOURCE_MIME_TYPE
}, async () => ({
  contents: [{
    uri,
    mimeType: RESOURCE_MIME_TYPE,
    text: await readFile("dist/picker.html", "utf8")
  }]
}))

registerAppTool(server, "pick_reviewers", {
  description: "Choose reviewers for a design review",
  _meta: { ui: { resourceUri: uri } }
}, async () => {
  const candidates = searchPeople("")
  const names = candidates.map(p => p.name).join(", ")
  return {
    structuredContent: { purpose: "design review", candidates },
    content: [{ type: "text", text: "Available reviewers include " + names }]
  }
})
```

I made the fallback in this example list names so someone without a widget can still choose by typing. The demo originally returned a count. A client that understands ordinary MCP tools can use the text even if it can't render the app. Some clients show the structured result instead. In Claude Code the model itself received `structuredContent`, so I would put only information suitable for the model there.

The HTML was reusable. I saw two dashboard calls fetch it only once and still display different results. Keep the current user's data out of the cached HTML. The host supplies the result for each invocation after the iframe connects.

```js
import { App } from "@modelcontextprotocol/ext-apps"

const app = new App({ name: "Reviewer picker", version: "1.0.0" })

app.ontoolresult = result => {
  const { purpose, candidates } = result.structuredContent
  renderPicker(purpose, candidates)
}

await app.connect()
```

That order matters. The first result can arrive during the handshake. Installing the handler after `await app.connect()` can leave a perfectly good view empty. I also ran into `Cannot access 'app' before initialization` when a callback used an outer `const app = await startApp(...)` before the helper returned. Constructing the app first avoids that trap. For calls that need a completed connection, wait for readiness as well.

## What happens after the first render

The picker waited 150 ms after the last keystroke before searching. The view called `search_people` on its own server through the host. It kept selected people in a separate map keyed by ID, so narrowing the list didn't lose earlier selections.

Here are the essential handlers, shortened to show where each piece of information goes. The rendering code calls `setChecked` on checkbox changes and `askClaude` only when the user presses the corresponding button.

```js
const selected = new Map()

async function search(query) {
  const result = await app.callServerTool({
    name: "search_people",
    arguments: { query, limit: 20 }
  })
  return result.structuredContent.results
}

async function shareSelection() {
  const people = Array.from(selected.values(), p => ({
    name: p.name, role: p.role, department: p.department
  }))
  const text = JSON.stringify({
    purpose: "design review",
    updated: new Date().toISOString(),
    selected: people
  })
  await app.updateModelContext({ content: [{ type: "text", text }] })
}

async function setChecked(person, checked) {
  if (checked) selected.set(person.id, person)
  else selected.delete(person.id)
  await shareSelection()
}

async function askClaude() {
  await shareSelection()
  await app.sendMessage({
    role: "user",
    content: [{
      type: "text",
      text: "Summarise my selected reviewers and flag any gaps."
    }]
  })
}
```

The demo used a short text description with a timestamp. JSON above serves the same purpose. Send the whole current selection, including an empty list when the last person is removed. Otherwise Claude can confidently discuss people who are no longer selected. Keep the message readable by putting the details in context first.

In the host I tried, `sendMessage` needed `role: "user"` and prefilled the composer. The user still pressed Send. I'd check that behaviour in each host before designing a workflow around it.

## Two more things I wanted to know

**Could a click change something outside the conversation?** I approved one time-off request and denied another in the widget. The view called `decide_timeoff` with the request ID and decision. A subsequent `list_timeoff` call from Claude returned the new statuses. This was a useful independent check. Updating a badge on screen alone would have proved very little.

The demo marked the write tool with `_meta: { ui: { visibility: ["app"] } }` so a supporting host offered it to the view only. In one configuration I saw app-only tools appear in the model's tool list. For a real approval I'd enforce authorization on the server and require a verifiable user confirmation for sensitive writes. I'd also handle a failed save separately from a successful save followed by a failed context update. Retrying those two operations has very different consequences.

**Could I reuse an existing API without filling the conversation with data?** The stock chart bundled `lightweight-charts` into the page. `show_stock_chart` returned a small summary with the symbol, price, change and range. The view fetched the price history through `get_price_history`. The chart could draw 250 bars without including them all in the opening tool result. When I changed the symbol or period, the view shared the new selection so a follow-up question referred to the chart I was actually looking at.

## What I'd check first if the tool works but the view is missing

These were observations from the Claude Code tab in Claude Desktop on September 12, 2026. I'd retest host support before copying the setup.

1. **Did the host request the resource?** With only the project's `.mcp.json` entry, tools worked but I got plain JSON. With the local server registered in both `claude_desktop_config.json` and `.mcp.json`, the views rendered. The logs showed two server processes. Desktop fetched the HTML and the Code session handled tool calls. In-memory state wasn't shared between those processes.
2. **Which build did it fetch?** I logged the URI and HTML modification time to server stderr on every resource read. Rebuilding and calling the tool again could still show a cached view. Restarting Desktop forced a fresh read in this setup.
3. **Did the iframe connect?** A blocked CDN import prevented the script from reaching `app.connect()`. Inspect the built file for external scripts and styles. Bundling the chart library worked even when loading it at runtime didn't.
4. **What reached the model?** Change something visible without describing it in chat. Ask about it. Repeat after publishing the selection with `updateModelContext`. That small test tells you much more than a screenshot of a working picker.

If I revisit this, I'd start with the [SDK examples and reference host](https://github.com/modelcontextprotocol/ext-apps) and rebuild just the picker. It captures what I wanted from the whole experiment. I can search, compare and change my mind with ordinary controls, then continue the conversation I already have open.
