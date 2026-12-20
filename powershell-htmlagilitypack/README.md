# Read an HTML definition list inside one card with PowerShell

With Html Agility Pack, `//dl` starts at the document root even when called on a card. Use `.//dl` to keep the search inside the selected element.

```powershell
Add-Type -Path .\HtmlAgilityPack.dll
$doc = New-Object HtmlAgilityPack.HtmlDocument
$doc.LoadHtml((Get-Content $file.FullName -Raw -Encoding UTF8))
$card = $doc.DocumentNode.SelectSingleNode('//div[contains(concat(" ",normalize-space(@class)," ")," card ")]')
if ($card) {
    $list = $card.SelectSingleNode('.//dl[contains(@class,"dl-horizontal")]')
    if ($list) {
        foreach ($node in $list.SelectNodes('./dt|./dd')) {
            [System.Net.WebUtility]::HtmlDecode($node.InnerText).Trim().TrimEnd(':')
        }
    }
}
```

Decoding first lets `Trim` remove nonbreaking spaces. Keep the element names if a term can have more than one definition.
