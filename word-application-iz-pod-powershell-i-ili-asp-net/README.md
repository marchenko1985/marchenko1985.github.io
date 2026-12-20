# Why Word.Application worked in PowerShell but failed under ASP.NET

My Office 2010 automation worked when I ran it interactively. A scheduled task or ASP.NET worker could run under another identity without my initialized Word profile. The useful distinction was between the account allowed to activate the COM component and the identity running Word.

In `DCOMCNFG.exe` I opened **Component Services → Computers → My Computer → DCOM Config**. The object appeared as **Microsoft Word 97–2003 Document** even though Office 2010 was installed. A localized installation may only show a GUID. I matched it to `WINWORD.EXE` using the AppID registry value.

![Word DCOM identification and identity settings, step 1](128.png)

![Word DCOM identification and identity settings, step 2](215.png)

![Word DCOM identification and identity settings, step 3](37.png)

![Word DCOM identification and identity settings, step 4](46.png)

![Word DCOM identification and identity settings, step 5](55.png)

These were the registry locations I checked across 32-bit and 64-bit views. `[@AppID]` denotes a value.

```text
HKEY_CLASSES_ROOT\AppID\WINWORD.EXE[@AppID]
HKEY_CLASSES_ROOT\Wow6432Node\AppID\WINWORD.EXE[@AppID]
HKEY_LOCAL_MACHINE\SOFTWARE\Classes\AppID\WINWORD.EXE[@AppID]
HKEY_LOCAL_MACHINE\SOFTWARE\Classes\Wow6432Node\AppID\WINWORD.EXE[@AppID]
HKEY_LOCAL_MACHINE\SOFTWARE\Wow6432Node\Classes\AppID\WINWORD.EXE[@AppID]
```

In this installation I granted the caller (Network Service) access and configured a specific account for Word. I signed in as that account to complete first-run setup. This explained the local difference. Microsoft [does not recommend unattended Office automation](https://support.microsoft.com/help/257757). Modal prompts alone can leave an unattended job stuck.

Historical references were [KB 288368](http://theether.net/download/Microsoft/kb/288368.html) and [KB 288366](http://theether.net/download/Microsoft/kb/288366.html).
