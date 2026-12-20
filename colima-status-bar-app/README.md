# Show Colima status in the macOS menu bar

I wanted to see whether Colima was running without opening Terminal. The [SwiftUI prototype](ColimaMenuApp.swift) uses `MenuBarExtra` on macOS 13 and a button that runs `colima start` or `colima stop`. The menu disables the button while the command is running.

![Colima menu bar control](statusbar.png)

The first problem was `colima not found`. A GUI app did not inherit my terminal’s PATH. Running the shell with `-l` loaded my login profile. For a fixed tool I would point `Process.executableURL` at the actual Colima binary and pass arguments as an array. Test both Intel and Apple Silicon installations.

- Set `LSUIElement` (Application is agent) to hide the Dock icon. [Info settings](applicationagent.png)
- My local build ran outside the [App Sandbox](appsandbox.png). The [user script sandbox](userscriptsandboxing.png) is a build setting and does not grant runtime access to shell tools. Distribution needs a separate entitlement review.
- The prototype parsed the English status message and toggled a Boolean. Check the process exit status and re-read `colima status` after a command or when reopening the menu. Drain stdout and stderr off the UI thread to avoid freezing on a slow start.

[Colima](https://github.com/abiosoft/colima) · [MenuBarExtra example](https://sarunw.com/posts/swiftui-menu-bar-app/)
