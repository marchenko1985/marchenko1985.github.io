# Find known keywords in a vacancy by indexing the dictionary in Elasticsearch

We had a list of keywords and a vacancy description. Our database code walked through the list and checked the same description again for every keyword. That took too long and consumed too many resources.

We turned the search around. Each keyword became a document in Elasticsearch. The entire vacancy description became the query. The hits were the keywords we wanted to extract.

I remember getting the answer quickly in a single search request. I don't have comparable timings or a record of how many matches we missed. The latter turned out to be an interesting question when I reopened the experiment.

## Why a phrase has to stay together

Suppose the dictionary contains “Machine Learning”, “SQL”, “SQL Server Reporting Services” and “Learning Management”. Here is the vacancy.

> We need Machine Learning and SQL Server Reporting Services

At index time the keyword tokenizer keeps “Machine Learning” as **one term**, spaces included. At search time a shingle filter turns adjacent words into candidate phrases. The query produces `machine learning` and `learning and`. It never produces `learning management`, so that entry doesn't match just because the vacancy mentioned learning.

The work of generating candidates depends on the description length and the maximum phrase length. Elasticsearch can look up those terms in its inverted index. We no longer had to rescan the description for every dictionary entry.

## What the old configuration actually did

The saved mapping defined a filter called `myshingle` but the analyzer referenced the built-in `shingle`. Its defaults emit individual words and adjacent pairs. The custom definition also set the minimum shingle size to 1. To include individual words, use `output_unigrams` and start shingles at 2.

I counted the titles in the archived bulk file by splitting on whitespace. These counts describe the dictionary, not the frequency of those phrases in vacancies.

| Words in a title | Entries |
| --- | ---: |
| One | 8,446 |
| Two | 9,017 |
| Three | 5,699 |
| Four | 2,276 |
| Five or more | 1,538 |

That leaves 9,513 titles beyond the default two-word limit. I checked the example sentence with Lucene 9.12.1's whitespace tokenizer, lowercase filter and shingle filter. The default produced 17 tokens. Raising the maximum to four produced 30, including `sql server reporting services`. Even four leaves 1,538 longer titles outside the window.

## Rebuild the experiment

Here is a reconstruction for Elasticsearch Dev Tools using synthetic data and a mapping without the old document type. The important detail is that the search analyzer actually names the custom filter.

```http
PUT vacancy-keywords-demo
{
  "settings": {
    "analysis": {
      "filter": {
        "phrases": {
          "type": "shingle",
          "min_shingle_size": 2,
          "max_shingle_size": 4,
          "output_unigrams": true
        }
      },
      "analyzer": {
        "whole_title": {
          "type": "custom",
          "tokenizer": "keyword",
          "filter": ["asciifolding", "lowercase"]
        },
        "description": {
          "type": "custom",
          "tokenizer": "whitespace",
          "filter": ["asciifolding", "lowercase", "phrases"]
        }
      }
    }
  },
  "mappings": {
    "properties": {
      "title": {
        "type": "text",
        "analyzer": "whole_title",
        "search_analyzer": "description"
      }
    }
  }
}

POST vacancy-keywords-demo/_bulk?refresh=true
{"index":{"_id":"1"}}
{"title":"Machine Learning"}
{"index":{"_id":"2"}}
{"title":"SQL"}
{"index":{"_id":"3"}}
{"title":"SQL Server Reporting Services"}
{"index":{"_id":"4"}}
{"title":"Learning Management"}

POST vacancy-keywords-demo/_search
{
  "size": 10,
  "_source": ["title"],
  "query": {
    "match": {
      "title": "We need Machine Learning and SQL Server Reporting Services"
    }
  }
}
```

Expect IDs 1, 2 and 3 in any order. Both SQL and the longer phrase qualify. If the application wants only the longest match, it has to decide which overlapping hits to keep. For a real dictionary, check the total hit count and page through results if needed. A default page of ten can silently leave keywords out of the application.

## Debug a missing keyword

Try this before adjusting the relevance score.

```http
POST vacancy-keywords-demo/_analyze
{
  "analyzer": "description",
  "text": "We need machine learning, C++ and SQL."
}
```

Whitespace tokenization leaves the comma on `learning,` and the period on `sql.`. Neither term matches its clean dictionary spelling. Blindly stripping punctuation would damage `C++`, `C#` and `.NET`. I'd normalize whitespace and sentence punctuation on both sides, then test those names explicitly.

For a new comparison I'd run both implementations on the same vacancies, compare the returned keyword IDs and only then compare latency and CPU time. A shorter phrase window can make a search faster simply by answering less of the question.
