# Run Docker commands without sudo on Linux

If the rootful Docker daemon uses the `docker` group, append the current user to it. The `-a` preserves existing groups.

```bash
sudo usermod -aG docker "$USER"
```

Sign out and back in, then check `id -nG` and `docker info`. Membership effectively grants root privileges on the host. Consider rootless Docker if that is too much access.
