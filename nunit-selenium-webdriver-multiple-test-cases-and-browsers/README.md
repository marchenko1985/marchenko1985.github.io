# Run each NUnit search case against three Selenium browsers

A generic fixture selects the driver. Two `TestCase` values select the queries. With Firefox, Internet Explorer and Chrome this produces six search cases plus one deliberate failure per fixture to exercise the report.

This is an NUnit 2.6 example with Selenium WebDriver and Support. The old setup attributes, Internet Explorer driver and Russian Google title assertion are version-specific. For a repeatable test, use a controlled page and wait for a specific result rather than sleeping for one second.

```csharp
using System;
using System.Text.RegularExpressions;
using System.Threading;
using NUnit.Framework;
using OpenQA.Selenium;
using OpenQA.Selenium.Chrome;
using OpenQA.Selenium.Firefox;
using OpenQA.Selenium.IE;

namespace Example
{
    [TestFixture(typeof(FirefoxDriver))]
    [TestFixture(typeof(InternetExplorerDriver))]
    [TestFixture(typeof(ChromeDriver))]
    public class TestWithMultipleBrowsers<TWebDriver> where TWebDriver : IWebDriver, new()
    {
        #region Setup
        private IWebDriver driver;

        [TestFixtureSetUp]
        public void CreateDriver()
        {
            if (typeof(TWebDriver).Name == "ChromeDriver")
            {
                // http://code.google.com/p/chromedriver/downloads/list
                driver = new ChromeDriver("C:\\chromedriver");
            }
            else
            {
                driver = new TWebDriver();
            }
        }

        [TearDown]
        public void TearDown()
        {
            // Take screen on failure
            if (TestContext.CurrentContext.Result.Status == TestStatus.Failed)
            {
                string fileName = Regex.Replace(TestContext.CurrentContext.Test.FullName, "[^a-z0-9\\-_]+", "_", RegexOptions.IgnoreCase);
                ((ITakesScreenshot)driver).GetScreenshot().SaveAsFile("C:\\Users\\AlexandrM\\Desktop\\" + fileName + ".png", System.Drawing.Imaging.ImageFormat.Png);
            }
        }

        [TestFixtureTearDown]
        public void FixtureTearDown()
        {
            if (driver != null) driver.Quit();
        }
        #endregion

        #region Tests
        [Test]
        [Description("This test will always fail")]
        public void FailTest()
        {
            driver.Navigate().GoToUrl("http://www.google.com/");
            Thread.Sleep(1000);
            Assert.IsTrue(driver.Title.Contains("rabota.ua"));
        }

        [Test]
        [Description("Test google search")]
        [Category("google"), Category("search")]
        [TestCase("jobsearch")]
        [TestCase("employer")]
        public void GoogleTest(string search)
        {

            driver.Navigate().GoToUrl("http://www.google.com/");
            IWebElement query = driver.FindElement(By.Name("q"));
            query.SendKeys(search + Keys.Enter);

            Thread.Sleep(1000);

            Assert.AreEqual(search + " - Поиск в Google", driver.Title);
        }
        #endregion
    }
}
```

## Inspect the results

I used the Visual Studio NUnit adapter, the NUnit GUI and the console runner.

```bat
nunit-console.exe Example.dll /result:result.xml
```

![NUnit test results, step 1](133.png)

![NUnit test results, step 2](217.png)

For a static report, save the [summary stylesheet](summary.xslt.txt) alongside the XML as `nunit.xslt` and insert the processing instruction below after the XML declaration. The source attribution for this copy was missing in my notes.

```xml
<?xml-stylesheet type="text/xsl" href="nunit.xslt"?>
```

The [interactive draft](interactive.xslt.txt) instead builds a JavaScript model for Knockout from the result XML. Check escaping before using failure messages as script data.
