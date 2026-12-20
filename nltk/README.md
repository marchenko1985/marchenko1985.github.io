# Stem Russian and English words and tag tokens with NLTK

The Russian Snowball stemmer reduced `киева` to `киев` and Porter reduced `buying` to `buy`. A stem can differ from a dictionary entry. Compare the [pymorphy normalization experiment](../pymorphy/README.md).

Install NLTK in a virtual environment. Only the tagging example needs the Brown corpus.

```bash
python -m pip install nltk
python -m nltk.downloader brown
```

```python
from nltk import stem
print(stem.SnowballStemmer("russian").stem("киева"))
print(stem.PorterStemmer().stem("buying"))
```

## Tokenization and tagging

This is the original Python 2 session. The regular expression keeps punctuation runs as tokens. The unigram tagger assigns the most frequent training tag for each word without looking at the neighboring tokens. Unknown words can receive `None`.

```pycon
>>> import nltk
>>> tokenizer = nltk.tokenize.RegexpTokenizer(r'\w+|[^\w\s]+')
>>> tagger = nltk.UnigramTagger(nltk.corpus.brown.tagged_sents())
>>> tokenized = tokenizer.tokenize("Hello World! Mac was here.")
>>> print tokenized
['Hello', 'World', '!', 'Mac', 'was', 'here', '.']
>>> tagged = tagger.tag(tokenized)
>>> print tagged
[('Hello', 'UH'), ('World', 'NN-TL'), ('!', '.'), ('Mac', 'NP'), ('was', 'BEDZ'), ('here', 'RB'), ('.', '.')]
```
