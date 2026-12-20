# Link an XSL stylesheet from XmlSerializer output in C#

Write the `xml-stylesheet` processing instruction after the XML declaration but before the serialized root element. Let the writer handle the declaration so its encoding matches the file.

```csharp
var serializer = new XmlSerializer(typeof(List<ReportItem>));
var settings = new XmlWriterSettings { Encoding = new UTF8Encoding(false), Indent = true };
using (var writer = XmlWriter.Create("reportItems.xml", settings))
{
    writer.WriteStartDocument();
    writer.WriteProcessingInstruction("xml-stylesheet",
        "type=\"text/xsl\" href=\"reportItems.xsl\"");
    serializer.Serialize(writer, reportItems);
}
```

The relative URL assumes `reportItems.xsl` sits beside the XML file. The instruction references a stylesheet. A reader that ignores XSLT still gets the original report data.
