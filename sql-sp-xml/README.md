# Pass a nested order and phone list to a SQL Server stored procedure as XML

For a flat list I could pass delimited values. An order also had a manager and repeated phone numbers. I serialized the object once, passed an XML parameter and let the procedure extract scalar values and rows. I tested the approach on SQL Server versions from 2005 through 2016.

## Read values and collections

```sql
SELECT @Order.value('(/Order/OrderID/text())[1]', 'int') AS OrderID,
       @Order.value('(/Order/Manager/ManagerID/text())[1]', 'int') AS ManagerID;

SELECT P.Phone.value('(text())[1]', 'nvarchar(20)') AS Phone
FROM @Order.nodes('//Phone') AS P(Phone);
```

`[1]` makes the scalar expression a singleton. `nodes` creates one row per matching element. The broad `//Phone` path includes phones anywhere in the order. Use a more specific path if other entities can have phone numbers too.

The [simple procedure](simple.sql.txt) also inserts the numbers into a table variable. The [larger procedure](complex.sql.txt) handles more of the order structure. Both replace their example procedures. Use a scratch database.

## Call from C#

The [client](client.cs.txt) serializes the order and fills a DataSet. The [generic wrapper](wrapper.cs.txt) assumes the parameter name is `@` plus the type name. That convention gave me these calls.

```csharp
var dataSet1 = StoredProcedure.XmlSampleSimple(order);
var dataSet2 = StoredProcedure.XmlSampleComplex(order);
```

For the reverse direction see [reading hierarchical SQL data with XmlSerializer](../../05/sql-xml-csharp/README.md).
