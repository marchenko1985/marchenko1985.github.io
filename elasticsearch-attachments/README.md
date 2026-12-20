# Search text inside attachments with the legacy Elasticsearch mapper plugin

In my [recorded demo](https://www.youtube.com/watch?v=ZDCBXX4S7uQ) the browser read a document into a data URL and sent its encoded contents to Elasticsearch. The `attachment` mapper extracted text at indexing time. A search could then return highlighted passages in `highlight.content` without sending the original file back with every hit.

The [Knockout client](demo.html.txt) uses the index `attachments` and type `document`. Keep the type used to create the mapping consistent with the indexing call. A successful upload alone doesn’t prove that text extraction worked. Search for a word inside the document that does not occur in its filename.

This 2015 setup required the [retired mapper-attachments plugin](https://github.com/elastic/elasticsearch-mapper-attachments). Current Elasticsearch uses the [attachment ingest processor](https://www.elastic.co/guide/en/elasticsearch/reference/current/attachment.html). Keep cluster administration behind an authenticated service. The local demo let the browser manage the index directly.
