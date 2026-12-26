# Let an in-app assistant and outside agents share page tools with WebMCP

An assistant built into a web app often knows which page is open but not what is on it. I could ask "show only IT people in Berlin or London, newest first" and get directions to the filter menu. I wanted the list in front of me to change.

In December 2026 I tried this in a work application. Each page described what it showed and what it could do, once. The app's own assistant used those tools directly. A small adapter also registered them with the browser through [WebMCP](https://webmachinelearning.github.io/webmcp/), a draft API for giving agents tools from a web page. Claude Code and Codex then got the same request on the same page. They filtered and sorted it with no code written for either.

**The part I'd keep is the registry between the page and its callers.** The in-app assistant works without WebMCP, so it needs no browser flag. The draft API can change, or never spread, without touching the pages.

```mermaid
flowchart LR
  Page["Page"] -->|registers tools once| Registry["Page tools registry"]
  Registry --> App["Assistant inside the app"]
  Registry -->|adapter| Browser["Browser's WebMCP"]
  Browser --> Claude["Claude Code"]
  Browser --> Codex
  classDef box fill:#dbeafe,stroke:#3b82f6,color:#111827
  class Page,Registry,App,Browser,Claude,Codex box
  linkStyle default stroke:#3b82f6,stroke-width:2px
```

The original was a proof of concept in a private repository, on the branch `webmcp` at commit `d58f934b490`. For this note I rebuilt the browser half as [one page with invented people](people.html.txt) and tested it separately.

## When I'd use it

A normal MCP server and page tools answer different needs.

| | MCP server | Page tools |
| --- | --- | --- |
| Works on | The product's data, from anywhere | The page that is open now |
| Needs an open page | No | Yes |
| The user watches it happen | No | Yes |
| Good for | Questions across the product | "This list", "this task", "what am I looking at?" |

Page tools run in the user's signed-in session. If a tool calls the same endpoint as the button beside it, the same server-side permission check applies.

## What the page provides

A page gives the registry its **state** and its **tools**. State covers the filters and their options, the sort, the total and the rows on screen. In the real app I capped the rows at 50 and removed links, pictures and empty fields. WebMCP has no way to publish state, so outside agents read it through a `get_page_state` tool.

A tool is a name, a description, a JSON Schema and a function. This is `sort_list` from the example, without its argument checks:

```js
registerPageTool({
  name: "sort_list",
  description: "Sorts the list on screen. When the user asks for an order, such as newest first, call this so the page shows it. Do not only reorder names in your reply.",
  inputSchema: {
    type: "object",
    required: ["field", "direction"],
    properties: {
      field: { type: "string", enum: ["name", "department", "city", "hired"] },
      direction: { type: "string", enum: ["asc", "desc"] }
    }
  },
  execute({ field, direction }) {
    view.sort = { field, direction }
    render()
    return pageState()
  }
})
```

Look for shared list code before writing tools page by page. About 50 pages in the app used one list helper, so adding the tools there offered them on all of those pages. I only checked a people list and one report by hand.

## The adapter

Only this function touches the browser API. `document.modelContext` is what Chrome 159 had. `window.toolManager` is from the draft of 18 December 2026, and I haven't run that branch.

```js
function mirrorToWebMcp({ name, description, inputSchema = { type: "object", properties: {} }, readOnly = false }) {
  const controller = new AbortController()
  const { signal } = controller
  const annotations = { readOnlyHint: readOnly }
  const execute = args => runPageTool(name, args)
  const register = async () => {
    if (window.toolManager) {
      const naturalLanguageProperties = { description, inputSchema, outputSchema: { type: "object" }, annotations }
      await window.toolManager.registerTool({ name, naturalLanguageProperties, execute }, { signal })
    } else {
      await document.modelContext?.registerTool({ name, description, inputSchema, annotations, execute }, { signal })
    }
  }
  register().catch(error => { if (!signal.aborted) console.warn(`WebMCP refused ${name}`, error) })
  return () => controller.abort()
}
```

There is no unregister method. Abort the signal when the page goes away. Older tutorials use `navigator.modelContext`, which Chrome's release notes list as removed in 152.

## How the in-app assistant runs a tool in the browser

The model is called from the server, but the tools live in the browser. The reply has to stop halfway, let the page work and then carry on.

```text
Browser  -> Server    message, page state, tool definitions
Server   -> Model     the same, as instructions and tools
Model    -> Server    call page--filter_list
Server   -> Browser   page_tool_call event, and the stream ends
Browser               runs filter_list, and the list changes
Browser  -> Server    page_tool_results, new state and tools
Server   -> Model     the result
Model    -> Browser   the rest of the reply, through the server
```

The assistant could already pause a reply while a person approved a server action. I marked page tools as needing approval, which made the model loop stop. The browser then supplied a result where a person would have supplied a decision. If a chat framework has human approval, look there first.

These details made it work:

- **Prefix page tools** when describing them to the model. I used `page--`, so a page can't replace a server tool by taking its name.
- **Accept a result only for a call the reply is waiting on.** Reject unknown, repeated and already answered IDs.
- **Send state and tools with every request**, including the results. The page may have changed or gone. Add the state to that turn only and leave it out of the saved history.
- **Run calls one at a time.** Each may change the page the next one works on.
- **Put a limit on the rounds.** I stopped after 8.
- **Open another page after the reply.** Navigating inside the tool cuts off the stream that is waiting for its result.

## What I saw

In the real app, with invented people and a live model:

| Request | Result |
| --- | --- |
| "Show only IT people in Berlin or London, newest hires first" | The list went from 121 people to 15, sorted by hire date. |
| "I ordered the laptops and approved Marta's equipment. Tick those off, and what's due next?" | Two to-dos were completed. |
| "Oops, the laptops aren't ordered yet. Put that one back." | The assistant opened the completed list and restored that task. |
| "Who has been in Product the longest? Show them at the top." | A report filtered, sorted and redrew its charts. |

Claude Code 2.1.270 and Codex CLI 0.179.0 each got to the same 15 people through the browser. Claude Code also completed the two to-dos. I gave both only the tools for finding a tab and for listing and running page tools. They couldn't click, type or run scripts, so the page's tools did the work.

Two things surprised me:

- **The description decides the behaviour.** The model kept sorting people in its reply and leaving the page alone until the `sort_list` description said that an order belongs on the page.
- **A useful error has to be returned.** In the draft, a tool that throws gives the caller a generic exception without its message. Returning `{"error":"Paris is not an option. Options: Berlin, London, Madrid"}` gives the model something to correct. The draft doesn't check arguments against `inputSchema` either, so check them in the tool.

## Try it with Claude Code

Save [the example](people.html.txt) as `people.html` in an empty folder and serve it.

```bash
python3 -m http.server 8765 --bind 127.0.0.1
```

Start a separate Chrome with a throwaway profile. The debugging port lets any program on the machine control that browser, so don't use your everyday profile.

```bash
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
  --user-data-dir=/tmp/webmcp-chrome \
  --remote-debugging-port=9344 \
  --enable-features=WebMCP,WebMCPTesting \
  http://127.0.0.1:8765/people.html
```

`WebMCPTesting` alone left `document.modelContext` missing in Chrome 159. With both features it was there.

Save this as `mcp.json`:

```json
{
  "mcpServers": {
    "browser": {
      "command": "npx",
      "args": [
        "-y", "chrome-devtools-mcp@1.17.0",
        "--browserUrl", "http://127.0.0.1:9344",
        "--categoryExperimentalWebmcp"
      ]
    }
  }
}
```

Then ask for the change. Only the four tools needed are approved in advance.

```bash
claude -p "In my open People demo tab, show only IT people in Berlin or London, newest hires first." \
  --strict-mcp-config --mcp-config mcp.json --tools "" \
  --allowedTools mcp__browser__list_pages mcp__browser__select_page \
  mcp__browser__list_webmcp_tools mcp__browser__execute_webmcp_tool
```

I ran this from a script with Chrome 159.0.8154.113 in headless mode, Claude Code 2.1.270 and Chrome DevTools MCP 1.17.0. Claude called `list_pages`, `get_page_state`, `filter_list` and `sort_list`. The page then showed Finn Hale, Ben Okoro and Ada Moss, in that order. Dan Ruiz is in IT too, but in Madrid.

## Where support stood on 19 December 2026

Check this first when coming back. The registration API had moved to `window.toolManager` in the draft five days earlier.

| Who | Status |
| --- | --- |
| Chrome and Edge | Off by default, with origin trials. Chrome's was extended to version 166. |
| Chrome DevTools MCP | Works behind `--categoryExperimentalWebmcp`. |
| ChatGPT desktop's browser, Opera | Listed as supported. I didn't try them. |
| Gemini in Chrome | [Not yet](https://github.com/webmachinelearning/webmcp/issues/388). |
| Firefox | [Positive position](https://github.com/mozilla/standards-positions/issues/1412), nothing shipped. |
| Safari | [Opposed](https://github.com/WebKit/standards-positions/issues/670). |

The authors keep an [implementation status page](https://github.com/webmachinelearning/webmcp/blob/main/implementation-status.md), and Chrome lists [API changes by version](https://developer.chrome.com/docs/ai/webmcp/updates).

## What I'd settle before real use

- **Confirmation for writes.** My page tools ran without asking. An outside agent never passes through the app's own approval step, so a confirmation has to live in the tool or on the server. A button on the page is weak proof, since [an agent may click it](https://github.com/webmachinelearning/webmcp/issues/288).
- **Where the data goes.** Whatever a tool returns reaches the AI provider behind the agent that called it. For personal data I'd want an administrator to opt in.
- **Instructions hidden in page content.** I told the in-app model to treat page state as data. I didn't test that against an attack.
- **Tests.** The prototype's page tools had none of their own.

If I pick this up again, I'd start with the registry and the in-app assistant. That half was useful by itself. I'd recheck the adapter against the current draft before promising anything about outside agents.

A related experiment goes the other way and [brings a small UI into Claude with MCP Apps](../../09/mcp-apps/README.md).
