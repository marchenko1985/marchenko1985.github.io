# Detach and resume a named GNU Screen session

Start the job inside a named session so a disconnected terminal does not stop it. To leave it running, press Ctrl+A, release both keys, then press D.

```bash
screen -S import
# After detaching, from the outer shell
screen -ls
screen -r import
```

If `screen -ls` reports Attached because another terminal is still connected, `screen -d -r import` detaches that display and attaches here. Confirm the session first. Use the full PID.name if several names match. Inside Screen, `echo "$STY"` normally identifies the session.

To finish, exit the shells after their jobs complete. `screen -S import -X quit` closes the entire session including its other windows and can terminate running jobs.

## Tell sessions apart in Bash

In a later setup I wanted to see which remote session I was typing in. GNU Screen set `STY` to a value like `1538.demo.test`. Strip only the first prefix so a dot in the session name survives. My older `cut -d. -f2` command lost the final `.test`.

```bash
if [[ -n ${STY:-} ]]; then
  session=${STY#*.}
  if [[ $session =~ ^[a-zA-Z0-9_.-]+$ ]]; then
    PS1="($session) $PS1"
    printf '\033]2;REMOTE: [%s]\007' "$session"
  fi
fi
```

Put this after the prompt setup in `~/.bashrc` for interactive Bash shells. If you use a login shell, make sure `~/.bash_profile` sources that file. The prompt works even if the terminal ignores the title escape sequence. To detach from a second terminal without stopping the job, run `screen -d import`.
