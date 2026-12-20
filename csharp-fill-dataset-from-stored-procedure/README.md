# Read multiple SQL Server result sets into a DataSet

A stored procedure can return a list of nodes and a list of edges in one call, as in the [Graphviz handler](../../../2014/01/ashx-graphviz/README.md). `Fill` creates a table for each result set in order. Read them as `ds.Tables[0]` and `ds.Tables[1]`.

```csharp
protected DataSet GetData(int ID)
{
  DataSet ds = new DataSet();

  using (var conn = new SqlConnection(System.Configuration.ConfigurationManager.ConnectionStrings["Example"].ToString()))
  {
      using (var command = new SqlCommand("spTagMaster_Structure", conn))
      {
          command.CommandType = CommandType.StoredProcedure;
          command.Parameters.Add(new SqlParameter("@ID", ID));
          using (var da = new SqlDataAdapter(command))
              da.Fill(ds);
      }
  }

  return ds;
}
```

The adapter opens a closed connection for the fill and closes it afterward. If the procedure gains another SELECT, check the table indexes again.
