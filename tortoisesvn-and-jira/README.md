# Connect TortoiseSVN to Jira and reject empty commit messages

I used [JiraSVN](https://github.com/csharptest/JiraSVN) to select an issue from the commit dialog. In **Settings → Issue Tracker Integration**, add a working copy, choose the installed provider and configure its Jira connection. The original provider expected a server URL and credentials. These screenshots describe the old interface.

![TortoiseSVN integration settings](13.png)

![Issue tracker provider and working copy selection](2.png)

## Reject an empty message on the repository server

The issue picker didn’t enforce a commit policy. For that I put `pre-commit.bat` in the repository’s `hooks` directory. Subversion passes the repository path and transaction ID. The service account needs `svnlook` on its PATH.

```bat
@echo off
svnlook log "%~1" -t "%~2" | findstr "." >nul
if not errorlevel 1 exit /b 0
echo A commit message is required. 1>&2
exit /b 1
```

## Check the message in TortoiseSVN

Under **Settings → Hook Scripts**, the client pre-commit hook gets the path to the message file as its third argument. Configure it to wait for the script to finish.

```bat
@echo off
findstr "." "%~3" >nul
if not errorlevel 1 exit /b 0
echo A commit message is required. 1>&2
exit /b 1
```

Both checks accept a line containing only spaces. My first error message asked for a Jira number, but the pattern only checks for a character. Only the server hook applies to commits from other clients.

[Original Windows hook reference](http://justaddwater.dk/2010/06/10/windows-svn-pre-commit-hook/)
