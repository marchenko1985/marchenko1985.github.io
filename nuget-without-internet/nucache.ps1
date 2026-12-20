#!/usr/bin/env pwsh

function GetJson($url) {
  $urlPath = New-Object uri $url | Select-Object -ExpandProperty AbsolutePath -ErrorAction SilentlyContinue
  if (-not $urlPath) {
      return Invoke-RestMethod $url
  }

  $httpCachePath = "~/.nuget/nucache/http$urlPath"
  if (Test-Path $httpCachePath) {
      $lastWriteTime = Get-ChildItem $httpCachePath | Select-Object -ExpandProperty LastWriteTime
      $now = Get-Date
      $minutesSinceLastUpdate = ($now - $lastWriteTime).TotalMinutes
      if ($minutesSinceLastUpdate -lt 30) {
          return Get-Content $httpCachePath | ConvertFrom-Json
      }
  }

  $response = Invoke-RestMethod $url
  if ($response) {
      New-Item ([System.IO.Path]::GetDirectoryName($httpCachePath)) -ItemType Directory -ErrorAction SilentlyContinue | Out-Null
      $response | ConvertTo-Json -Depth 100 | Out-File -Encoding utf8 $httpCachePath
  }
  return $response
}

function NuCache($package, $version) {
  $registrationBaseUrls = GetJson 'https://api.nuget.org/v3/index.json' | Select-Object -ExpandProperty resources | Where-Object { $_.'@type'.StartsWith('RegistrationsBaseUrl') } | Select-Object -ExpandProperty '@id' -Unique
  $packageBaseAddress = GetJson 'https://api.nuget.org/v3/index.json' | Select-Object -ExpandProperty resources | Where-Object '@type' -EQ 'PackageBaseAddress/3.0.0' | Select-Object -ExpandProperty '@id'

  $package = $package.ToLower()

  if ($version -and $version -match '^\[\d+\.\d+\.\d+,\d+\.\d+\.\d+\]$') {
      $version = $version.Split(',')[0].Trim('[')
  }

  if (-not $version -or $version.Contains('*')) {
      $versions = GetJson "$($packageBaseAddress)$($package)/index.json" | Select-Object -ExpandProperty versions
      $last = $versions | Where-Object { -not $_.Contains('-') } | Select-Object -Last 1
      if (-not $last) {
          $last = $versions | Select-Object -Last 1
      }
      if ($version -and $version.Contains('*')) {
          $wildcard = $versions | Where-Object { $_ -match $version } | Select-Object -Last 1
          if ($wildcard) {
              $version = $wildcard
          } else {
              $version = $last
          }
      } else {
          $version = $last
      }
  }

  $file = "$($package).$($version).nupkg"
  $target = Join-Path -Path "~/.nuget/nucache/packages" -ChildPath $file

  $registration = $null
  foreach($registrationsBaseUrl in $registrationBaseUrls) {
      try {
          $registration = GetJson "$($registrationsBaseUrl)$($package)/$($version).json"
          break
      } catch {}
  }
  if (-not $registration) {
      $v = $versions | Where-Object { $_ -match [regex]::Replace($version, "\.\d+$", "") } | Select-Object -Last 1
      if (-not $v) {
          $v = $versions | Where-Object { $_ -match [regex]::Replace($version, "\.\d+\.\d+$", "") } | Select-Object -Last 1
      }
      if (-not $v) {
          $v = $versions | Where-Object { $_ -match [regex]::Replace($version, "\d+$", "") } | Select-Object -Last 1
      }
      if ($v) {
          NuCache $package $v
      } else {
          Write-Host "$package $version - not found"
      }
      return
  }

  $catalogEntries = GetJson $registration.catalogEntry

  $exists = Test-Path $target
  if ($exists) {
      $alg = $catalogEntries.packageHashAlgorithm
      $wantedHash = $catalogEntries.packageHash
      if ($alg -eq 'SHA512') {
          $hasher = [System.Security.Cryptography.SHA512]::Create()
      } elseif ($alg -eq 'SHA256') {
          $hasher = [System.Security.Cryptography.SHA256]::Create()
      } elseif ($alg -eq 'SHA1') {
          $hasher = [System.Security.Cryptography.SHA1]::Create()
      } elseif ($alg -eq 'MD5') {
          $hasher = [System.Security.Cryptography.MD5]::Create()
      } else {
          Write-Host "Unknown $alg for $package $version"
      }
      if ($hasher) {
          $stream = [System.IO.File]::OpenRead((Resolve-Path $target).Path)
          $bytes = $hasher.ComputeHash($stream)
          $actualHash = [System.Convert]::ToBase64String($bytes)
          $stream.Dispose()
          $hasher.Dispose()
          if ($actualHash -ne $wantedHash) {
              $exists = $false
          }
      }
  }

  if (-not $exists) {
      New-Item ([System.IO.Path]::GetDirectoryName($target)) -ItemType Directory -ErrorAction SilentlyContinue | Out-Null
      $ProgressPreference = 'SilentlyContinue'    # Subsequent calls do not display UI.
      Invoke-WebRequest -Uri ($registration.packageContent) -OutFile $target
      $ProgressPreference = 'Continue'            # Subsequent calls do display UI.
      Write-Host "$package $version - downloaded"
  } else {
      # Write-Host "$package $version - exists"
  }

  $deps = $catalogEntries | Select-Object -ExpandProperty dependencyGroups -ErrorAction SilentlyContinue | Where-Object dependencies -NE $null | Select-Object -ExpandProperty dependencies | Select-Object id, range -Unique | Select-Object @{n='Package';e={ $_.id.ToLower() }}, @{n='Version';e={ $_.range.Split(',')[0].TrimStart('[').TrimStart('(') }}
  foreach($d in $deps) {
      $df = "$($d.Package).$($d.Version).nupkg"
      $dt = Join-Path -Path "~/.nuget/nucache/packages" -ChildPath $df
      if (Test-Path $dt) {
          # Write-Host "$($d.Package) $($d.Version) - exists"
          continue
      }
      NuCache $d.Package $d.Version
  }
}




if ($args.Count -eq 0) {
  Write-Host "NUCACHE"
  Write-Host ""
  Write-Host "Commands and usage examples"
  Write-Host ""
  Write-Host "nucache status`n`tdisplay current online/offline status"
  Write-Host "nucache offline`n`tswitch to offline mode"
  Write-Host "nucache online`n`tswitch to online mode"
  Write-Host "nucache sync`n`titerates over ~/.nuget/packages/**/*.nupkg files and downloads missing ones and their dependencies"
  Write-Host "nucache /path/to/project`n`titerates over /path/to/project/**/*.csproj files and downloads packages with dependencies"
  Write-Host "nucache Newstonsoft.Json`n`tdownloads latest version of concrete package and its dependencies"
  Write-Host "nucache Newstonsoft.Json 12.0.3`n`tdownloads concrete version of concrete package and its dependencies"
  Write-Host "nucache add package Newstonsoft.Json`n`tdownloads latest version of concrete package and its dependencies"
  Write-Host "nucache add package Newstonsoft.Json --version 12.0.3`n`tdownloads concrete version of concrete package and its dependencies"
  Write-Host ""
  Write-Host "Workflows"
  Write-Host ""
  Write-Host "Always offline - switch mode to offline it will force you to use nucache always, so before doing dotnet add package you will need to call nucache first"
  Write-Host ""
  Write-Host "Online/offline - switch between modes, whenever you will be online call nucache sync and nucache /path/to/project to sync packages, when become offline just switch mode"

  Write-Host ""

  $count = (Get-ChildItem "$($env:HOME)/.nuget/nucache/packages/*.nupkg").Count
  Write-Host "Cached packages: $count"

  if (dotnet nuget list source | Where-Object { $_.Contains("nucache") }) {
      Write-Host "Current mode: online"
  } else {
      Write-Host "Current mode: offline"
  }

  Write-Host ""

  exit 0
}

if ($args.Count -eq 1 -and $args[0] -eq "status") {
  if (dotnet nuget list source | Where-Object { $_.Contains("nucache") }) {
      Write-Host "online"
  } else {
      Write-Host "offline"
  }
  exit 0
}

if ($args.Count -eq 1 -and $args[0] -eq "offline") {
  dotnet nuget remove source nuget.org
  dotnet nuget add source "$($env:HOME)/.nuget/nucache/packages" --name=nucache
  exit 0
}

if ($args.Count -eq 1 -and $args[0] -eq "online") {
  dotnet nuget remove source nucache
  dotnet nuget add source https://api.nuget.org/v3/index.json --name=nuget.org
  exit 0
}

if ($args.Count -eq 1 -and $args[0] -eq "sync") {
  foreach ($item in Get-ChildItem -Path "$($env:HOME)/.nuget/packages" -Recurse -Include *.nupkg -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name) {
      if (Test-Path "$($env:HOME)/.nuget/nucache/packages/$item") { continue }
      $item = $item.Replace('.nupkg', '')
      $idx = [regex]::Matches($item, "\.\d+\.\d+\.\d+") | Select-Object -ExpandProperty Index -First 1
      $package = $item.Substring(0, $idx)
      $version = $item.Substring($idx + 1)
      NuCache $package $version
  }
  exit 0
}

if ($args.Count -eq 1 -and (Test-Path $args[0])) {
  $projects = Get-ChildItem -Path $args[0] -Recurse -Depth 4 -Include '*.csproj'
  foreach($project in $projects) {
      $xml = [xml](Get-Content $project.FullName)
      foreach($reference in $xml.Project.ItemGroup.PackageReference) {
          if (-not $reference) { continue }
          $package = $reference.Include
          $version = $reference.Version
          NuCache $package $version
      }
  }
  exit 0
}

if ($args.Count -eq 1) {
  $package = $args[0]
  $version = $null
  NuCache $package $version
  exit 0
}

if ($args.Count -eq 2) {
  $package = $args[0]
  $version = $args[1]
  NuCache $package $version
  exit 0
}

if ($args.Count -eq 3 -and $args[0] -eq 'add' -and $args[1] -eq 'package') {
  $package = $args[2]
  $version = $null
  NuCache $package $version
  exit 0
}

if ($args.Count -eq 5 -and $args[0] -eq 'add' -and $args[1] -eq 'package' -and $args[3] -eq '--version') {
  $package = $args[2]
  $version = $args[4]
  NuCache $package $version
  exit 0
}
