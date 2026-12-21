# A discovery game for kids where Claude invents the recipes

I wanted to make a game kids could keep playing without waiting for me to write another batch of recipes. I called it **Лабораторія чудес** (Laboratory of Wonders). It started with four cards in Ukrainian. Fire, water, earth and air.

Imagine mixing Вогонь (fire) and Вода (water) and getting Пара (steam). The interesting part is what happens next. Steam becomes a card. What if I mix it with air? What if I mix steam with itself?

With four cards there are ten unordered pairs, including doubles. Adding steam opens up five more pairs. That was the whole loop. There was no final recipe to unlock, although nothing guaranteed that every round would produce something new.

## Two slots and a collection

I used a small Node.js server with no npm dependencies and a plain HTML page. The browser loaded the cards and the number of combinations tried from `GET /api/state`. Tapping a card filled the first empty slot. A third tap replaced the second ingredient, so a child could keep the first one and try alternatives.

With both slots filled, **Змішати!** (Mix!) sent a `POST /api/combine` request.

```json
{"a":"Вогонь","b":"Вода"}
```

The button changed to Змішуємо… (Mixing…) and the selection stayed locked until the reply arrived. The page displayed a short explanation, highlighted a new card if there was one, then cleared both slots. Ingredients were never consumed.

## Ask for one recipe at a time

The server looked up both names in the collection before calling Claude. This let the kids play by choosing pictures without having to type a prompt. Here's a shortened reconstruction of the prompt. The server filled in the pair, the collection and the emojis already in use on each new request.

```text
The player combines "Вогонь" + "Вода".
Already discovered: Вогонь 🔥, Вода 💧, Земля 🌍, Повітря 💨.
Used emojis: 🔥 💧 🌍 💨.

Pick one concrete, child-friendly thing. The connection should feel
logical or delightfully intuitive. Prefer a new ingredient, but if the
natural answer exists, use its exact name. If Вітер already exists,
don't add Бриз or Повів just to make something new.

Give it a capitalized Ukrainian name of 1–3 words and one emoji.
For a new ingredient pick an unused emoji. Explain what happened
in one short, fun sentence in Ukrainian.
If the pair makes no sense, return success=false and result=null.
Reply with JSON only, with keys success, result and flavor.
A successful result contains name and emoji.
```

For that pair, a reply might look like this.

```json
{
  "success": true,
  "result": {"name": "Пара", "emoji": "♨️"},
  "flavor": "Вогонь нагрів воду, і вона піднялася вгору парою!"
}
```

I used a signed-in Claude CLI on the server. The original call used Node's `execFile`, which passed the prompt as a single argument. Here is the async equivalent.

```js
import { execFile } from 'node:child_process'
import { promisify } from 'node:util'

const run = promisify(execFile)
async function generate(prompt) {
  const model = process.env.ENGINE_MODEL || 'haiku'
  const { stdout } = await run('claude', ['-p', '--model', model, prompt],
    { timeout: 90_000 })
  return JSON.parse(stdout)
}
```

The prototype also tolerated Markdown fences by extracting the first opening brace through the last closing brace. It checked for a boolean `success` and a nonempty name on success. A timeout or invalid reply got one retry, then an HTTP 502. **A failed call shouldn't teach the game that two ingredients don't mix.** A valid negative answer, on the other hand, was a recipe worth remembering.

## Remember pairs separately from discoveries

I kept two collections in `data/state.json`. The elements recorded the first pair that discovered each new card. The recipes recorded every tried pair, including misses and alternate ways to make an existing card. The counter was the number of recipe keys.

Here's the core logic condensed for reuse. It takes two known cards and an `ask` function that returns a validated reply.

```js
async function mix(state, a, b, ask) {
  const key = [a.name, b.name].map(s => s.toLowerCase()).sort().join(' + ')
  const cached = state.recipes[key]
  if (cached) return { ...cached, repeat: true, newDiscovery: false }

  const { success, result, flavor } = await ask(a, b)
  let card = null
  let newDiscovery = false
  if (success) {
    card = state.elements.find(e =>
      e.name.toLowerCase() === result.name.toLowerCase())
    if (!card) {
      card = { ...result, parents: [a.name, b.name] }
      state.elements.push(card)
      newDiscovery = true
    }
  }
  const recipe = {
    success, flavor,
    result: card && { name: card.name, emoji: card.emoji }
  }
  state.recipes[key] = recipe
  return { ...recipe, repeat: false, newDiscovery }
}
```

Save the state after a new recipe and return the updated collection with the reply. Reload the file on startup. My local version shared one collection across browsers. `POST /api/reset` started it over with the four original cards.

I'd test the loop with a fake model first. Give fire and water a steam reply. Reverse the pair after reloading the file and check that the model gets no second call. Then have a different pair return steam with a different emoji. The recipe count should go up, the card count should stay put, and steam should keep its original picture and parents.

## What I'd change for another round

The recipe cache gave the game a consistent memory even though the prompt changed with every discovery. There was a cost to that choice. A disappointing answer stuck around too. I'd add a way for a parent to forget one recipe without resetting the whole collection.

I'd also render generated strings with `textContent` and review new results before showing them to younger children. Asking for child-friendly text in a prompt can't guarantee it. For a game shared across devices I'd give each family a separate save and make simultaneous requests for the same pair share one pending model call.
