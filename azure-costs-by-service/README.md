# Which Azure services cost us money last month?

I wanted one report across subscriptions and a way to explain each total. If one subscription suddenly costs twice as much, the next question is whether the difference came from compute, storage or another service. Keep the service rows even if the first report only shows totals.

My April 2022 script listed subscriptions and posted a Cost Management query to each one. It used TheLastMonth, no daily breakdown and a sum of PreTaxCost grouped by ServiceName. That lets Azure do the aggregation. There is no need to download a month's worth of individual usage records.

## Two ways to get a plausible but wrong total

I used the subscription display name to sum the results. Two subscriptions called test would each show the cost of both. I also assumed the first two columns were cost and service. The API returns a column description alongside each page of positional rows, so the response already tells us which value goes where.

This reconstruction groups by subscription ID and currency, reads the column names on each page and follows the returned nextLink. The old API called the query type Usage. The [Cost Management query reference](https://learn.microsoft.com/en-us/rest/api/cost-management/query/usage?view=rest-cost-management-2025-03-01) also calls it ActualCost.

## Run the report

Use PowerShell 7.4 or later with Azure CLI signed in to the intended tenant in Azure public cloud. Check the enabled subscriptions with `az account list -o table` first. The identity needs cost read access at each scope. Run the following in one session.

```powershell
function Read-CostPage($subscription, $page) {
    $columns = @{}
    $i = 0
    foreach ($column in $page.properties.columns) {
        $columns[$column.name] = $i++
    }
    foreach ($name in 'PreTaxCost','ServiceName','Currency') {
        if (!$columns.ContainsKey($name)) { throw "Missing column $name" }
    }
    foreach ($row in $page.properties.rows) {
        [pscustomobject]@{
            SubscriptionId = $subscription.id
            Subscription   = $subscription.name
            Service        = $row[$columns.ServiceName]
            Currency       = $row[$columns.Currency]
            Cost           = [decimal]$row[$columns.PreTaxCost]
        }
    }
}

$body = @{
    type = 'ActualCost'
    timeframe = 'TheLastMonth'
    dataset = @{
        granularity = 'None'
        aggregation = @{ totalCost = @{ name = 'PreTaxCost'; function = 'Sum' } }
        grouping = @(@{ type = 'Dimension'; name = 'ServiceName' })
    }
} | ConvertTo-Json -Depth 8 -Compress

$subscriptions = az account list --query "[?state=='Enabled'].{id:id,name:name}" -o json
if ($LASTEXITCODE) { throw 'Cannot list subscriptions' }
$items = foreach ($sub in ($subscriptions | ConvertFrom-Json)) {
    $scope = "https://management.azure.com/subscriptions/$($sub.id)"
    $url = "$scope/providers/Microsoft.CostManagement/query?api-version=2025-03-01"
    while ($url) {
        $json = az rest --method post --subscription $sub.id --url $url --body $body -o json
        if ($LASTEXITCODE) { throw "Query failed for $($sub.id)" }
        $page = $json | ConvertFrom-Json
        if (!$page.properties) { throw "Missing cost data for $($sub.id)" }
        Read-CostPage $sub $page
        $url = $page.properties.nextLink
    }
}

# $items contains the service breakdown.
$items | Group-Object SubscriptionId, Currency | ForEach-Object {
    $total = [decimal]0
    foreach ($item in $_.Group) { $total += $item.Cost }
    [pscustomobject]@{
        SubscriptionId = $_.Group[0].SubscriptionId
        Currency = $_.Group[0].Currency
        Total = $total
    }
}
```

To inspect one subscription, replace the example ID and sort its services within each currency.

```powershell
$items | Where-Object SubscriptionId -eq 'a' |
    Sort-Object Currency, @{ Expression = 'Cost'; Descending = $true }
```

I tested the reporting logic with simulated CLI responses. Two subscriptions shared a display name. Subscription a returned USD 1.50 and EUR 4 on its first page, then USD 2 with the columns rearranged on its second page. Subscription b returned USD 9.

| Subscription ID | Currency | Total |
| --- | --- | ---: |
| a | EUR | 4.00 |
| a | USD | 3.50 |
| b | USD | 9.00 |

If an expected subscription is absent, check tenant selection, permissions and whether any rows came back. An empty result is different from a row showing zero. The script stops on a failed CLI request. Check the failure before relying on a partial report.

This is a prior calendar month view of pre-tax actual cost. A billing period can have different boundaries. For month-to-month comparisons involving reservations, decide whether to use amortized cost before comparing purchases with recurring usage.
