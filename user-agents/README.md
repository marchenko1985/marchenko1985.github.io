# Desktop browser User-Agent samples from December 2012

I kept these as parsing fixtures. Windows XP, 7 and 8 report NT 5.1, 6.1 and 6.2 respectively. `WOW64` identifies a 32-bit process on 64-bit Windows. The Chromium example also contains `Chrome` and `Safari`, so a substring match alone can misclassify it.

These strings can be supplied by any client. Use feature detection for browser behavior.

## Windows XP

```text
Mozilla/4.0 (compatible; MSIE 8.0; Windows NT 5.1; Trident/4.0)
Mozilla/5.0 (Windows NT 5.1) AppleWebKit/537.11 (KHTML, like Gecko) Chrome/23.0.1271.97 Safari/537.11
Opera/9.80 (Windows NT 5.1) Presto/2.12.388 Version/12.12
Mozilla/5.0 (Windows NT 5.1; rv:17.0) Gecko/20100101 Firefox/17.0
```

## Windows 7

```text
Mozilla/5.0 (compatible; MSIE 9.0; Windows NT 6.1; WOW64; Trident/5.0)
Mozilla/5.0 (Windows NT 6.1; WOW64) AppleWebKit/537.11 (KHTML, like Gecko) Chrome/23.0.1271.97 Safari/537.11
Opera/9.80 (Windows NT 6.1; WOW64) Presto/2.12.388 Version/12.12
Mozilla/5.0 (Windows NT 6.1; WOW64; rv:17.0) Gecko/20100101 Firefox/17.0
```

## Windows 8

```text
Mozilla/5.0 (compatible; MSIE 10.0; Windows NT 6.2; WOW64; Trident/6.0)
Mozilla/5.0 (Windows NT 6.2; WOW64) AppleWebKit/537.11 (KHTML, like Gecko) Chrome/23.0.1271.97 Safari/537.11
Opera/9.80 (Windows NT 6.2; WOW64) Presto/2.12.388 Version/12.12
Mozilla/5.0 (Windows NT 6.2; WOW64; rv:17.0) Gecko/20100101 Firefox/17.0
```

## Ubuntu 12.10

```text
Mozilla/5.0 (X11; Ubuntu; Linux i686; rv:17.0) Gecko/20100101 Firefox/17.0
Mozilla/5.0 (X11; Linux i686) AppleWebKit/537.11 (KHTML, like Gecko) Chrome/23.0.1271.97 Safari/537.11
Mozilla/5.0 (X11; Linux i686) AppleWebKit/537.4 (KHTML, like Gecko) Ubuntu/12.10 Chromium/22.0.1229.94 Chrome/22.0.1229.94 Safari/537.4
Opera/9.80 (X11; Linux i686) Presto/2.12.388 Version/12.12
```
