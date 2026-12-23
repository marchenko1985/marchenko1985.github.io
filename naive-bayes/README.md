# Work through a naïve Bayes spam filter by hand

I tried this after finding that the SQL Server Integration Services Term Extraction and Term Lookup components I investigated only supported English. The [article that inspired the experiment](https://bazhenov.me/blog/2012/06/11/naive-bayes.html) helped me reduce it to counting words. I’ve kept the Russian tokens so the calculation can be compared with the original programs.

| Training message | Meaning | Class |
|---|---|---|
| предоставляю услуги бухгалтера | I offer accounting services | Spam |
| спешите купить виагру | Hurry and buy Viagra | Spam |
| надо купить молоко | Need to buy milk | Ham |

There are nine word occurrences and eight distinct words. `купить` (buy) occurs in both classes. For each class, start with its share of the three messages. Add the log likelihood of each token using add-one smoothing.

```text
score(c) = ln(documents_in_class / documents)
         + sum over input tokens w of ln((count(w,c) + 1) / (tokens_in_class + vocabulary_size))
```

## Classify “надо купить сигареты” (need to buy cigarettes)

The spam messages contain six tokens. The ham message contains three. The input counts for spam are 0, 1, 0 and for ham they are 1, 1, 0.

```text
spam = ln(2/3) + ln(1/14) + ln(2/14) + ln(1/14) = -7.629
ham  = ln(1/3) + ln(2/11) + ln(2/11) + ln(1/11) = -6.906
```

The larger score wins, so this message goes to ham. These are log scores, not normalized probabilities. I included the unseen word `сигареты` with a count of zero in both classes and left the vocabulary size at eight. A fixed-vocabulary model would normally ignore unknown tokens or reserve an unknown token during training.

## Where the database examples diverge

My [MySQL procedures](training.sql.txt) and [MongoDB shell example](training.mongo.txt) kept separate statistics per user. MongoDB’s `$inc` with `upsert` simplified adding a word that might already exist. The SQL file starts by dropping its example tables. Use a disposable database only.

Both original implementations count matching rows. That happens to work when each word occurs once per class. Add `надо купить виагру` (need to buy Viagra) as spam. Now spam has nine occurrences and seven distinct words. `купить` has a spam count of two even though it occupies one row. Sum the counters for the class total and read the word’s counter for its frequency. Keep the distinct-row count only for vocabulary size.

With that correction the scores become −6.996 for spam and −7.194 for ham. The decision flips. The [browser demo](bayes.html.txt) is another historical implementation.

## Why did this vacancy get flagged?

When I tried this on job postings, I wanted to see which words pushed a description toward spam. The C# prototype sent the text to the Elasticsearch `_analyze` endpoint and read each `token` from the response. Training updated SQL Server once per extracted term and once per document. Scoring used the same extractor. To reproduce a decision, save the analyzer settings and inspect the tokens it actually returned. Stemming can make two different spellings share a counter.

The prototype exposed both scores and a list of terms. There was a trap in that list. I walked the input once for spam and again for ham, incrementing the displayed occurrence count on both passes. A word typed once appeared twice in the explanation. Each class score still used it once.

I'd now build the explanation in one pass. Subtract the ham score from the spam score. Each word contributes the log of the ratio of its two smoothed likelihoods. Positive values favor spam. Here is a reconstruction using the original three messages and their literal tokens.

```js
function explain(tokens, counts, spamTotal, hamTotal, vocabulary, priorOdds) {
  const frequency = new Map()
  for (const word of tokens) frequency.set(word, (frequency.get(word) ?? 0) + 1)

  let margin = Math.log(priorOdds)
  const terms = []
  for (const [word, n] of frequency) {
    const [spam, ham] = counts.get(word) ?? [0, 0]
    const contribution = n * Math.log(
      ((spam + 1) / (spamTotal + vocabulary)) /
      ((ham + 1) / (hamTotal + vocabulary))
    )
    terms.push({ word, n, contribution })
    margin += contribution
  }
  return { terms, margin }
}

// Only the rows needed for this input. Totals cover the whole training set.
const counts = new Map([['надо', [0, 1]], ['купить', [1, 1]]])
const result = explain(['надо', 'купить', 'сигареты'], counts, 6, 3, 8, 2)
console.table(result.terms)
console.log(result.margin.toFixed(3)) // -0.723
```

The prior gives spam a head start of +0.693. Then `надо` costs it 0.934, and both `купить` and `сигареты` cost it 0.241 each. Even the unseen word changes the answer's margin because the denominators differ. With the fixed-vocabulary convention, drop that last term and the margin becomes −0.482. Try repeating `купить` instead. Its contribution should double and the prior should stay put.

I found the same three training messages commented out in a later Node.js experiment. The active code stripped HTML from vacancy descriptions and used Natural's `BayesClassifier` with `PorterStemmerRu`. Its labels were `sales` and `na`. Despite variables named `spam` and `ham`, that run classified sales vacancies. It tells me nothing about how often the spam filter rejected a legitimate posting.

## What if two people disagree about the same text?

In a 2018 experiment I replaced the spam and ham labels with `like` and `dislike`. If I like a description and you dislike it, both examples are correct. Pooling our votes would teach the classifier how popular the description was across the two of us. I wanted a prediction for each of us, so each profile got its own model.

The Node.js demo handled `/like` and `/dislike` by loading the profile's JSON file or creating a classifier on the first vote. It added one document, trained and saved the model. `/classify` loaded that same file. Here's a reconstruction of one profile's first two votes using synthetic Russian text and the Natural API from the demo.

```js
const natural = require('natural')
const strip = require('striptags')
const clean = text => strip(text.replace(/&nbsp;/gi, ' '))
const stemmer = natural.PorterStemmerRu
const model = new natural.BayesClassifier(stemmer)
const file = 'reader-a.json'

model.addDocument(clean('<p>Разработка программ</p>'), 'like')
model.addDocument(clean('<p>Продажа автомобилей</p>'), 'dislike')
model.train()
model.save(file, err => {
  if (err) throw err
  natural.BayesClassifier.load(file, stemmer, (err, restored) => {
    if (err) throw err
    console.log(restored.classify(clean('<p>Разработка игр</p>')))
  })
})
```

The original server stripped markup when learning but passed the submitted text straight to `classify`. The example cleans both inputs. To check that profiles stay separate, train a second file with the labels reversed and classify the same description with both. Opposite answers would check the wiring. Measuring usefulness would take fresh votes from each reader, held back until after prediction.
