# Who rated the same movies as me? Trying SQL Server 2017 Graph

Back when we used SQL Server 2005, I showed teammates how far we could take its XML support. We could even use it to fill in email templates for customers. SQL Server 2016 brought JSON functions. A year later I had another excuse to see what we could do inside the database. SQL Server 2017 could store a graph and match paths through it.

I used [MovieLens 100K](https://grouplens.org/datasets/movielens/100k/). Finding the movies I rated was easy enough. The interesting question was how to get from me to another viewer through a movie we both rated, keeping both scores along the way.

## Put the score on the arrow

A viewer can give two movies different scores. Two viewers can give the same movie different scores. So the score belongs to the relationship between a viewer and a movie.

Here is a small reconstruction with invented ratings. Run the blocks in order in an empty SQL Server 2017 or later database.

```sql
CREATE TABLE dbo.Viewer (viewer_id int PRIMARY KEY) AS NODE;
CREATE TABLE dbo.Movie (movie_id int PRIMARY KEY, title nvarchar(100)) AS NODE;
CREATE TABLE dbo.Genre (name nvarchar(50) PRIMARY KEY) AS NODE;
CREATE TABLE dbo.Rated (score int CHECK (score BETWEEN 1 AND 5)) AS EDGE;
CREATE TABLE dbo.BelongsTo AS EDGE;

INSERT dbo.Viewer (viewer_id) VALUES (1), (2), (3);
INSERT dbo.Movie (movie_id, title) VALUES (10, 'Alien'), (20, 'Contact');
INSERT dbo.Genre (name) VALUES ('Sci-Fi'), ('Horror');

INSERT dbo.Rated ($from_id, $to_id, score)
SELECT v.$node_id, m.$node_id, r.score
FROM (VALUES (1, 10, 5), (1, 20, 4),
             (2, 10, 5), (2, 20, 3),
             (3, 10, 5)) AS r(viewer_id, movie_id, score)
JOIN dbo.Viewer AS v ON v.viewer_id = r.viewer_id
JOIN dbo.Movie AS m ON m.movie_id = r.movie_id;

INSERT dbo.BelongsTo ($from_id, $to_id)
SELECT m.$node_id, g.$node_id
FROM dbo.Movie AS m CROSS JOIN dbo.Genre AS g
WHERE g.name = 'Sci-Fi' OR m.movie_id = 10;
```

The IDs in the input are ordinary keys. The joins translate them into the graph identifiers SQL Server generates for each node. Those identifiers go into the two ends of an edge.

In the full import I loaded viewers from `u.user` and movies from `u.item`. Each tab-separated row of `u.data` supplied a viewer ID, movie ID, rating and Unix timestamp. The genre data took an extra step. Each movie had a flag per genre in `u.item`. I used the genre numbers in `u.genre` to turn each set flag into one edge. That is why Alien can belong to two genres without duplicating the movie.

## Follow two arrows

Which science fiction films did viewer 1 give five stars?

```sql
SELECT m.title
FROM dbo.Viewer AS v, dbo.Rated AS r, dbo.Movie AS m,
     dbo.BelongsTo AS b, dbo.Genre AS g
WHERE MATCH(v-(r)->m-(b)->g)
  AND v.viewer_id = 1 AND r.score = 5 AND g.name = 'Sci-Fi';
```

That returns Alien once. Remove the genre filter and you get two rows for Alien, one per matching path. That matters if you later count ratings.

## Turn around at the movie

For the second question, both arrows point **into** the same movie. Read the right half backwards to find the other viewer. Giving the rating table two aliases keeps both scores available for comparison.

```sql
SELECT other.viewer_id,
       COUNT(*) AS shared_movies,
       SUM(ABS(mine.score - theirs.score)) AS total_gap,
       AVG(ABS(mine.score - theirs.score) * 1.0) AS mean_gap
FROM dbo.Viewer AS me, dbo.Rated AS mine, dbo.Movie AS m,
     dbo.Rated AS theirs, dbo.Viewer AS other
WHERE MATCH(me-(mine)->m<-(theirs)-other)
  AND me.viewer_id = 1 AND other.viewer_id <> me.viewer_id
GROUP BY other.viewer_id
ORDER BY total_gap, other.viewer_id;
```

| Other viewer | Shared movies | Total gap | Mean gap |
| --- | ---: | ---: | ---: |
| 3 | 1 | 0 | 0 |
| 2 | 2 | 1 | 0.5 |

My original query ranked viewers by the sum of absolute differences. Viewer 3 wins by agreeing on Alien and never rating Contact. Viewer 2 agreed on Alien too, then lost a point for rating one more film.

If I were using this to suggest films, I would first require some overlap. Try adding `HAVING COUNT(*) >= 2` after `GROUP BY` and ordering by `mean_gap`. Only viewer 2 qualifies. This assumes one rating per viewer and movie. With a history of rating changes, pick one version per pair before creating the edges or the two sides will multiply the matches.

The part I wanted to show teammates fits on one line. Change `v-(r)->m-(b)->g` to `me-(mine)->m<-(theirs)-other` and the question changes from “What kind of film did I like?” to “Who else rated it?” The rest is familiar SQL. I didn't benchmark this against ordinary joins.
