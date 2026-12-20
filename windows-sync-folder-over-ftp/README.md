# Choose the synchronization direction in a WinSCP script

I needed to copy a music folder between Windows machines without an SMB share. Robocopy couldn’t use the FTP endpoint. The important WinSCP argument is the destination. The path order stays the same in both directions.

My old server used IIS FTP. Plain FTP exposes credentials and data. This example assumes an existing WinSCP session named `MusicServer` configured with SFTP or explicit FTPS and a verified server identity.

## pull.txt

```text
open MusicServer
synchronize local "%USERPROFILE%\Music" "/Music"
exit
```

For `push.txt` change only the synchronization line.

```text
synchronize remote "%USERPROFILE%\Music" "/Music"
```

Run one script with the console client.

```bat
WinSCP.com /script=pull.txt
```

Use `-preview` first to see proposed changes. Omitting `-delete` preserves destination-only files. Matching files can still be updated. See [WinSCP synchronize](https://winscp.net/eng/docs/scriptcommand_synchronize).
