# Ranking misspelled Ukrainian searches with pg_trgm

A search for `потрфель` should still find `портфель`. I also wanted a title match to count more than a passing mention in a transcript. That's a different question from [finding related tickets with embeddings](../../../2026/05/rag-retrieval/README.md). Here I know roughly which letters I'm looking for.

The experiment weighted title, description and transcript 5, 3 and 1. It tried both a multicolumn GIN index and a single index over concatenated text. Here's a small reconstruction with invented rows. Run it in a UTF-8 database with a locale that recognizes Cyrillic letters.

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE TEMP TABLE records (
  id int, title text, description text, transcript text
);
INSERT INTO records VALUES
  (1, 'Портфель', '', ''),
  (2, 'Інвестиції', 'Як скласти портфель', ''),
  (3, 'Вступ', '', 'Сьогодні ми поговоримо про портфель'),
  (4, 'Кава', '', 'Ранкова кава');

CREATE INDEX records_words ON records USING gin
  (title gin_trgm_ops, description gin_trgm_ops, transcript gin_trgm_ops);

BEGIN;
SET LOCAL pg_trgm.word_similarity_threshold = 0.3;
WITH q AS (SELECT 'потрфель'::text AS term)
SELECT id, round((
  5 * word_similarity(term, title) +
  3 * word_similarity(term, description) +
      word_similarity(term, transcript)
)::numeric, 3) AS score
FROM records CROSS JOIN q
WHERE term <% title OR term <% description OR term <% transcript
ORDER BY score DESC, id;
COMMIT;
```

The first version used `similarity` on each entire field. Try adding another paragraph to the transcript. The same word now competes with a lot more unrelated trigrams. In this version `word_similarity` looks for the best matching stretch within each field. Put the query first. The threshold here is for the example, so tune it against real misspellings and near misses.

The operator in WHERE gives PostgreSQL an indexable candidate test. The weighted expression still needs to be computed and sorted for the candidates. On four rows a sequential scan is reasonable. Check with EXPLAIN ANALYZE on representative data before keeping either index. A concatenated expression index needs the matching expression in the predicate and loses information about which field matched. If fields can be null, coalesce their scores to zero.

This test handles spelling. It doesn't establish that Ukrainian stemming works. The separate dictionary experiments would need their own checks with inflected forms.

On PostgreSQL 17 with C.UTF-8 the example returned IDs 1, 2 and 3 with scores 1.923, 1.154 and 0.385 respectively. The coffee row was excluded.
