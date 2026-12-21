# Ping Pong TDD with Claude Code while the conversation stays open

One of my favourite early experiments with coding agents was being able to keep talking to Claude while another agent wrote a failing test.

I'd agree on one piece of behaviour with Claude in the main session. Claude would send a tester off to write an example. While that was happening, we could keep talking about the feature. By the time the test came back, we might have settled the next question or even realised we'd asked for the wrong thing.

The distinction that made this work was **what could happen at the same time**. The conversation and the work could overlap. The agents editing the same checkout still took turns.

## Two versions of the experiment

In May I tried this in a fresh Rails 8.1 app with SQLite and Minitest. I had a `/pingpong` skill and three jobs to hand out. RED wrote one failing test. GREEN made it pass. BLUE looked for a useful refactoring every two or three cycles. I kept the main session responsible for deciding what to do next with me, reviewing each change and committing it.

In June I adapted the idea to an existing Rails app with RSpec. The coordinator instructions now explicitly asked Claude Code to launch subagents with `run_in_background: true`. Claude Code notified the coordinator when an agent finished. That left the main session available without making me watch a terminal and relay results between agents.

Here is a condensed version of the instructions I would start with again. The first block belongs in the coordinator skill. The role descriptions below it belong with the individual agents.

```text
/pingpong

Agree on one observable behaviour with me. If a requirements document
already settles a question, use it. Ask about unresolved trade-offs.

Keep one editing agent active at a time. Dispatch it in the background.
Tell me what it is working on and stay available for discussion.
Record new decisions as they arrive.

On completion, read the diff and compare it with the latest decisions.
Run the relevant tests yourself. If the result is wrong, send the
evidence back to the responsible agent. Otherwise commit only the
reviewed files and record the next step. Do not write the fix yourself.
```

```text
tdd-tester (RED)
Write one example for the agreed behaviour. Change only tests and any
necessary test data. Run it. Return the path, command and failure.

tdd-implementer (GREEN)
Read the accepted example and its failure. Make the smallest production
change that satisfies it. Leave the test alone. Report the files changed
and test results. Flag any contradiction instead of relaxing the assertion.

tdd-blue (BLUE)
Start from passing tests. Improve the structure without changing behaviour.
Run the same tests again. If there is nothing worth changing, say so.
```

Those were instructions to agents that shared a working tree. The coordinator still had to check the diff. The role descriptions gave me a rule to review against. They didn’t enforce filesystem isolation.

## A change of mind during RED

Here is a reconstructed example using plain Ruby and Minitest so the handoff is easy to reproduce. Suppose shipping costs 500 cents and becomes free on orders *over* 5,000 cents. The current implementation already charges the flat rate.

```ruby
# shipping.rb
def shipping_cents(subtotal)
  500
end
```

I ask the coordinator to start with a qualifying order. It sends the tester a concrete case, 5,001 cents. While the tester works, we discuss what the checkout promises a customer whose basket is exactly 5,000 cents. We decide that order should qualify too.

The tester is already working from the earlier wording. In this version of the workflow we let it finish. The coordinator writes down the new decision immediately. When the result arrives it has to answer a surprisingly useful question. **Is this test still true?**

If the tester wrote an example for 5,001, yes. Keep it and queue the boundary case. If it wrote an example charging 500 at exactly 5,000, send it back to RED with the corrected decision. Otherwise GREEN would be doing its job perfectly by implementing a rule we had just abandoned.

Here is the first case.

```ruby
# shipping_test.rb
require "minitest/autorun"
require_relative "shipping"

class ShippingTest < Minitest::Test
  def test_above_threshold
    assert_equal 0, shipping_cents(5_001)
  end
end
```

Run `ruby shipping_test.rb`. The expected failure is 0 versus 500. A missing file or broken fixture is also red on the screen, but neither demonstrates that shipping is calculated incorrectly. If the new test already passes, find out what behaviour it actually exercised before commissioning any production code.

Once the coordinator verifies the failure it commits RED locally and hands GREEN the actual assertion, failure and current implementation. Here is an example of that handoff.

```text
shipping_test.rb, test_above_threshold
assert_equal 0, shipping_cents(5_001)
Expected 0, actual 500. shipping.rb currently returns a flat 500.
Free shipping starts at 5,000 inclusive. Change shipping.rb only.
Run ruby shipping_test.rb and report the result.
```

```ruby
# shipping.rb
def shipping_cents(subtotal)
  subtotal >= 5_000 ? 0 : 500
end
```

The next two examples belong inside `ShippingTest`.

```ruby
def test_at_threshold
  assert_equal 0, shipping_cents(5_000)
end

def test_below_threshold
  assert_equal 500, shipping_cents(4_999)
end
```

Both already pass. This is a case where I'd refine my original coordinator instructions. They said to reject a passing RED test. I'd keep a valuable boundary example as regression coverage and record that it passed on arrival. There's no reason to break working code to manufacture another RED turn.

To see what the boundary example buys us, temporarily replace `>=` with `>`. The first example stays green. Only `test_at_threshold` fails. Restore `>=` and run the three again. I'd skip BLUE here. A single comparison doesn't need an abstraction just because the refactoring agent is available.

## What the coordinator needed to remember

I kept a Markdown file per session under `docs/sessions/`. The coordinator updated it after each turn. A small record like this was enough to keep the two timelines straight.

```text
Goal       Free shipping for qualifying baskets
In flight  RED #1, above threshold, tester owns shipping_test.rb
Decision   Exactly 5,000 qualifies. Confirmed after RED #1 started.
On return Check the assertion against the inclusive threshold.
Next       Verify 5,000 and 4,999 explicitly.
```

After accepting a turn, replace the in-flight entry with the phase, changed paths, commit and test result. On resume, compare that record with the working tree before dispatching another agent. If the user changes a rule after it has already been implemented, discuss the correction and keep a record of what changed.

The agent that wrote the test didn't need the entire conversation. The coordinator did need to reread the test before handing it off. That was the point where a new decision could still change the direction of the work.

## What changed in a larger Rails app

- **Test commands mattered.** The project's bare test wrapper could reset a database and write an HTML report while the terminal looked idle. We supplied an explicit spec path for RED. After GREEN the coordinator ran the same file and then the surrounding spec directory. The broader suite, lint and Brakeman came before opening a pull request.
- **Commits needed boundaries.** The first experiment used `git add -A`. In a busy checkout that could sweep in unrelated changes. The later coordinator staged explicit paths and reviewed the staged diff. RED commits were local checkpoints. I'd keep a deliberately failing checkpoint off a shared branch.
- **The watcher was optional.** A second Claude Code session could follow the first session's JSONL log and show dispatches, tool calls and messages. That was useful for demonstrating what was happening. Completion notifications drove the handoffs, so the workflow still worked without the watcher.

I didn't measure whether this produced better code or saved tokens. What worked for me was being able to stay in the design conversation. We could settle the next example while the current one was being written, and the coordinator had a specific moment to apply that decision before anyone started implementing it.
