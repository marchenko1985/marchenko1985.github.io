# Compare Russian analyzers on four Azure Search job titles

I searched for `киеве` and expected to match both `Киеве` and `Киев`, two forms of Kyiv. These results came from the `2015-02-28-Preview` API. I reused the same documents and changed the analyzer on the searchable `Position` field.

| ID | Job title | Meaning |
|---|---|---|
| 1 | Менеджер по продажам в Киеве | Sales manager in Kyiv |
| 2 | 1-С Программист Киев | 1C programmer, Kyiv |
| 3 | 1-С Программист во Львове | 1C programmer in Lviv |
| 4 | Acme ищет менеджера по продажам | Acme is looking for a sales manager |

| Analyzer | Matching IDs | Recorded scores |
|---|---|---|
| Default | 1 | 0.74075186 |
| `ru.lucene` | 1 | 0.8465736 |
| `ru.microsoft` | 1, 2 | 0.30007723 each |

Only `ru.microsoft` returned both expected rows in this run. The scores belong to different indexes, so I compared the result sets. For a repeat test, put the same value in separate `PositionRaw`, `PositionLucene` and `PositionMicrosoft` fields and search each independently.

In Windows PowerShell I needed nested JSON and UTF-8 bytes so that the Cyrillic text survived upload.

```powershell
$json = $documents | ConvertTo-Json -Depth 10
$body = [System.Text.Encoding]::UTF8.GetBytes($json)
```

I also tried to use the analyzed field in a suggester. The preview service returned `Field 'Position' in suggester 'sg' uses a custom analyzer, suggesters are not currently supported with custom analyzers.` Check the current analyzer restrictions separately.
