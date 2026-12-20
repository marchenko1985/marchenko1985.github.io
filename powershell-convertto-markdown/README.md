# Align PowerShell object properties as a Markdown table

I wanted the plain-text source to line up as well as the rendered table. The function buffers rows to measure the widest value per column. The revised version preserves property order, handles null values and reserves at least three dashes per delimiter.

```powershell
<#
.Synopsis
    Converts a PowerShell object to a Markdown table.
.EXAMPLE
    $data | ConvertTo-Markdown
.EXAMPLE
    ConvertTo-Markdown($data)
#>
Function ConvertTo-Markdown {
    [CmdletBinding()]
    [OutputType([string])]
    Param (
        [Parameter(
            Mandatory = $true,
            Position = 0,
            ValueFromPipeline = $true
        )]
        [PSObject[]]$collection
    )

    Begin {
        $items = @()
        $columns = [ordered]@{}
    }

    Process {
        ForEach($item in $collection) {
            $items += $item

            $item.PSObject.Properties | %{
                if(-not $columns.Contains($_.Name) -or $columns[$_.Name] -lt ([string]$_.Value).Length) {
                    $columns[$_.Name] = ([string]$_.Value).Length
                }
            }
        }
    }

    End {
        ForEach($key in $($columns.Keys)) {
            $columns[$key] = [Math]::Max(3, [Math]::Max([int]$columns[$key], $key.Length))
        }

        $header = @()
        ForEach($key in $columns.Keys) {
            $header += ('{0,-' + $columns[$key] + '}') -f $key
        }
        $header -join ' | '

        $separator = @()
        ForEach($key in $columns.Keys) {
            $separator += '-' * $columns[$key]
        }
        $separator -join ' | '

        ForEach($item in $items) {
            $values = @()
            ForEach($key in $columns.Keys) {
                $values += ('{0,-' + $columns[$key] + '}') -f $item.($key)
            }
            $values -join ' | '
        }
    }
}
```

Run `$data | ConvertTo-Markdown`. This example assumes single-line values without pipe characters. Escape cell content first if it contains Markdown delimiters.

```text
Region        | Category   | Count
------------- | ---------- | -----
UK            | java       | 35
UK            | javascript | 34
CA            | javascript | 27
CA            | java       | 27
NY            | java       | 23
allows remote | javascript | 22
Deutschland   | java       | 21
UK            | c#         | 21
CA            | python     | 21
UK            | php        | 20
```

For autoloading, place `ConvertTo-Markdown.psm1` in a folder named `ConvertTo-Markdown` under a directory listed in `$env:PSModulePath`. A current-user module does not require administrator privileges. [Original inspiration](https://gist.github.com/GuruAnt/4c837213d0f313715a93).
