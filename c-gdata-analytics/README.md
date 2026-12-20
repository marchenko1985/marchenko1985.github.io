# Calculate six months of browser version shares in C#

I used the retired Google Analytics GData feed to compare major versions of Firefox, Opera, Chrome and Internet Explorer. For each complete month, sum page views by browser and major version, then keep shares strictly above 3% before rounding. The denominator includes only those four browsers with usable versions. The resulting `slice.pageViews` holds a rounded percentage.

This revision follows all result pages and moves the whole date across year boundaries. The feed included both endpoints, so January ends on January 31. The original exclusion of versions beginning with `99` would also discard legitimate releases.

```csharp
public class slice {
    public slice(string Browser, int BrowserVersion, double PageViews) {
        browser = Browser;
        browserVersion = BrowserVersion;
        pageViews = PageViews;
    }
    public string browser;
    public int browserVersion;
    public double pageViews;
}

public List<List<slice>> getAnalyticsData()
{
    List<List<slice>> slices = new List<List<slice>>();

    string login = "<LOGIN>";
    string password = "<PASSWORD>";
    string siteId = "ga:<PROFILE_ID>";

    AnalyticsService service = new AnalyticsService("mac_test_3");
    service.setUserCredentials(login, password);

    DateTime today = DateTime.Today;
    DateTime thisMonth = new DateTime(today.Year, today.Month, 1);
    for (int i = 0; i < 6; i++)
    {
        DateTime start = thisMonth.AddMonths(i - 6);
        string start_date = start.ToString("yyyy-MM-dd");
        string end_date = start.AddMonths(1).AddDays(-1).ToString("yyyy-MM-dd");

        string queryUri = "https://www.google.com/analytics/feeds/data" +
                        "?start-date=" + start_date +
                        "&end-date=" + end_date +
                        "&dimensions=ga:browser,ga:browserVersion" +
                        "&metrics=ga:pageviews" +
                        "&sort=-ga:pageviews" +
            //"&max-results=20" +
                        "&filters=ga:browser%3D%3DFirefox,ga:browser%3D%3DOpera,ga:browser%3D%3DChrome,ga:browser%3D%3DInternet%20Explorer" +
                        "&ids=" + siteId;

        List<slice> list = new List<slice>();

        while (queryUri != null)
        {
            DataFeed dataFeed = service.Query(new DataQuery(queryUri));
            queryUri = dataFeed.NextChunk;
            foreach (AtomEntry item in dataFeed.Entries)
            {
                string browser = ((DataEntry)item).Dimensions[0].Value;
                string browserVersion = ((DataEntry)item).Dimensions[1].Value;
                string pageViews = ((DataEntry)item).Metrics[0].Value;

                int bv;
                if (!int.TryParse(browserVersion.Split('.')[0], out bv) || bv <= 0) continue;
                double pv = double.Parse(pageViews);

                list.Add(new slice(browser, bv, pv));
            }
        }

        //group results by browser and browserVersion and sum pageViews
        var q = from x in list
                group x by new { x.browser, x.browserVersion } into g
                select new slice(g.Key.browser, g.Key.browserVersion, g.Sum(s => s.pageViews));

        double totalPageViews = q.Sum(x => x.pageViews);

        //convert pageViews to percents and filter results for min value
        var q2 = from x in q
                    where totalPageViews > 0 && x.pageViews / (totalPageViews / 100) > 3
                    select new slice(x.browser, x.browserVersion, Math.Round(x.pageViews / (totalPageViews / 100)));

        slices.Add(q2.ToList());
    }

    return slices;
}
```
