# Putting SQL on top of your own storage with Apache Calcite

[Watch the original CSV demo on YouTube](https://youtu.be/vyEJsjIJuq0)

Suppose I can list my movies and read their genres. How much code do I have to write before someone can join those two lists, group the result and sort by the count?

With Apache Calcite I only had to describe the columns and supply rows. I tried this twice. In [the 2021 demo](https://github.com/marchenko1985/apache-calcite-csv-demo) I wrote the CSV reader. When I came back to it in May 2026 I could skip even that. The earlier version is still the one I'd open to see how to plug in a new storage layer.

## Follow a query through the first demo

The original HTTP sample sent raw SQL to Spring Boot.

```sh
curl -H 'Content-Type: text/plain' --data 'select * from movies where id = 2' http://localhost:8080/query
```

The service opened a JDBC connection with `jdbc:calcite:model=inline:` followed by [model.json](https://github.com/marchenko1985/apache-calcite-csv-demo/blob/main/src/main/resources/model.json). The model named DEMO as the default schema and pointed to our Java factory.

The interesting part fits in [four classes](https://github.com/marchenko1985/apache-calcite-csv-demo/tree/main/src/main/java/ua/net/marchenko/csv/calcite).

1. `CsvSchemaFactory` located the directory of resources.
2. `CsvSchema.getTableMap()` registered one table per file. Uppercasing names let Calcite resolve the unquoted identifier `movies` to `MOVIES`.
3. `CsvTable.getRowType()` paired the header names with types inferred from the first data row. Calcite could now resolve `id` and check the comparison before reading the result.
4. `CsvTable.scan()` returned an enumerable. Each `CsvEnumerator` opened the file, skipped the header and advanced one row at a time. It had no idea anyone had asked for movie 2. Calcite applied the predicate.

That last detail makes a useful test. Change the predicate or add a join. If all the inputs are already tables, the reader can stay exactly as it is.

The old reader splits lines on commas and treats digit strings as longs. A quoted movie title containing a comma breaks it. A column starting with a numeric value and later containing text can also disagree with its declared type. I'd keep the adapter interface and replace both guesses with a CSV parser and explicit column types.

## Replace just one table

[Demo.java](Demo.java) is a smaller reconstruction with a new test. First read two CSV files using the built-in file adapter. Then keep the movie associations on disk and provide genres from Java. Both runs execute this query.

```sql
SELECT g.name, COUNT(*) AS total
FROM movie_genres mg JOIN genres g ON g.id = mg.genre_id
GROUP BY g.name ORDER BY total DESC, g.name
```

Save this as `pom.xml` beside the Java file. I used JDK 21 and Maven.

```xml
<project>
  <modelVersion>4.0.0</modelVersion>
  <groupId>example</groupId>
  <artifactId>demo</artifactId>
  <version>1</version>
  <dependencies>
    <dependency>
      <groupId>org.apache.calcite</groupId>
      <artifactId>calcite-file</artifactId>
      <version>1.41.0</version>
    </dependency>
  </dependencies>
</project>
```

Start in an empty directory with those two files. The second directory deliberately has no genres file.

```sh
mkdir -p data mixed
printf 'id:int,name:string\n1,Drama\n2,Comedy\n' > data/genres.csv
printf 'movie_id:int,genre_id:int\n10,1\n11,1\n11,2\n' > data/movie_genres.csv
cp data/movie_genres.csv mixed/
mvn dependency:build-classpath -Dmdep.outputFile=cp
java -cp "$(cat cp)" Demo.java
java -cp "$(cat cp)" Demo.java mixed
```

Both runs printed the same counts. Movie 11 contributes to both groups.

```text
Drama 2
Comedy 1
```

The connection uses `jdbc:calcite:lex=JAVA;caseSensitive=false`. We register a real directory with `FileSchemaFactory`, make that schema the default and in the second run call `data.add("genres", new Genres())`. Here's the entire replacement table.

```java
static class Genres extends AbstractTable implements ScannableTable {
    public RelDataType getRowType(RelDataTypeFactory types) {
        return types.builder()
            .add("id", SqlTypeName.INTEGER)
            .add("name", SqlTypeName.VARCHAR)
            .build();
    }

    public Enumerable<Object[]> scan(DataContext context) {
        return Linq4j.asEnumerable(List.of(
            new Object[] {1, "Drama"},
            new Object[] {2, "Comedy"}));
    }
}
```

Each array has to match the declared column order and Java types. If I were adapting a remote service, I'd fetch pages lazily as the enumerator advances and release resources on close. A query returning two groups could still read every page. For a service with server-side filtering I'd try `FilterableTable` and remove only the predicates the service actually enforced from the list Calcite passes in. Calcite evaluates the remaining filters.

## How does a caller discover the joins?

The May application exposed a CLI, `GET /api/catalog` and `POST /api/query`. The latter took JSON such as `{"sql":"SELECT * FROM metadata.relations"}` and returned column descriptions and rows. I particularly liked making discovery available over the same SQL interface.

```sql
SELECT * FROM metadata.tables;
SELECT * FROM metadata.columns WHERE table_name = 'movies';
SELECT * FROM metadata.relations;
```

A second schema used `ReflectiveSchema` to expose arrays on a Java object as tables. We declared the relationships in YAML because the files themselves never said which columns were foreign keys. That gives a caller enough information to construct a join without guessing from the names. It doesn't enforce referential integrity.

Google Sheets was a proposed next adapter. The experiment verified local files and the Java example above. It left the cost and consistency of scanning a changing remote sheet open.

[Going in the other direction with a LINQ provider](../linq-provider/README.md) shows what happens when we take a language expression and have to produce SQL ourselves.
