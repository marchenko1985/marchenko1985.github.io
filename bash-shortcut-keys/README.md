# Bash shortcuts for editing a command and resuming paused output

If a terminal suddenly stops showing output after **Ctrl+S**, try **Ctrl+Q**. This is terminal flow control when enabled. The foreground process may still be running.

These editing keys assume Bash with Readline’s Emacs bindings.

| Keys | Action |
|---|---|
| Ctrl+A / Ctrl+E | Start / end of line |
| Ctrl+K / Ctrl+U | Cut to the end / beginning |
| Ctrl+Y | Paste the last cut |
| Ctrl+X then Ctrl+X | Exchange cursor and mark |
| Alt+B / Alt+F | Move back / forward one word |
| Alt+D | Cut to the end of the word |
| Ctrl+R / Ctrl+G | Search history backward / cancel search |
| Ctrl+L | Clear and redraw the screen |

**Ctrl+C** normally sends an interrupt. **Ctrl+Z** suspends the foreground job on a shell with job control. Use `fg` to resume it.
