# How many of the next 20 jobs should come from each city?

Imagine I applied for six database jobs in Kyiv and four support jobs in Lviv. Which jobs should go into my next email?

I found an interesting answer in two SQL Server procedures from the same period as my [other recommendation experiments](/recommendation-experiments/). One procedure prepared a quota for each combination of job category and city. The other filled those slots with popular vacancies I hadn't seen or applied for.

A single list sorted by popularity could easily give all 20 slots to one category. With quotas, even the fourth most popular support job in Kyiv might get a place. Yet I never applied for a support job in Kyiv.

## How an unseen combination gets five slots

The preparation step grouped related job titles using a synonym dictionary. It counted applications by title group and by city separately, keeping up to three of each in the path I traced. The SQL used `ROW_NUMBER() < 4`, despite a comment saying “top 4”.

First distribute 20 slots across the two title groups. Database gets 12 and support gets 8. Now apply the same 60/40 city split to each row.

| Title group | Kyiv | Lviv | Total |
|---|---:|---:|---:|
| Database | 7 | 5 | 12 |
| Support | 5 | 3 | 8 |
| Total | 12 | 8 | 20 |

Here is a reconstruction for one recipient. Each input row represents a count of past applications. The cross join is the important line. It combines independently learned preferences.

```sql
WITH history(job_group, city, n) AS (
    SELECT 'Database', 'Kyiv', 6
    UNION ALL SELECT 'Support', 'Lviv', 4
),
jobs AS (
    SELECT job_group, SUM(n) AS n FROM history GROUP BY job_group
),
cities AS (
    SELECT city, SUM(n) AS n FROM history GROUP BY city
),
slots AS (
    SELECT job_group,
           CAST(ROUND(20.0 * n / SUM(n) OVER (), 0) AS INT) AS quota
    FROM jobs
),
shares AS (
    SELECT city, 1.0 * n / SUM(n) OVER () AS share FROM cities
)
SELECT job_group, city, CAST(ROUND(quota * share, 0) AS INT) AS wanted
FROM slots CROSS JOIN shares
ORDER BY job_group, city;
```

Half the email now comes from combinations absent from the history. That can be useful if I'm open to either job in either city. It can be a bad guess if I'm only willing to relocate for a database job. To preserve that distinction, count applications per `(job_group, city)` pair and allocate the 20 slots directly from those counts.

The example rounds cleanly. Three equally frequent categories would get seven slots each. The procedures reconciled rounding differences at both levels, adding a shortfall to the first group or subtracting excess from the last. For a new implementation I'd take the floor of every allocation and distribute the remaining slots by descending fractional remainder, breaking ties by a stable ID.

## Fill the slots after exclusions

The second procedure visited categories in preference order, then cities within each category. It skipped vacancies already applied for or viewed. Within a group it ranked by response count descending and vacancy ID ascending. The preparation step counted responses within groups of applicants with matching preferences, so the popularity signal depended on the audience too.

The order matters. If the top two jobs were already viewed, removing them after taking seven would leave only five. Filter first. Here is a reduced query for one recipient, assuming one candidate row per job and group.

```sql
WITH eligible AS (
    SELECT c.*,
           ROW_NUMBER() OVER (
               PARTITION BY c.job_group, c.city
               ORDER BY c.responses DESC, c.job_id
           ) AS position
    FROM candidates AS c
    WHERE NOT EXISTS (
        SELECT 1 FROM excluded AS e WHERE e.job_id = c.job_id
    )
)
SELECT e.job_id, e.job_group, e.city
FROM eligible AS e
JOIN quotas AS q ON q.job_group = e.job_group AND q.city = e.city
WHERE e.position <= q.wanted
ORDER BY q.priority, e.position;
```

Here `excluded` is the union of the recipient's views and applications. If a vacancy can qualify for two groups, also track the IDs already selected as you fill each group.

## Where the missing slots went

The archived cursor asked each group for its quota plus the previous shortfall. After fetching rows it calculated the next shortfall from the current group's **original quota**. That loses unfilled slots when two groups in a row are short.

| Group | Quota | Eligible jobs | Original selection | Carrying the full shortfall |
|---|---:|---:|---:|---:|
| Database, Kyiv | 7 | 4 | 4 | 4 |
| Database, Lviv | 5 | 5 | 5 | 5 |
| Support, Kyiv | 5 | 12 | 5 | 8 |
| Support, Lviv | 3 | 3 | 3 | 3 |
| Total | 20 | 24 | 17 | 20 |

The second group was asked for eight, supplied five and met its own quota. That reset the original shortfall to zero. Here is the difference in executable form.

```python
def allocate(groups, carry_all):
    missing = 0
    selected = []
    for quota, available in groups:
        requested = quota + missing
        taken = min(requested, available)
        selected.append(taken)
        basis = requested if carry_all else quota
        missing = max(0, basis - taken)
    return selected

groups = [(7, 4), (5, 5), (5, 12), (3, 3)]
assert allocate(groups, False) == [4, 5, 5, 3]
assert allocate(groups, True) == [4, 5, 8, 3]
```

Even the second version only moves forward. If the last group is empty, we need another pass to reuse earlier candidates. And in this example filling every slot gives eight places to support jobs in Kyiv, a combination the recipient never chose. I'd measure how often people apply to those extra jobs before deciding that a full email is better.

These are synthetic examples. The archive preserved the selection logic but no comparison of the resulting emails or application rates.
