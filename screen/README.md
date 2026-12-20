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
