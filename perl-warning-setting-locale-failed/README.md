# Fixing “perl: warning: Setting locale failed” on Debian

On a fresh Debian install, Perl kept printing the same warning. The useful clue was the value of `LANG`. The session requested `ru_UA.UTF-8`, and the system fell back to `C`.

```text
perl: warning: Setting locale failed.
perl: warning: Please check that your locale settings:
    LANGUAGE = (unset),
    LC_ALL = (unset),
    LANG = "ru_UA.UTF-8"
    are supported and installed on your system.
perl: warning: Falling back to the standard locale ("C").
locale: Cannot set LC_CTYPE to default locale: No such file or directory
locale: Cannot set LC_MESSAGES to default locale: No such file or directory
locale: Cannot set LC_ALL to default locale: No such file or directory
```

Compare the environment with the locales actually generated on the machine.

```bash
locale
locale -a
```

If the requested locale is missing, run these commands as root on Debian.

```bash
apt-get install locales
dpkg-reconfigure locales
```

Select `ru_UA.UTF-8 UTF-8` for this example. Leave the system default unchanged unless you intend to change it for everyone. Check `locale -a` again for `ru_UA.utf8`, then run `LANG=ru_UA.UTF-8 perl -e 1`. A successful run should be silent.

The original fix generated `ru_RU.UTF-8`. That is a different regional locale. If that was the intended choice, update `LANG` to match it. For a warning that occurs only over SSH, check which locale the client forwards before changing the server.
