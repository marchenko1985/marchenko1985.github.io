# Update a SharePoint page with a Kubernetes node table from PowerShell

I wanted a scheduled job to regenerate a SharePoint page showing node name, Deckhouse group and allocatable resources. Updating the Site Pages item saved the draft. Publishing the corresponding file was a separate request. [Video walkthrough](https://www.youtube.com/watch?v=eEV0V-tcEo0)

The original `appregnew.aspx`, `appinv.aspx` and Azure ACS token flow belonged to the retired SharePoint Add-In model. Use a supported Microsoft Entra identity for new work. The example assumes `$headers` already contains authorized headers for SharePoint REST and requests minimal or no OData metadata.

## Identify the page

I enumerated `/_api/web/lists` first. The title of the Site Pages library depends on the site language. I saved the library GUID and selected the item ID instead of hard-coding a localized title.

```powershell
$items = "$site/_api/web/lists(guid'$guid')/items"
$page = Invoke-RestMethod -Uri "$items($id)?`$select=Id,Title,FileRef,CanvasContent1" -Headers $headers
$page.Title
$page.FileRef
```

With the older verbose JSON response the item was under `.d`. Preserve the current page content and ETag before preparing a change.

## Generate the table

```powershell
$json = kubectl get nodes -o json
if ($LASTEXITCODE -ne 0) { throw 'Cannot read cluster nodes' }
$nodes = ($json | ConvertFrom-Json).items
if (!$nodes) { throw 'No node data' }
$rows = foreach ($node in $nodes) {
    [pscustomobject]@{
        Name = $node.metadata.name
        Group = $node.metadata.labels.'node.deckhouse.io/group'
        CPU = $node.status.allocatable.cpu
        Memory = $node.status.allocatable.memory
    }
}
$table = ($rows | ConvertTo-Html -Fragment) -join [Environment]::NewLine
```

I kept Kubernetes quantities intact. The first script divided a string such as `8192Ki` by `1GB` as though it were a number of bytes. CPU quantities can also end in `m`.

## Save and publish

The 2021 prototype wrapped the fragment in a text control and sent `CanvasContent1` in a PATCH to the list item. That field represents the entire canvas. Preserve unrelated controls, use the current ETag in `If-Match` and stop on conflicts. Read the draft back before publishing.

I used `POST /_api/web/GetFileByServerRelativeUrl('/SitePages/mac.aspx')/Publish()` for the final step. Use the actual server-relative file path and check the library’s approval and checkout rules. Limit access to the page since node names and capacity describe internal infrastructure.
