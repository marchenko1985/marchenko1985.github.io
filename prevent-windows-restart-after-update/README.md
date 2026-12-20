# Defer automatic restarts for logged-in users after scheduled Windows updates

On my 2014 Windows installation I opened `gpedit.msc` and navigated to **Computer Configuration → Administrative Templates → Windows Components → Windows Update**.

I enabled **No auto-restart with logged on users for scheduled automatic updates installations**. The separate **Re-prompt for restart with scheduled installations** setting let me postpone the reminder by up to 1,440 minutes.

I used `gpupdate /force` to refresh policy and `rsop.msc` to check the resulting settings. These policies applied to scheduled installations with a user logged in. They did not remove the need to restart. Check the active update policy and schedule a reboot on managed machines.
