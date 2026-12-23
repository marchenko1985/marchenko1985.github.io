# What does Elasticsearch do with “backup-илась” in a Russian sentence?

I found this test string in a PowerShell experiment from 2017.

```text
Мама <b>мыла</b> раму и backup-илась в git-е
```

The first half is a familiar Russian sentence about washing a window frame. Then an English technical term acquires a Russian ending. If someone searches for `backup`, do they find that document? Before tuning relevance I would check what survived tokenization.

## Run one sentence through several analyzers

The original image used Elasticsearch 5.2.1, the third-party morphology plugin for that release and Elastic's `analysis-ukrainian` plugin. I called the index `esm`. Its text field used this custom analyzer.

```json
{
  "type": "custom",
  "char_filter": ["html_strip"],
  "tokenizer": "standard",
  "filter": ["lowercase", "russian_morphology", "english_morphology"]
}
```

That fragment belongs under `settings.analysis.analyzer.esm`. The two morphology filters came from the old plugin. The archived download URL is obsolete. The useful part of the experiment can be repeated without installing it.

Here is a reconstruction for a local test node. The first request stops before stemming. Save the tokens so you can tell whether a change came from splitting a word or reducing it to its stem.

```powershell
$sentence = 'Мама <b>мыла</b> раму и backup-илась в git-е'

function Show-Tokens($analysis) {
    $body = $analysis + @{ text = $sentence }
    $json = $body | ConvertTo-Json -Depth 10
    $result = Invoke-RestMethod -Method Post -Uri 'http://localhost:9200/_analyze' `
        -ContentType 'application/json; charset=utf-8' -Body $json
    $result.tokens | Select-Object position, token, start_offset, end_offset
}

Show-Tokens @{
    char_filter = @('html_strip')
    tokenizer = 'standard'
    filter = @('lowercase')
}
Show-Tokens @{
    char_filter = @('html_strip')
    tokenizer = 'standard'
    filter = @('lowercase',
        @{ type = 'stop'; stopwords = '_russian_' },
        @{ type = 'stemmer'; language = 'russian' })
}
```

For an index-defined analyzer, change the URL to `/esm/_analyze` on that node and pass `@{ analyzer = 'esm' }`. The original also tried the Ukrainian analyzer and a chain called `both`. That chain ran English possessive removal, lowercasing, English stopword removal and stemming, Russian stopword removal and stemming, then attempted Ukrainian stemming. Every surviving token passed through each stage. Nothing selected a language per token.

## What to compare

- Check that the HTML tags disappear while the word inside them survives. Compare the positions of `backup` and its suffix before adding any language filters.
- Try `мыла` alone and compare it with `мыть` (to wash) and `мыло` (soap). The same spelling can have different grammatical interpretations. Check for alternative tokens at one position.
- Repeat with a Ukrainian pair such as `книга` and `книги`. The original mixed sentence alone was a poor test of Ukrainian morphology.

The archive had the requests but no token dumps. I can't say which analyzer won or whether the combined chain loaded successfully. The Ukrainian plugin's named analyzer and a generic stemmer configured with a language string are different components. Test each independently before combining them.
