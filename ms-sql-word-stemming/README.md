# Find inflected words in SQL Server full-text search

Use `FORMSOF(INFLECTIONAL, ...)` on a full-text indexed column to request forms of one term. `FREETEXT` can also expand terms through a thesaurus. The exclusions below make matches beyond the literal spelling easier to inspect.

The first exclusion checks a substring, while `NOT CONTAINS` excludes a token. Russian uses LCID 1049. Use a Unicode literal for `киева`.

```sql
SELECT TOP 5 Name FROM Vacancy WHERE CONTAINS(Name, 'FORMSOF(INFLECTIONAL,programmers)') AND Name NOT LIKE '%programmers%'
SELECT TOP 5 Name FROM Vacancy WHERE FREETEXT(Name, 'programmers') AND NOT CONTAINS(Name, 'programmers')

-- For Russian language add LANGUAGE 1049
SELECT TOP 5 Name FROM Vacancy WHERE FREETEXT(Name, N'киева', LANGUAGE 1049) AND NOT CONTAINS(Name, N'киева', LANGUAGE 1049)
```

Full-text reference at http://msdn.microsoft.com/en-us/library/ms176078.aspx

Language codes: http://msdn.microsoft.com/en-us/library/ms190303.aspx
