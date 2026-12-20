# Double apostrophes in SQL string literals with XSLT

I was generating a SQL import script from XML. In a quoted SQL literal, `O'Brien` becomes `'O''Brien'`. The recursive template emits the part before the first apostrophe, writes two apostrophes and processes the remainder. XML entity escaping alone does not quote SQL.

```xml
<xsl:call-template name="escapeQuotes"><xsl:with-param name="txt" select="name"/></xsl:call-template>
```

Download the [input XML](escape_single_quotes.xml.txt) and [stylesheet](escape_single_quotes.xslt.txt) and remove the final `.txt` from both names so the stylesheet reference resolves. Use bound parameters when sending values directly to a database. This example only covers string literals for the generated script.

[Original XSLT recipe](http://codeup.net/2010/05/xslt-recipes-escape-single-quotes/)
