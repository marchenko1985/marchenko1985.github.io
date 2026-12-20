# Ubuntu recovery mode reported “Authentication token manipulation error”

On my own Ubuntu installation, `passwd` failed in the recovery shell. I suspected a mismatch between `/etc/passwd` and `/etc/shadow` and tried `pwconv`. It also failed with `cannot lock /etc/passwd; try again later`.

![Ubuntu recovery menu, step 1](130.png)

![Ubuntu recovery menu, step 2](216.png)

The root filesystem was mounted read-only. In my case the fix was to remount the healthy filesystem writable with `mount -o remount,rw /` before retrying the account change. Check for disk errors first if the read-only state was unexpected.

A lock error alone does not establish that a lock file is stale. Avoid deleting locks or converting account files as a first step. Ubuntu normally leaves direct root login disabled. Recover the intended administrative user on a machine you manage.

[Ubuntu account recovery discussion](https://askubuntu.com/questions/24006/how-do-i-reset-a-lost-administrativeroot-password)
