# Estimate monthly sponsorship revenue from DoubleClick for Publishers line items

In 2011 I couldn’t get a cost-per-day (CPD) sponsorship breakdown from the standard report. Impressions and clicks described delivery, but I needed the number of days each booking overlapped a month and its daily rate.

## Assemble the report

1. Submit a line-item report, poll the job until completion or timeout, then decompress the CSV.
2. Join each row to its line item, order and company by ID. Keep impressions and clicks alongside the booking dates, cost type, daily price and budget.
3. For CPD rows, multiply the rate by the overlap in days. A booking running from June 29 at noon to July 2 at midnight contributes 1.5 days to June and one day to July. This is a prorated estimate. Actual billing rules may count partial days differently.
4. Export XML for Excel and apply XSLT for the browser. In Visual Studio I set the XML input in the stylesheet properties and used `Alt+F5` to debug the transform. Ext JS integration was still pending.

## Corrections after checking the saved output

The June result was `29.999988425925924` days. Ending the month at 23:59:59 lost one second. Use [exclusive month boundaries](../c-dates-tips-tricks/README.md) in the same time zone for both intervals. Convert inclusive booking ends according to the source API’s precision first.

The original integer division also turned 1,250,000 micros into 1. Keep decimals through the calculation.

```csharp
decimal dailyRate = microAmount / 1_000_000m;
decimal estimate = dailyRate * (decimal)DaysInRange(monthStart, nextMonth, itemStart, itemEnd);
```

The query started a year before the first day of the previous month and included that previous month, spanning 13 months. Use a year and month as the grouping key. A month name alone can occur twice. The file cache also compared only month numbers.

## Historical implementation

The [report handler](report3.txt) with its [date calculations](report4.txt) and [DFP client helpers](report5.txt) used the retired `Google.Api.Ads.Dfp.v201104` SOAP client. They preserve the original arithmetic for comparison. I omitted the account configuration and customer rows. The [stylesheet](report7.txt) used external chart URLs that included report values. Keep private data out of those requests.
