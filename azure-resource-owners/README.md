# Finding Azure resources without an owner across subscriptions

I started with storage accounts and ended up asking the same question about disks, databases, virtual machines and vaults. Which resources have an owner tag, and which subscription and resource group should I look in to find the person responsible?

Azure Resource Graph lets me ask once per subscription. The pagination detail I want to remember is to keep the resource ID in the result. It's useful for continuation and it distinguishes two resources that happen to have the same name.

This PowerShell version uses an authenticated Azure CLI with the resource-graph extension. It explicitly selects the subscription for each request.

```powershell
$query = @'
Resources
| where type in~ (
    'microsoft.storage/storageaccounts', 'microsoft.sql/servers/databases',
    'microsoft.dbforpostgresql/flexibleservers', 'microsoft.compute/virtualmachines',
    'microsoft.keyvault/vaults', 'microsoft.compute/disks')
| project id, name, type, resourceGroup, owner=tostring(tags.owner)
| order by id asc
'@

$subs = az account list --query "[?state=='Enabled']" -o json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) { throw 'Cannot list subscriptions' }
$rows = foreach ($sub in $subs) {
    $next = $null
    do {
        $params = @('graph','query','--subscriptions',$sub.id,'-q',$query,'-o','json')
        if ($next) { $params += @('--skip-token', $next) }
        $page = az @params | ConvertFrom-Json
        if ($LASTEXITCODE -ne 0 -or $null -eq $page.data) {
            throw "Cannot read subscription $($sub.id)"
        }
        foreach ($item in $page.data) {
            [pscustomobject]@{
                Subscription = $sub.name
                Id = $item.id
                Group = $item.resourceGroup
                Name = $item.name
                Type = $item.type
                Owner = $item.owner
            }
        }
        $next = $page.skip_token
    } while ($next)
}
$rows | Where-Object { [string]::IsNullOrWhiteSpace($_.Owner) }
```

This checks the exact tag key `owner` on the resource. A team might use another spelling or tag only the resource group. An empty result also says nothing about subscriptions outside the signed-in identity's access. I'd use missing tags to start a conversation, never as a deletion list.
