# Prompt for a notebook ID and copy two templates in a batch file

`set /p` keeps the old value on empty input. Clear the variable first. This example accepts a numeric filename stem and prompts before overwriting an existing file. I corrected the second template extension from `.scss` to `.js`.

```bat
@echo off
setlocal
set "ntid="
set /p "ntid=Enter NotebookId: "
if not defined ntid exit /b 1
set ntid | findstr /r /x "ntid=[0-9][0-9]*" >nul || exit /b 1
copy /-y "scss\0.scss" "scss\%ntid%.scss" || exit /b 1
copy /-y "js\0.js" "js\%ntid%.js"
```
