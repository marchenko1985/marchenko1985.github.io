# What broke when I stripped whitespace in an IIS response filter

I attached a `Stream` wrapper to `Response.Filter` for `text/html`. The [original module](HtmlMinifierModule.cs) scanned bytes after `>` and suppressed whitespace before the next tag. I saw up to 20% smaller HTML on some pages. At roughly 2,000 users online I noticed no CPU change, but I did not measure CPU overhead or compressed transfer size separately.

Two small cases explain why I wouldn’t reuse that loop unchanged.

- `<span>one</span> <span>two</span>` needs the space. Removing it joins the words. Preformatted text and scripts introduce more exceptions.
- `Write(buffer, offset, count)` receives a slice. Iterating over the entire buffer can emit unrelated bytes. Also, a tag and the following space may arrive in separate calls.

Test rendered text and bytes after compression before adopting HTML minification. My PageSpeed Insights result did not always improve.
