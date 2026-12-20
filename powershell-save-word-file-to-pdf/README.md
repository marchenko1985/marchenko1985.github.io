# Build a scrolling PNG preview of a Word document with PowerShell

I needed a document viewer that could display a single image. Word exported a PDF, Ghostscript rendered each page, then ImageMagick stacked the numbered pages vertically. My old script skipped conversion for PDFs but still looked for a temporary PDF that didn’t exist.

This version accepts a trusted local Word document or PDF. It assumes Windows, desktop Word for Office documents, the Ghostscript console executable and ImageMagick 7. It leaves intermediate files in a new directory so the original PDF is never removed.

```powershell
param([Parameter(Mandatory)][string]$Path)

$ErrorActionPreference = 'Stop'
$source = Get-Item -LiteralPath $Path
$work = New-Item -ItemType Directory -Path (Join-Path $source.DirectoryName ([guid]::NewGuid().ToString()))
$pdf = $source.FullName
if ($source.Extension -ne '.pdf') {
    $pdf = Join-Path $work.FullName 'document.pdf'
    $word = New-Object -ComObject Word.Application
    try {
        $doc = $word.Documents.Open($source.FullName, $false, $true)
        try { $doc.ExportAsFixedFormat($pdf, 17) }
        finally { $doc.Close(0) }
    } finally { $word.Quit() }
}

$width = 658
$height = [math]::Round(297 / 210 * $width)
$pattern = Join-Path $work.FullName 'page-%06d.png'
& gswin64c.exe -dBATCH -dNOPAUSE -sDEVICE=png16m -dPDFFitPage -dFIXEDMEDIA "-g$($width)x$height" "-sOutputFile=$pattern" $pdf
if ($LASTEXITCODE) { throw 'Page rendering failed' }
$pages = @(Get-ChildItem $work.FullName -Filter 'page-*.png' | Sort-Object Name | ForEach-Object FullName)
if (!$pages.Count) { throw 'No pages rendered' }
$output = Join-Path $work.FullName 'preview.png'
& magick @pages -append $output
if ($LASTEXITCODE) { throw 'Image assembly failed' }
$output
```

Format 17 means PDF. The fixed page size assumes portrait A4. For long documents, serve the separate pages instead of building one enormous bitmap. The original used `gswin32c` and `montage -tile 1`. Closing the document in `finally` avoids having to identify and kill a Word process by its window caption.

See [why the same Word automation failed under ASP.NET](../word-application-iz-pod-powershell-i-ili-asp-net/README.md).
