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
