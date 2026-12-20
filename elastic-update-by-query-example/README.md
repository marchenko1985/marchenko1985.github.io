# Update anonymous and signed-in Elasticsearch profiles together

The anonymous profile had `cid=1`. The signed-in profile had both `cid=1` and `uid=1`. Elasticsearch generated the document IDs. Match either business identifier to mark the same vacancy as disliked in both profiles.

```http
POST /profiles/_update_by_query
{
  "query": {
    "bool": {
      "should": [
        {
          "term": {
            "cid": "1"
          }
        },
        {
          "term": {
            "uid": "1"
          }
        }
      ],
      "minimum_should_match": 1
    }
  },
  "script": {
    "source": "ctx._source.vacancies_disliked[params.vid.toString()] = true",
    "lang": "painless",
    "params": {
      "vid": 123
    }
  }
}
```

This assumes exact-match IDs and an existing `vacancies_disliked` object. Preview the query with `_search`. Every match gets updated, even if more than two profiles share these IDs. The old request used a profile type in the path and `inline` for the script.
