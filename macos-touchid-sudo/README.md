# Use Touch ID for sudo on macOS

On macOS versions that ship `/etc/pam.d/sudo_local.template`, check that `/etc/pam.d/sudo` includes `sudo_local`. If no local file exists, copy the template to `/etc/pam.d/sudo_local` with its permissions and uncomment the Touch ID line there. Preserve existing local rules.

```text
auth sufficient pam_tid.so
```

The 2022 shortcut was to edit `/etc/pam.d/sudo` directly. An OS update can overwrite it. Keep the password fallback and an existing administrator session open while testing `sudo -k` followed by `sudo -v` in another terminal. [Original Terminal tips](https://www.youtube.com/watch?v=qOrlYzqXPa8)
