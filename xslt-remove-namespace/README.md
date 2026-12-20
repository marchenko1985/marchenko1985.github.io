# Strip XML namespaces and turn attributes into child elements with XSLT 1.0

I wanted to reshape an iTunes podcast feed before deserializing it. The first transform rebuilds elements and attributes with `local-name()`. This discards namespace identity. If two attributes differ only by namespace, one value can be lost.

```xml
<?xml version="1.0"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
    <xsl:output indent="yes" method="xml" encoding="utf-8"/>
    <xsl:strip-space elements="*"/>

    <!-- Stylesheet to remove all namespaces from a document -->
    <!-- NOTE: this will lead to attribute name clash, if an element contains
        two attributes with same local name but different namespace prefix -->
    <!-- Nodes that cannot have a namespace are copied as such -->

    <!-- template to copy elements -->
    <xsl:template match="*">
        <xsl:element name="{local-name()}">
            <xsl:apply-templates select="@* | node()"/>
        </xsl:element>
    </xsl:template>

    <!-- template to copy attributes -->
    <xsl:template match="@*">
        <xsl:attribute name="{local-name()}">
            <xsl:value-of select="."/>
        </xsl:attribute>
    </xsl:template>

    <!-- template to copy the rest of the nodes -->
    <xsl:template match="comment() | text() | processing-instruction()">
        <xsl:copy/>
    </xsl:template>

</xsl:stylesheet>
```

## Move attributes to elements

Run this on unqualified input. An existing child with the same name as an attribute will become ambiguous. Both stylesheets strip whitespace-only text nodes, which can change mixed content.

```xml
<?xml version="1.0" encoding="utf-8"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
    <xsl:output indent="yes" method="xml" encoding="utf-8"/>
    <xsl:strip-space elements="*" />

    <xsl:template match="@* | node()">
        <xsl:copy>
            <xsl:apply-templates select="@* | node()"/>
        </xsl:copy>
    </xsl:template>

    <xsl:template match="@*">
        <xsl:element name="{name()}">
            <xsl:value-of select="."/>
        </xsl:element>
    </xsl:template>

</xsl:stylesheet>
```

Input

```xml
<?xml version="1.0" encoding="utf-8"?>
<users>
    <user id="1" blog-url="http://marchenko1985.github.io">
        <firstName>Alexandr</firstName>
        <lastName>Marchenko</lastName>
    </user>
</users>
```

Output

```xml
<?xml version="1.0" encoding="utf-8"?>
<users>
    <user>
        <id>1</id>
        <blog-url>http://marchenko1985.github.io</blog-url>
        <firstName>Alexandr</firstName>
        <lastName>Marchenko</lastName>
    </user>
</users>
```

When the target serializer can map namespaces and attributes directly, keep the original names. The transforms intentionally discard distinctions.
