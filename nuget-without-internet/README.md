# NuGet without Internet Survival Guide

Technicaly we can work normally without Internet by preparing required Docker images for storages like ElasticSearch and SqlServer

But when Internet dissapear and you switch between branches, Rider may decide to refresh packages and immediately will dia with bunch of errors about broken dependencies

To avoid such we gonna need to have local NuGet kind of cache

Thankfully NuGet has build in feature exactly for such scenario

All you need to do:

- save wanted packages somewhere on local machine
- add source pointing to folder where you saved all of them

Here is an short demo of how it can be used:

`localdemo.sh`

```bash
echo 'recreate offline directory for demo'
rm -rf offline || true
mkdir offline

echo 'create demo classlib'
rm -rf mylib || true
mkdir mylib
cd mylib
dotnet new console
dotnet pack
cd ..
echo 'pretend like we downloaded some nupkg for offline usage'
mv mylib/bin/Debug/mylib.1.0.0.nupkg ./offline/

echo 'list current nuget sources'
dotnet nuget list source
echo 'remove offline source if any'
dotnet nuget remove source offline
echo 'add offline source'
dotnet nuget add source "${PWD}/offline" --name=offline


echo 'remove original nuget.org source'
dotnet nuget remove source nuget.org

echo 'demo of offline usage'
rm -rf consoleapp || true
mkdir consoleapp
cd consoleapp
dotnet new console
dotnet add package mylib
dotnet restore
cd ..

echo 'add nuget.org back' # TODO: not sure if thats really important but given command does not add 'protocolVersion="3"', aka: '<add key="nuget.org" value="https://api.nuget.org/v3/index.json" protocolVersion="3" />'
dotnet nuget add source https://api.nuget.org/v3/index.json --name=nuget.org

echo 'cleanup'
rm -rf consoleapp mylib offline || true
```

Now we need to collect all packages we are using:

`packages.ps1`

```powershell
$basedir = '/path/to/dir/where/you/store/projects'
$repos = Get-ChildItem -Path $basedir -Directory | Select-Object -ExpandProperty Name
$packages = @()
foreach($repo in $repos) {
    $projects = Get-ChildItem -Path (Join-Path $basedir $repo) -Recurse -Depth 3 -Include '*.csproj'
    foreach($project in $projects) {
        $xml = [xml](Get-Content $project.FullName)
        foreach($reference in $xml.Project.ItemGroup.PackageReference) {
            if (-not $reference) { continue }
            $packages += [PSCustomObject]@{
                Repository = $repo
                Project = [System.IO.Path]::GetFileNameWithoutExtension($project.FullName)
                Package = $reference.Include
                Version = $reference.Version
            }
        }
    }
}

$packages | ConvertTo-Json | Out-File -Encoding utf8 packages.json
```

This script will produce JSON with entries like:

```json
{
  "Repository": "MyAwesomeApp",
  "Project": "MyAwesomeApp",
  "Package": "Newtonsoft.JSON",
  "Version": "12.0.3"
}
```

Now, when we will have an Internet, we may download them with URL like:

```ps1
Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/$package/$version/$package.$version.nupkg" -OutFile "/Users/mac/Downloads/nucache/$package.$version.nupkg"
```

But, make sure to download package dependencies as well, otherwise when you will be offline an surprise is waiting for you, you gonna need not only download all that fancy libraries but bunch of system and Microsoft libraries as well

TODO: script out dependencies download

The best part of this approach is that you are downloading everything you need upfront which is much better than using any caching proxies

## Alternative approaches

My very first attempt was to run nginx as a caching proxy

Here is config I ended up with:

`default.conf`

```nginx
# https://www.nginx.com/blog/nginx-caching-guide/
# http://nginx.org/en/docs/http/ngx_http_proxy_module.html
# https://gist.github.com/sirsquidness/710bc76d7bbc734c7a3ff69c6b8ff591
proxy_cache_path /cache keys_zone=nucache:10m inactive=100d max_size=30g;

server {
    listen       80;
    server_name  localhost;

    location / {
        proxy_cache nucache;

        proxy_pass http://demoa;
        # replace with ip address because when there is no internet, address may be not resolved
        # proxy_pass https://api.nuget.org;
        # proxy_pass https://152.199.23.209;
        # proxy_set_header Host api.nuget.org;
        # better option is to add: "--add-host api.nuget.org:152.199.23.209" to docker run command

        # Delivering Cached Content When the Origin is Down
        proxy_cache_use_stale error timeout invalid_header updating http_500 http_502 http_503 http_504 http_403 http_404 http_429;
        # This one should be added/used only when we have internet, in combination with "updating" option in "proxy_cache_use_stale" nginx will serve cached file, but in background will try to update it
        # proxy_cache_background_update on;

        proxy_cache_key $scheme$proxy_host$uri$is_args$args;
        proxy_cache_valid 48h;
        proxy_cache_methods GET HEAD POST;
        add_header X-Nuget-Cache $upstream_cache_status;

        proxy_intercept_errors on;
        error_page 301 302 307 = @handle_redirects;

        proxy_ignore_headers Set-Cookie;
        proxy_ignore_headers Cache-Control;
        proxy_ignore_headers Expires;
        proxy_hide_header Set-Cookie;
        proxy_hide_header Cache-Control;
        proxy_hide_header Expires;
    }

    location @handle_redirects {
        # store the current state of the world so we can reuse it in a minute
        # We need to capture these values now, because as soon as we invoke
        # the proxy_* directives, these will disappear
        # set $original_uri $uri;
        set $original_scheme $scheme;
        set $original_proxy_host $proxy_host;
        set $original_uri $uri;
        set $original_is_args $is_args;
        set $original_args $args;

        set $orig_loc $upstream_http_location;

        # nginx goes to fetch the value from the upstream Location header
        proxy_pass $orig_loc;
        proxy_cache nucache;
        # But we store the result with the cache key of the original request URI
        # so that future clients don't need to follow the redirect too
        # proxy_cache_key $original_uri;
        proxy_cache_key $original_scheme$original_proxy_host$original_uri$original_is_args$original_args;
        proxy_cache_valid 48h;
        proxy_cache_methods GET HEAD POST;

        # resolver 8.8.8.8; # Seems to be needed for redirects.
        proxy_ignore_headers Set-Cookie;
        proxy_ignore_headers Cache-Control;
        proxy_ignore_headers Expires;
        proxy_hide_header Set-Cookie;
        proxy_hide_header Cache-Control;
        proxy_hide_header Expires;
    }
}
```

But it did not worked out as expected, having troubles with redirections and cache keys, somehow it does not work and it is not easy to debug all this, plus if we want to cache requests with body there will be even more troubles, so it seems to be not working solution

The second attempt was to build own nano proxy exactly for nuget

Here is what I have ended up with:

[Full example `main.go`](main.go)

The cool thing here is that it can be used virtualy for anything and can be build for any platform and is just small single binary that can be used localy

Idea was that when you online - everything works as is, proxy just proxying requests to nuget, transmits response to cliend and saves it to cache

Whenever you become offline - proxy serves cache items only

Cache itself has no time to live and lives forewer

Whenever invalidation is needed and you online - just send request and new response will be written

If cache item must be removed - just delete its file

All cache files are plain json so can be easily traversed

Theoreticaly such proxy may check if we online or offline in background and switch mode automatically

Also it may perform some trick with hosts file and add itself instead of target but then there are chances of port binding issues so that needs some more investigation

Also interesting if there is a way to add some kind of system wide proxy for concrete hostname which will allow to use such proxy for things like npm, pip, whatever

## NuCache

And the final solution vas to create dedicated script for offline

[Full example `nucache.ps1`](nucache.ps1)

Workflows

Always offline - switch mode to offline it will force you to use nucache always, so before doing dotnet add package you will need to call nucache first

Online/offline - switch between modes, whenever you will be online call nucache sync and nucache /path/to/project to sync packages, when become offline just switch mode

Paths:

- `~/.nuget/nucache/bin/nucache` - the script itself
- `~/.nuget/nucache/http` - cache for http responses
- `~/.nuget/nucache/packages` - saved packages

[Original dependencies and project settings](dependencies.txt)
