import java.nio.file.Path;
import java.sql.DriverManager;
import java.util.List;
import java.util.Map;
import org.apache.calcite.DataContext;
import org.apache.calcite.adapter.file.FileSchemaFactory;
import org.apache.calcite.jdbc.CalciteConnection;
import org.apache.calcite.linq4j.Enumerable;
import org.apache.calcite.linq4j.Linq4j;
import org.apache.calcite.rel.type.RelDataType;
import org.apache.calcite.rel.type.RelDataTypeFactory;
import org.apache.calcite.schema.ScannableTable;
import org.apache.calcite.schema.impl.AbstractTable;
import org.apache.calcite.sql.type.SqlTypeName;

public class Demo {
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

    public static void main(String[] args) throws Exception {
        try (var jdbc = DriverManager.getConnection("jdbc:calcite:lex=JAVA;caseSensitive=false")) {
            var db = jdbc.unwrap(CalciteConnection.class);
            var root = db.getRootSchema();
            var schema = FileSchemaFactory.INSTANCE.create(root, "data",
                Map.of("directory", Path.of(args.length == 0 ? "data" : "mixed").toAbsolutePath().toString()));
            var data = root.add("data", schema);
            db.setSchema("data");
            if (args.length > 0) data.add("genres", new Genres());

            var sql = """
                SELECT g.name, COUNT(*) AS total
                FROM movie_genres mg JOIN genres g ON g.id = mg.genre_id
                GROUP BY g.name ORDER BY total DESC, g.name
                """;
            try (var stmt = jdbc.createStatement(); var rows = stmt.executeQuery(sql)) {
                while (rows.next()) {
                    System.out.println(rows.getString(1) + " " + rows.getLong(2));
                }
            }
        }
    }
}
