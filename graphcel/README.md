# Query monthly Google Sheets columns through GraphQL

Adding March to a spreadsheet should take one new column. What would it take for a GraphQL client to ask for March without anyone changing the schema?

I found a small Python prototype called Graphcel in a 2019 backup. I don't know the exact month I wrote it. The useful part was how it handled a sheet laid out like this synthetic example.

| provider | category | service | 2019-01 | 2019-02 |
| --- | --- | --- | ---: | ---: |
| North | Storage | Backup | 12 | 18 |
| West | Compute | Build | 7 | 0 |

## Turn each monthly cell into a record

The original Flask app used pygsheets to read the worksheet. Three rows of introductory material came before the header. Here is the relevant part with the worksheet passed in.

```python
import pandas as pd

def read_sheet(worksheet):
    df = worksheet.get_as_df(has_header=False)
    df = df.iloc[3:]
    df.columns = df.iloc[0]
    df = df.iloc[1:]
    return pd.melt(df, id_vars=["provider", "category", "service"],
                   var_name="month", value_name="total")
```

The three identifiers stay together. Pandas copies them once per month, moving the column heading into `month` and the cell into `total`. Two rows become four. Adding March gives six records with exactly the same fields.

There’s a catch. A new column called “Notes” would also become a month. I'd explicitly select month columns and keep zero distinct from a blank cell.

## Query the result locally

The archived Graphene resolvers listed distinct categories, services and months. Each read the sheet again. The prototype declared a providers field without a resolver and stopped short of returning monthly totals.

This reconstruction completes that last step. Install `pandas` and `graphene` with pip. The example uses the table above and needs no Google account.

```python
import graphene as g
import pandas as pd

def monthly_rows(frame):
    months = frame.filter(regex=r"^[0-9]{4}-(0[1-9]|1[0-2])$").columns
    rows = frame.melt(id_vars=["provider", "category", "service"],
                      value_vars=list(months),
                      var_name="month", value_name="total")
    rows["total"] = pd.to_numeric(rows["total"], errors="raise")
    return rows.dropna(subset=["total"])

class Entry(g.ObjectType):
    provider = g.String()
    category = g.String()
    service = g.String()
    month = g.String()
    total = g.Float()

class Query(g.ObjectType):
    entries = g.List(Entry, month=g.String(required=True))

    def resolve_entries(root, info, month):
        rows = info.context["rows"]
        return rows.loc[rows["month"] == month].to_dict("records")

sheet = pd.DataFrame({
    "provider": ["North", "West"],
    "category": ["Storage", "Compute"],
    "service": ["Backup", "Build"],
    "2019-01": [12, 7],
    "2019-02": [18, 0],
})
schema = g.Schema(query=Query)
result = schema.execute(
    '{ entries(month: "2019-02") { service total } }',
    context_value={"rows": monthly_rows(sheet)},
)
if result.errors:
    raise RuntimeError(result.errors)
print(result.data)
```

```json
{"entries":[{"service":"Backup","total":18.0},{"service":"Build","total":0.0}]}
```

To use the original sheet layout, pass the frame just after `df = df.iloc[1:]` to `monthly_rows` and skip the original melt. Use plain text month headers in `YYYY-MM` format and numeric cells. Build the context once per request so two fields in the same query see the same sheet revision.

The filter still runs in Python. Asking for one month reads the entire worksheet. For a small shared table that's a reasonable trade. If reads become expensive, cache the reshaped table and decide how long readers can wait to see an edit.

## Starting with one Excel tab per billing period

A separate Azure billing script in the backup tackled the other end of this problem. It read all the tabs in a workbook and wrote monthly service totals to Google Sheets. I couldn't establish whether Graphcel ever read that particular sheet.

The detail worth keeping was where the month came from. The script used the usage date on each line. If a February tab includes a January adjustment, that adjustment belongs in January for a usage report. Grouping by tab name would put it in February.

Here is a reconstruction using pandas and openpyxl. It assumes the fourth row holds the headers, as in the old export, and that all prices use the same currency.

```python
import pandas as pd

def service_totals(workbook):
    tabs = pd.read_excel(workbook, sheet_name=None, header=3)
    parts = []
    for tab in tabs.values():
        tab.columns = tab.columns.str.strip().str.lower()
        parts.append(tab[["usagedate", "servicename", "price"]])

    rows = pd.concat(parts, ignore_index=True).dropna(how="all")
    if rows.isna().any().any():
        raise ValueError("Incomplete billing row")
    rows["month"] = pd.to_datetime(rows["usagedate"]).dt.strftime("%Y-%m")
    rows["price"] = pd.to_numeric(rows["price"], errors="raise")
    return (rows.groupby(["month", "servicename"], as_index=False)["price"]
                .sum()
                .rename(columns={"servicename": "service", "price": "total"}))
```

Try a January tab with a Backup charge of 12 and a February tab with two Backup entries, a January credit of −2 and a February charge of 18. The result should be January 10 and February 18. This table already has a month column, so skip the melt. The original script converted decimal points to commas before uploading. I'd keep totals numeric and let the sheet format them for its locale.
