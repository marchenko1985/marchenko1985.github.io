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
