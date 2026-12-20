# Extract ruled PDF tables with Tabula and a Spring Boot endpoint

Azure Document Intelligence was easy to try, but the free tier processed only the first two pages of my files. The Python tabula-py call failed with `subprocess.CalledProcessError`. I ran the Java CLI directly to isolate the wrapper and inspect the result.

```bash
# wget https://github.com/tabulapdf/tabula-java/releases/download/v1.0.5/tabula-1.0.5-jar-with-dependencies.jar
# java -jar tabula-1.0.5-jar-with-dependencies.jar --help

java -jar tabula-1.0.5-jar-with-dependencies.jar --pages all --guess --format JSON --outfile report.json report.pdf
```

The [Spring controller](DefaultController.java.txt) accepts a multipart field named `file` at `POST /tables`. Rename the attachment to `DefaultController.java`. It uses PDFBox to load the document and Tabula’s `SpreadsheetExtractionAlgorithm` to follow ruling lines. The revised code closes the input stream and document.

The result is pages → rows → cells. Multiple tables on one page share the same row list. If table boundaries matter, create a separate list inside the table loop. Check empty cells and merged headers before importing. For borderless tables compare stream extraction. Scanned pages need OCR.

The original service buffered the results and had no upload controls. Limit file sizes, pages and processing time before accepting untrusted documents. [Original dependencies](dependencies.txt)
