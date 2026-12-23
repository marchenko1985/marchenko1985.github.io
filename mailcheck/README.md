# Did you mean gmail.com? A typo check in plain JavaScript

Type `Ada+news@gmial.com` into an email field and the browser is happy. It looks like an email address. But I would still like the form to ask if I meant `gmail.com`.

[Download the demo](mailcheck.zip), unzip it and open `mailcheck.html` in your browser. Change the domain, watch the scores and click the suggestion to accept it. The page works offline too. It never sends the address anywhere.

I built the first version in 2017 to show how little code this takes. All I needed was a list of common domains and a way to count edits. The numbers below are synthetic.

## Count the edits after the @

Levenshtein distance counts insertions, deletions and substitutions. Changing `gmal.com` into `gmail.com` costs one insertion. Swapping the two letters in `gmial.com` costs two substitutions under this rule. That's why I allowed two edits.

The original used a matrix. Each cell held the cheapest way to turn one prefix into another. We only need the previous row and the row we're building.

```js
function distance(a, b) {
  let row = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (const x of a) {
    const next = [row[0] + 1];
    for (let i = 0; i < b.length; i++) {
      next.push(Math.min(
        row[i + 1] + 1,
        next[i] + 1,
        row[i] + (x === b[i] ? 0 : 1)
      ));
    }
    row = next;
  }
  return row[b.length];
}
```

The three choices inside `Math.min` are deleting the current character, inserting one and matching or replacing one. The first row starts at zero and counts how many insertions it takes to build each prefix from an empty string.

## What happens when two domains are close?

My original page used a frequency table. Every extra edit increased the denominator by one.

```js
const counts = new Map([
  ["gmail.com", 900], ["gmx.com", 60], ["ymail.com", 30],
  ["hotmail.com", 300], ["outlook.com", 250]
]);

function rank(domain) {
  const candidates = [];
  for (const [name, count] of counts) {
    if (Math.abs(name.length - domain.length) > 2) continue;
    const edits = distance(domain, name);
    if (edits <= 2) {
      candidates.push({ name, edits, count, score: count / (1 + edits) });
    }
  }
  return candidates.sort((a, b) => b.score - a.score);
}
```

Try `rank("gmal.com")`. Gmail is one edit away and scores 450. GMX is two edits away and scores 20. For `gmial.com`, Gmail scores 300. The score is just a way to order candidates. It says nothing about the probability that a mailbox exists.

The length check avoids building rows for impossible matches. My first version used strict inequalities that accidentally discarded domains exactly two characters shorter or longer. Try `gma.com` to see why that matters. Inserting `il` gives `gmail.com` in exactly two edits.

## Why I would never replace the address automatically

In this example even `rank("ymail.com")` puts Gmail first. It gets 450 points while the exact ymail.com match gets only 30. That's a good reason to check for an exact match **before** ranking.

```js
function suggest(address) {
  const parts = address.split("@");
  if (parts.length !== 2 || !parts[0] || !parts[1]) return null;
  const domain = parts[1].toLowerCase();
  if (counts.has(domain)) return null;
  const best = rank(domain)[0];
  return best ? parts[0] + "@" + best.name : null;
}
```

This assumes a simple address from an email input. Leave everything before the `@` alone, including capitalization and tags like `+news`. Even a domain missing from the list may be exactly what the person intended. Offer the suggestion and let them keep typing.
