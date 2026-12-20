# Handle a low-volume webhook with Nginx, fcgiwrap and PowerShell

The webhook ran a few times a day, so starting a PowerShell process for each request was acceptable. I added PowerShell to the [Alpine FastCGI setup](../../01/docker-nginx-shell-script/README.md). Use an executable script outside the static root and map only the intended paths.

```nginx
location = /query {
    include fastcgi_params;
    fastcgi_param NAME $arg_name;
    fastcgi_param SCRIPT_FILENAME /site/query.ps1;
    fastcgi_pass unix:/var/run/fcgiwrap.socket;
}
```

```powershell
#!/usr/bin/env pwsh
$name = if ($env:NAME) { $env:NAME } else { 'World' }
[Console]::WriteLine('Content-Type: text/plain; charset=utf-8')
[Console]::WriteLine()
[Console]::WriteLine("Hello $name")
```

`/query` returns Hello World and `/query?name=Alex` returns Hello Alex. Keep diagnostics off stdout until the CGI header block is complete. The original prefix location also matched `/query.ps1`. Exact matching avoids that ambiguity.

For `/post` I originally passed `$request_body` as a FastCGI parameter. That depends on buffering. For small JSON requests, limit body size in Nginx and read the forwarded body from standard input. Verify the webhook signature on the original bytes before parsing or taking action.
