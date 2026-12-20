# Checking and stopping a remote Windows service from cmd

Use the same host for authentication and service control. The original snippet connected to one machine and sent the command to another. If the current account already has service control rights, skip the `net use` step.

```cmd
net use \\betasrv\IPC$ * /user:DOMAIN\operator
sc.exe \\betasrv query W3SVC
```

The asterisk prompts for the password. An IPC connection alone does not grant permission to stop a service.

On a server you administer, the following interrupts web traffic handled by the IIS World Wide Web Publishing Service. Check again for `STOPPED` because the first response can be `STOP_PENDING`.

```cmd
sc.exe \\betasrv stop W3SVC
sc.exe \\betasrv query W3SVC
```

Use `sc.exe \\betasrv start W3SVC` to start it again. Always spell out `sc.exe` in Windows PowerShell, where `sc` can mean `Set-Content`.
