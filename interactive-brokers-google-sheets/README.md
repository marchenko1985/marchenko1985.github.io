# Import an Interactive Brokers Flex report into Google Sheets

For dividends and trade reporting I wanted a repeatable export instead of an interactive brokerage session. I enabled Flex Web Service in IBKR settings and created a Flex Query under Performance & Reports. The saved query defines the period, columns and report sections.

## Request first, download later

1. Submit the query ID to `FlexStatementService.SendRequest` with version 3 and a Flex token. Keep the token in owner-controlled script configuration. It grants access to reports. Avoid sheet formulas, logs and screenshots containing it.
2. Check the XML Status and retain `ReferenceCode`. The report is generated asynchronously. Request `FlexStatementService.GetStatement` using the reference code on the approved IBKR service host. The first attempt waited two seconds. If the report is still being generated, retry with bounded delays.
3. Parse `FlexStatements → FlexStatement` and select the intended section by name. The original custom function took the first section only. I used separate queries when I needed several sections.

This Apps Script helper converts a section into rows. Using attribute names keeps columns aligned even when a row lacks a field or changes attribute order.

```javascript
function sectionRows(section, columns) {
  return [columns, ...section.getChildren().map(row =>
    columns.map(name => row.getAttribute(name)?.getValue() ?? '')
  )]
}
```

The old `IBKRFLEXQUERY` function optionally cached output for six hours. A shared document cache can leak data across users. For private statements prefer a scheduled owner-run import into a restricted sheet. Keep identifiers as text and check the report currency and dates before calculating returns.
