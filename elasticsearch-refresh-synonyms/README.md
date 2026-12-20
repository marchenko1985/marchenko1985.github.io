# Reload a file-backed Elasticsearch synonym filter

The 2018 index used a filter named `synonym`. I updated `synonyms.txt` relative to the configuration directory on each relevant node. Changing static analysis settings required closing the index.

```http
POST /my_index/_close
PUT /my_index/_settings
{ "index.analysis.filter.synonym.synonyms_path": "synonyms.txt" }
POST /my_index/_open
```

Closing interrupts reads and writes. For an updateable search-time filter check whether your version supports `_reload_search_analyzers`. Test with [the Analyze API](../elasticsearch-analyze-text/README.md). Index-time synonyms stored in old documents require reindexing.
