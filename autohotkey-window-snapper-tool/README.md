# Snap the active window to an asymmetric grid with AutoHotkey

WinSnapper reserves a wide left area for a browser and a narrower right area for another tool. I wanted roughly two thirds of the screen on the left with a preferred width of 1024 px. The [AutoHotkey v1 script](WinSnapper.ahk.txt) checks whether a window can be resized before moving it.

Hold **Ctrl + Windows** and press one of these keys.

| Keys | Destination |
|---|---|
| Insert / Delete | Top left / bottom left |
| Home / End | Top / bottom |
| Page Up / Page Down | Top right / bottom right |
| Left / Right | Left / right region |
| Up / Down | Toggle maximize / center |

The [video](https://www.youtube.com/watch?v=pvD6S7mqsR4) shows the intended behavior. Check monitor offsets and taskbar placement before reusing the original coordinate calculations on a multi-monitor desktop. [Original source](https://github.com/mac2000/WinSnapper/blob/master/WinSnapper.ahk).
