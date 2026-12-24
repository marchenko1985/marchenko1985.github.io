# Preprocessing vacancy descriptions in Ukrainian, Russian and English

Would you count “Python developer” and “Python developers” as the same thing? For a category like software development, probably. For a comparison of two edits, I might want to see exactly which word changed. And if a recruiter changes “experience required” to “no experience required”, dropping a single common word can hide the whole edit.

I found a Flask experiment that kept enough information to make those decisions later. I no longer remember which problem came first. The working part of the design took one HTML document at a time. The route named `/sim,` still returned `HELLO`. There was no completed similarity score or evaluation.

## What came back from a POST

The root endpoint read the request body as UTF-8 HTML. It returned the original HTML, extracted text, detected language, tokens, a two-sentence summary and matches from a synonym dictionary. Each token had its own record, in reading order.

Here's a shortened, illustrative record for one occurrence of “developers” in a document that uses the plural twice.

```json
{"word":"Developers","lower":"developers","freq":2,"norm":"developer","pos":"NNS","punct":false,"stop":false}
```

The distinction between `freq` and `norm` matters. If “developer” also appears once, the document contains three mentions of the lemma. Summing the stored frequencies for all three records gives five. Count each record once instead.

## Two language decisions

First I counted how many **distinct** words in the document occurred in each language's stopword list. I used NLTK for English and Russian and a separate list for Ukrainian. Repeating “the” ten times still gave English one vote. A title like “Senior Python Developer” can give every language zero votes. The original code picked a maximum anyway. Today I'd report a tie as unknown.

Then I looked at the letters of each word. A Ukrainian vacancy might mention Python and SQL in English. Ukrainian and Russian share many letters, so the original code had a special case for ambiguous Cyrillic words.

```python
def word_lang(word, text_language):
    word_language = language_by_alphabets(word)
    if text_language == 'ukrainian' and word_language == 'russian':
        word_language = 'ukrainian'
    return word_language

def gnf(word, text_language, normalizers):
    word_language = word_lang(word, text_language)
    if word_language == 'english':
        return normalizers['english'].lemmatize(word)
    else:
        return normalizers[word_language].parse(word)[0].normal_form
```

These are the original helpers. The last line used the first analysis from a Russian or Ukrainian `pymorphy2` dictionary. The English path called the lemmatizer without passing a part of speech. Tagging each word separately also lost the context that distinguishes “we test” from “a test”. I'd keep the original spelling next to every guess.

## Try two different views of the same records

This reconstruction starts after tokenization and lemmatization. It uses synthetic records and runs with plain Python.

```python
from collections import Counter

def features(rows):
    counts = Counter()
    pairs = []
    previous = None
    for row in rows:
        if row["punct"]:
            previous = None
            continue
        term = row["norm"]
        if not row["stop"]:
            counts[term] += 1
        if previous is not None:
            pairs.append((previous, term))
        previous = term
    return counts, pairs

rows = [
    {"norm": word, "stop": word == "no", "punct": word == "."}
    for word in ["developer", ".", "no", "experience", "require", "."]
]
counts, pairs = features(rows)
assert counts == {"developer": 1, "experience": 1, "require": 1}
assert pairs == [("no", "experience"), ("experience", "require")]
```

Delete “no” and the counts stay identical. The pairs lose one entry. Resetting at punctuation also prevents an invented “developer no” pair across sentences. For real vacancies I'd first protect names like C++, C# and .NET from the original `wordpunct_tokenize` split.

I could train a category classifier on previously labeled vacancies or a [naïve Bayes spam filter](/naive-bayes/) on moderation decisions. For [text overlap](/sravnenie-dvuh-tekstov-na-unikalnost/) I'd compare sets of pairs. For [recommendations](/recommendation-experiments/) I'd try shared skills as a first guess for a new vacancy before anyone has viewed it. Each use needs its own test data.

## Two things I'd fix before reusing the summary

The summarizer asserted that it had at least two sentences. A one-line vacancy could therefore fail the entire request. I'd cap the requested count at the number of available sentences and return an empty summary for empty input.

It also built a frequency table from lowercase spellings, checked whether the lemma was in the table, then added the frequency of the spelling. If the only occurrence was “developers”, looking up “developer” could skip it entirely. I'd build and score against the same lemma counts, keeping the original sentences for display.
