# Would Elasticsearch or Vertex AI find tickets that pgvector missed?

I expected a managed RAG service to have an advantage over a cosine search in PostgreSQL. When the results looked almost identical, I tried combining keyword and vector search in Elasticsearch and reranking the results. That helped one question and hurt another.

For a small ticket archive already in Postgres, I'd start with pgvector. The strongest reason I found to choose Vertex AI RAG Engine was how much of the import pipeline it could take over. We measured which tickets came back. We didn't grade answers generated from those tickets.

## The unit of search was a ticket

In May 2026 we exported 1,666 Jira tickets, rendered each description from Atlassian Document Format to Markdown and kept a stable source ID per ticket. Splitting at 2,000 characters with 400 characters of overlap produced 2,092 chunks in the local pipeline.

The first trap was asking for five results. A long ticket could occupy several slots with nearly identical text. If the question is “which issues should I read?”, those chunks only count once. We fetched extra candidates, kept the best chunk per ticket and stopped at five distinct tickets.

All three paths used the same embedding model, `text-multilingual-embedding-002` with 768 dimensions. We cached vectors for the stores we populated ourselves. Vertex managed its own indexing. We aimed for comparable chunks without assuming the managed service produced byte-identical boundaries.

## Three ways to get candidates

**PostgreSQL 16 on Cloud SQL.** The essential part of the reader was a nearest-neighbour query. Here's the shape with a bound query vector and a five-ticket target.

```sql
CREATE INDEX chunks_cosine ON chunks USING hnsw (embedding vector_cosine_ops);

SELECT source_id, chunk_index, text, embedding <=> $1::vector AS distance
FROM chunks
ORDER BY embedding <=> $1::vector
LIMIT 15;
```

The column was `vector(768)`. Smaller cosine distance comes first. Fifteen candidates gave us room to collapse duplicates, though one very long document could still exhaust that allowance. If five unique results are mandatory, check the count and widen the search when necessary.

**Vertex AI RAG Engine.** We configured the embedding model on a corpus backed by RagManagedDb, imported Markdown through Cloud Storage and queried the retrieval API. This saved writing the chunking, embedding and indexing jobs. We still had to get changes out of the source system and map results back to ticket IDs.

**Elasticsearch 8.16.** We implemented a pattern from a LangChain demo in TypeScript. Run BM25 and dense kNN in parallel, request 30 candidates from each and combine ranks by chunk ID. A chunk at rank 1 in both lists scores twice as much as one at rank 1 in only one list.

```ts
function fuse(lists: string[][]) {
  const scores = new Map<string, number>()
  for (const ids of lists) {
    ids.forEach((id, i) => {
      const contribution = 1 / (60 + i + 1)
      scores.set(id, (scores.get(id) ?? 0) + contribution)
    })
  }
  return [...scores].sort((a, b) => b[1] - a[1]).map(([id]) => id)
}
```

This simplified reciprocal rank fusion avoids comparing a BM25 score directly with a vector similarity. FlashRank then scored each question and candidate passage together. We collapsed by ticket **after** reranking so the cross-encoder could choose which passage survived. It could never recover a ticket that neither search returned.

## What the scores actually mean

We wrote 18 questions and chose expected ticket IDs by inspecting the corpus. Eight questions targeted one ticket among near duplicates. One control had no relevant ticket. We sent each question as written, without metadata filters or rewriting.

| May report | Hit at 5 | Mean recall at 5 | Mean reciprocal rank |
| --- | ---: | ---: | ---: |
| Vertex AI RAG Engine | 0.944 | 0.910 | 0.917 |
| PostgreSQL with pgvector | 0.944 | 0.898 | 0.944 |
| Elasticsearch hybrid with FlashRank | 0.944 | 0.884 | 0.944 |

A hit means any expected ticket appeared. Recall is the fraction of expected tickets found. Reciprocal rank is 1 for a correct first result, 1/2 for the first match at position two and zero for a miss. We averaged each metric over questions.

There are three reasons I'd look at the individual questions before picking a winner.

- **All three found a relevant ticket for all 17 answerable questions.** The scorer gave the empty expected set zero on every metric regardless of the response. That's the entire explanation for 17/18 hits. It tells us nothing about whether a system can decline to answer.
- **One question had seven expected tickets.** Five slots cap recall at 5/7. For that scheduled-reports question, both dense searches found four and the hybrid found five. For a broader login question with five expected tickets, Vertex found four, Postgres three and the hybrid just one. Other potentially useful tickets were outside our handpicked lists.
- **One reported figure is inconsistent.** The breakdown says the hybrid ranked the right ticket first on seven of eight near-duplicate questions. Its reported MRR of 0.944 would require a first-place hit on all 17 answerable questions. Even one second-place hit caps it at 16.5/18, or 0.917. I'd keep the original numbers for reference and rerun before relying on that tie.

## What I'd change in a repeat

I'd save each ordered list of chunk IDs, source IDs and scores before and after reranking. Then I could tell whether a miss came from candidate selection, ranking or the expected list. I'd score empty controls separately and record whether the final application actually abstained.

I'd also rerank the pgvector candidates with the same cross-encoder before adding Elasticsearch. We changed both candidate generation and reranking together in the headline comparison. That leaves a useful question open. How much of the improvement on the scheduled-reports query could we get with the database we already have?

These were short, often templated tickets. A handbook with dozens of passages per page would need a different test. Returning the right handbook with the wrong passage could score perfectly here and still leave the reader without an answer.
