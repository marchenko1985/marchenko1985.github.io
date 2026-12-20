# Review Application Insights ingestion sampling before setting one percent

The original script set `SamplingPercentage` to 1 on every Application Insights component in the current Azure context. I would first check the selected subscription and list affected resources.

```powershell
Get-AzContext
Get-AzApplicationInsights | Select-Object Name, ResourceGroupName, SamplingPercentage
```

A value of 1 means retain roughly one percent of eligible telemetry. It can hide rare failures. Check SDK-side sampling and telemetry types before interpreting the result. In the historical Az module I loaded one `Microsoft.Insights/Components` resource with `Get-AzResource`, changed `$resource.Properties.SamplingPercentage` and saved with `Set-AzResource`. Preserve the old value and read it back after a change. Treat a missing value separately from an explicit setting.
