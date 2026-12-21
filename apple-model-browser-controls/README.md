# Picking browser controls with Apple's on-device model

On a page with an Edit button in every row, asking the model for a DOM element ID gave it two jobs at once. It had to recognize the action and locate the right record. Splitting those decisions improved the result from 26 to 33 correct picks on the same 36 instructions.

## Pick a label, then a row

Suppose the instruction is “Change the title of Dune.” The page has a search field and a table of books. Each row has Edit and Remove buttons.

1. Collect the distinct control labels from the page. Ask the model to choose among Search, Edit, Remove and no match.
2. For Edit, collect only the matching buttons. Give the model their row text so it can distinguish Dune from the other books.
3. Resolve the selected row and button in code. After the click, check that the editor actually opened for Dune. Hand an ambiguous match back to the caller.

A concrete reason to prefer labels emerged on a different page. The model could describe the Terms link in the footer, yet chose Privacy when asked to return an opaque ID.

## What the tests measured

The September 2026 tests ran on an M5 Mac with macOS 27.0. The 36 instructions used a synthetic application and included synonyms, Ukrainian and Polish instructions, and three requests for controls that weren't there.

| Selection method | Correct picks |
| --- | ---: |
| One call over all candidates | 26/36 |
| Pick winners from chunks, then choose among winners | 28/36 |
| Choose a label, then resolve duplicates | 33/36 |

Voting across multiple attempts helped on a separate set of 56 commands, from 49 to 53 correct. It took about ten calls and nine seconds per command. I'd reserve that for difficult steps.

## Who decides what to do next?

The model extracted all 20 books and their prices from a category page, then said there were 32 books. Count the returned rows in code. The same division of work helped with navigation. Left to plan and navigate on its own, the model completed only two to four of seven tasks across runs.

In a later comparison, a larger agent kept the test plan and delegated individual browser operations to the local model. On five pull requests this reached the same verdicts as a tester that read page snapshots directly. It cost roughly a third to half as much and took about twice as long per plan. Five matching verdicts are encouraging, but both testers could still miss the same defect.
