# Format the local date as yyyy-MM-dd in a Windows batch file

Parsing `%DATE%` depends on the Windows locale. WMIC returned a timestamp with fixed positions, so the first eight characters gave the year, month and day.

```bat
@ECHO OFF

for /f "delims=" %%a in ('wmic OS Get localdatetime ^| find "."') do set dt=%%a

set year=%dt:~0,4%
set month=%dt:~4,2%
set day=%dt:~6,2%

echo %year%-%month%-%day%
```

WMIC is deprecated and may be missing on newer Windows installations. With PowerShell installed, capture the formatted date in one call. Use a single percent sign for the loop variable at an interactive CMD prompt.

```bat
for /f %%d in ('powershell.exe -NoProfile -Command "Get-Date -Format yyyy-MM-dd"') do set "today=%%d"
echo %today%
```
