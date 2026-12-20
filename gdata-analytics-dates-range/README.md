# Grouping a Google Analytics GData report by date

The date range selects the reporting period. A time dimension splits the results within that period. In the old Analytics API this saved a separate request for every month.

- `ga:date` produced a row per calendar date for each combination of the other dimensions.
- `ga:month` grouped by month number. Include `ga:year` too if the range covers more than one year, or January from different years can end up in one group.

![Date dimensions in the historical Google Analytics Data Feed Query Explorer](11.png)

The GData explorer has been retired. A single report can still have multiple [pages of results](../zend-gdata-analytics-get-next-results-set/README.md).
