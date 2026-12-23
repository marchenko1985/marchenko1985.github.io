# Keep all color facets when filtering Elasticsearch hits by color

I indexed Audi, BMW and ZAZ cars in red, blue and green, one per combination. Filtering both fields in the query leaves just green in the facet. Move color to `post_filter` so the aggregation sees all three ZAZ cars.

```http
POST cars/_search
{
  "query": {
    "term": {
      "manufacturer.keyword": {
        "value": "zaz"
      }
    }
  },
  "post_filter": {
    "term": {
      "color.keyword": "green"
    }
  },
    "aggs" : {
        "all_colors": {
            "terms" : { "field" : "color.keyword" }
        }
    }
}
```

The hits contain one green ZAZ. The `all_colors` buckets contain one red, one blue and one green. Moving the manufacturer into `post_filter` as well would count all nine cars.

## Count only a fixed list of choices

Another version of this experiment requested a terms aggregation and then kept only the keys in my input list in C#. That works with three colors. With thousands of distinct values the default terms aggregation returns just ten buckets. A rare color can disappear before the client gets a chance to look for it.

For a short list of known values I would replace the `aggs` block above with named filters. Keep the same manufacturer query and green post-filter.

```json
{
  "aggs": {
    "selected_colors": {
      "filters": {
        "filters": {
          "red":    { "term": { "color.keyword": "red" } },
          "green":  { "term": { "color.keyword": "green" } },
          "purple": { "term": { "color.keyword": "purple" } }
        }
      }
    }
  }
}
```

Read `aggregations.selected_colors.buckets.purple.doc_count`. With the sample cars, red and green each have one match and purple has an explicit zero. A missing key in a top-ten list would never tell me that.

## What if the user selects two facets?

My vacancy search demo matched a phrase in the job title, company or synonyms. It put both city and schedule in `post_filter`. That kept all the choices visible, but it also meant neither selection affected either count.

Take three matching vacancies. Kyiv has one full-time and one part-time job. Lviv has one full-time job. Select Kyiv and part-time. The one hit is correct, yet the city buckets still say Kyiv 2 and Lviv 1. Clicking Lviv instead would leave no hits.

If a count should predict what happens when I switch one selection, each aggregation needs the **other** selection. Here is a revised query using synthetic keyword fields and a simplified title search.

```http
POST jobs/_search
{
  "query": { "match_phrase": { "title": "engineer" } },
  "post_filter": {
    "bool": { "filter": [
      { "term": { "city": "Kyiv" } },
      { "term": { "schedule": "part-time" } }
    ] }
  },
  "aggs": {
    "cities": {
      "filter": { "term": { "schedule": "part-time" } },
      "aggs": { "choices": { "terms": { "field": "city" } } }
    },
    "schedules": {
      "filter": { "term": { "city": "Kyiv" } },
      "aggs": { "choices": { "terms": { "field": "schedule" } } }
    }
  }
}
```

Now the city list contains only Kyiv with one match. The schedule list shows one full-time and one part-time job. Use the fixed buckets above if the UI needs to show Lviv with a disabled zero.

The demo also allowed multiple IDs per facet. A single `terms` clause accepted any selected city, while two clauses together required a matching city **and** schedule. The counts above describe replacing a selection. Adding another choice to an existing selection is a different question.
