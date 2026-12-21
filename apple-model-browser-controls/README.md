# Can Claude delegate browser automation to Apple's on-device model?

I wanted to keep Claude running browser tests for hours without spending its token budget reading a fresh page after every click. My Mac could run Apple's model locally without a per-token bill. Could it do enough of the work to make that worthwhile?

**Yes, if Claude keeps the plan.** On five pull requests, delegating routine browser work cut total token use roughly in half. I would use it for long, repetitive test plans. It still took Claude calls to decide what to test, resolve ambiguity and interpret failures, so it didn't give me unlimited automation.

## Where the tokens went

I first measured what the browser sent back to Claude. Across 14 application flows the local driver returned about 4,600 tokens, including requests for help. Sending an accessibility snapshot after every step would have returned about 62,000. That comparison only covers browser output.

Then a separate agent wrote test plans without knowing about the driver. Two agents ran the same plans, one reading snapshots and one using the local driver. The five pull requests covered 29 cases and 172 steps.

| Whole test runs | Snapshots | Local driver |
| --- | ---: | ---: |
| Total tokens | ~1.22 million | ~590,000 |
| Tool calls | ~1,010 | ~395 |
| Elapsed time across runs | ~62 min | ~66 min |

The agents gave identical verdicts on 27 of 29 cases. On the other two they described the same behavior but labelled it differently. Agreement alone can't tell us what both missed. Some defects were confirmed independently, including an image upload limit of just 50 **bytes**.

Claude still read the plans, reasoned about the results and wrote reports. That's why a roughly thirteenfold reduction in browser output translated to a twofold reduction overall. The aggregate times were close, but individual plans under normal load could take about twice as long with the local driver.

## What I would wire up again

The driver ran Playwright alongside [Apple's local fm command](../fm-serve-structured-output/README.md) on an M5 Mac running macOS 27.0 in September 2026. Claude saw a small set of operations. The driver kept the full page snapshot local for routine steps.

Here's an illustrative exchange using the driver's operations.

```text
Claude  → act("Edit Dune")
Driver  → needs-help  [r7: Dune (1965), r9: Dune (2021)]
Claude  → actOn(r7)
Driver  → opened editor for Dune (1965)
Claude  → check("The year field contains 1965")
Driver  → yes
```

- Match unambiguous labels in code first. For ambiguous wording, ask the local model to choose from the visible controls.
- Return a short description of what changed. If uncertain, send two or three candidates back to Claude. Recheck that a reference still identifies the same control before clicking.
- Wait for pending updates and animations to settle. Read back filled values and check the result before retrying a click. A slow save can otherwise turn into two saves.
- Give Claude a way to inspect the page when a short answer leaves out the evidence it needs.

The handoff mattered even in a scripted demo. A 19-step session completed all 19 steps with two decisions handed back. Giving the local model an open-ended goal and asking it to navigate on its own produced only two to four successes in seven tasks across runs.

## How the local model chose a control

Suppose the instruction is “Change the title of Dune.” The page has a search field and a table of books. Each row has Edit and Remove buttons.

1. Collect the distinct control labels from the page. Ask the model to choose among Search, Edit, Remove and no match.
2. For Edit, collect only the matching buttons. Give the model their row text so it can distinguish Dune from the other books.
3. Resolve the selected row and button in code. After the click, check that the editor actually opened for Dune. Hand an ambiguous match back to the caller.

A concrete reason to prefer labels emerged on a different page. The model could describe the Terms link in the footer, yet chose Privacy when asked to return an opaque ID.

### Replay a picker call

Save [the two-stage picker](picker.js.txt) as `picker.js`. It contains the original system prompts, how the driver assembled both user messages and how it grouped rows. I reduced the transport to the HTTP path and substituted a small synthetic snapshot. The final driver defaulted to `fm respond`. The `fm serve` backend makes the requests easier to inspect.

```bash
node picker.js          # print both requests with canned replies
# For a real run, start fm serve in another terminal on the Mac.
node picker.js --live
```

This example only returns a candidate. It never clicks. An unavailable server or invalid JSON stops the run. The canned replies illustrate the protocol and aren't a recording of a model run.

The driver built one line per control from its reference, role and label. It added state such as `disabled`, the surrounding row and the enclosing section when present. Keep row text out of the first choice. For `Edit Dune from 1965` the first user message looks like this.

```text
Controls:
- Search (textbox)
- Edit (button) ×2

Task: Edit Dune from 1965
Which control?
```

The driver used this system prompt.

```text
You are a precise web automation assistant. You get the distinct controls on a page (label, role, and where they are). Pick the control the task needs. Navigation links open other pages or areas; buttons act on the current page; row buttons (Edit, Delete…) act on one record. If nothing fits, answer none.
```

Here is the schema inside `response_format.json_schema.schema`. The multiplication sign and count are display hints. They don't belong in the returned label.

```json
{
  "type": "object",
  "additionalProperties": false,
  "required": ["control"],
  "properties": {
    "control": {"type": "string", "enum": ["Search (textbox)", "Edit (button)", "none"]}
  }
}
```

Parse `choices[0].message.content` as JSON. The sample reply `{"control":"Edit (button)"}` leaves two candidates. A unique match would have skipped the second call.

```text
Elements:
r7 button "Edit" | row: "Dune 1965"
r9 button "Edit" | row: "Dune 2021"

Task: Edit Dune from 1965
Which element id?
```

The second schema asks for `id` in `["r7","r9","none"]`. The sample reply is `{"id":"r7"}`. Validate membership against this subset, even if the returned ID exists elsewhere on the page. A legal ID can still be the wrong choice.

### When the picker disagreed with itself

The driver tried label then row, the same strategy with shuffled candidates, and a direct ID choice. Unanimous votes saved two more proposals. Otherwise it rewrote the instruction and tried two more picks. Repeating the same constrained request gave the same answer in these trials.

For more than 80 labels or 40 matching rows the original driver compared groups and then their winners. The example stops at those limits. A separate shortcut grouped unique labels inside rows as record links. That's a heuristic worth checking on a new site because a button can also appear in only one row.

For an ambiguous request such as “Edit Dune”, the driver could return a result like this to Claude.

```json
{
  "status": "needs-help",
  "instruction": "Edit Dune",
  "candidates": [
    {"ref":"r7","element":"Edit · Dune 1965"},
    {"ref":"r9","element":"Edit · Dune 2021"}
  ],
  "note": "local model unsure: call actOn(ref) or rephrase"
}
```

On `actOn` the driver took a fresh snapshot, rejected missing references and compared role and label with the stored values. It also refused disabled controls. Both Edit buttons have the same role and label, so for a sortable table I'd additionally verify the record key before acting. After opening the editor, read the year back from the form independently of the picker.

### Testing the selection method

The 36 instructions used a synthetic application and included synonyms, Ukrainian and Polish instructions, and three requests for controls that weren't there.

| Selection method | Correct picks |
| --- | ---: |
| One call over all candidates | 26/36 |
| Pick winners from chunks, then choose among winners | 28/36 |
| Choose a label, then resolve duplicates | 33/36 |

Voting across multiple attempts helped on a separate set of 56 commands, from 49 to 53 correct. It took about ten calls and nine seconds per command. I'd reserve that for difficult steps.

I would also keep counting and comparisons in code. The model extracted all 20 books and prices on a category page correctly, then said there were 32 books.
