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
