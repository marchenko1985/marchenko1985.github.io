# MySQL REPLACE INTO with an existing key

MySQL inserts a row if the key is new. On a primary or unique key conflict, `REPLACE` removes the conflicting row or rows and inserts the new one. Omitted columns get their defaults. Use `INSERT ... ON DUPLICATE KEY UPDATE` when you need to preserve existing values.

```sql
REPLACE INTO `transcripts`
SET `ensembl_transcript_id` = 'ENSORGT00000000001',
`transcript_chrom_start` = 12345,
`transcript_chrom_end` = 12678;
```


Here `ensembl_transcript_id` needs a primary or unique index for a repeated ID to trigger replacement. Without one, the same statement can add a second row.
