# Schedule a PowerShell task with a macOS LaunchAgent

I wanted a per-user task that ran at login and at 14:00 on Mondays and Fridays. Save this as `~/Library/LaunchAgents/sample.plist` after replacing the executable and user paths. Create the working and log directories first.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
  <dict>
    <key>Label</key>
    <string>sample</string>

    <!-- survive restarts -->
    <key>RunAtLoad</key>
    <true/>

    <key>ProgramArguments</key>
    <array>
      <string>/usr/local/bin/pwsh</string>
      <string>/Users/example/Desktop/sample/sample.ps1</string>
    </array>
    <key>WorkingDirectory</key>
    <string>/Users/example/Desktop/sample</string>

    <key>EnvironmentVariables</key>
    <dict>
      <key>FOO</key>
      <string>bar</string>
    </dict>

    <key>StartCalendarInterval</key>
    <array>
      <dict>
        <key>Weekday</key>
        <integer>1</integer>        <!-- Monday -->
        <key>Hour</key>
        <integer>14</integer>
        <key>Minute</key>
        <integer>0</integer>
      </dict>
      <dict>
        <key>Weekday</key>
        <integer>5</integer>        <!-- Friday -->
        <key>Hour</key>
        <integer>14</integer>
        <key>Minute</key>
        <integer>0</integer>
      </dict>
    </array>

    <key>StandardOutPath</key>
    <string>/Users/example/Desktop/sample/sample.log</string>

    <key>StandardErrorPath</key>
    <string>/Users/example/Desktop/sample/sample.log</string>
  </dict>
</plist>
```

A LaunchAgent does not inherit your interactive shell startup files. Use absolute paths in `ProgramArguments` and specify required environment variables. Each argument gets its own string. `RunAtLoad` also runs when you load the agent manually.

```bash
file="$HOME/Library/LaunchAgents/sample.plist"
domain="gui/$(id -u)"
plutil -lint "$file"
launchctl bootstrap "$domain" "$file"
launchctl print "$domain/sample"
```

To trigger one run use `launchctl kickstart "$domain/sample"`. The service target ends with the Label, unlike the plist path used to bootstrap. Check the last exit status and logs. A scheduled job can be loaded with no current PID. Use `launchctl bootout "$domain/sample"` before reloading an edited definition. For long-lived services consider `KeepAlive` separately. It can turn a one-shot task into a restart loop.
