# Extract plain text or XHTML from a Word document with Apache Tika

I used [Apache Tika](https://tika.apache.org/) with Java to extract text without automating desktop Word. The first invocation writes XHTML. The second drops markup.

```bash
java -jar tika-app-1.4.jar test.doc > test.html
java -jar tika-app-1.4.jar --text test.doc > test.txt
```

The filename records the 1.4 version I tested. Use a supported release for new files. Tika also handled HTML, DOCX, XML, ODF, PDF and EPUB. An image-only scan needs OCR before it can yield searchable text.
