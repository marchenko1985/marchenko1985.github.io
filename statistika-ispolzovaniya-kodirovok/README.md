# Unicode adoption on the web in 2010

[Google's January 2010 report](https://googleblog.blogspot.com/2010/01/unicode-nearing-50-of-web.html) put Unicode near half of the web pages it sampled. My original note said the share had already passed 50%. The linked report only supports “nearing 50%”.

![Google’s historical chart of web page character encodings](unicode.png)

What made the trend useful to me was exchanging Cyrillic text between sites. If one system sent Windows-1251 bytes and the other decoded them as UTF-8, the text arrived corrupted. Changing the declared charset alone could not convert the bytes. The receiving application needed to decode the original encoding correctly before writing UTF-8.
