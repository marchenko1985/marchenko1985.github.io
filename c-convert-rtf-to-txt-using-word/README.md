# Batch-convert RTF files to plain text with Word Interop

I had about 20,000 RTF files. The conversion libraries I tried produced poor text on this collection. Opening each document in Word and saving it as `wdFormatText` gave me usable results.

On a Windows desktop with Word installed, reference `Microsoft.Office.Core` and `Microsoft.Office.Interop.Word`. This shorter version of the WinForms loop reuses one Word instance and skips nonempty output files so an interrupted run can resume.

```csharp
using System;
using System.IO;
using Word = Microsoft.Office.Interop.Word;

// Inside the form
void ConvertFiles(string root)
{
    var word = new Word.Application { Visible = false };
    try
    {
        foreach (string file in Directory.GetFiles(root, "*.rtf", SearchOption.AllDirectories))
        {
            string output = Path.ChangeExtension(file, ".txt");
            if (File.Exists(output) && new FileInfo(output).Length > 0) continue;

            try
            {
                var doc = word.Documents.Open(file, ReadOnly: true, AddToRecentFiles: false);
                try
                {
                    doc.SaveAs2(output, Word.WdSaveFormat.wdFormatText);
                }
                finally
                {
                    doc.Close(Word.WdSaveOptions.wdDoNotSaveChanges);
                }
            }
            catch (Exception ex)
            {
                textBox2.AppendText(file + " " + ex.Message + Environment.NewLine);
            }
        }
    }
    finally
    {
        word.Quit(Word.WdSaveOptions.wdDoNotSaveChanges);
    }
}
```

The original loop explicitly skipped `Business Growth Hypothesis`. I didn't record why. Check the failure log and spot-check the encoding before trusting a batch. A nonempty file can still be incomplete.

For progress, after processing `n > 0` of `total` inputs, estimate seconds remaining as `elapsed.TotalSeconds / n * (total - n)`. The old calculation used the seconds component of the interval and inverted the rate.
