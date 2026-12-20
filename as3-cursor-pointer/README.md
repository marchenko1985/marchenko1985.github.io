# Showing a hand cursor over an ActionScript 3 MovieClip

For a clickable `MovieClip`, enable button behavior and the hand cursor together.

```actionscript
myMC.buttonMode = true;
myMC.useHandCursor = true;
```

If the cursor changes when it moves over a child label, set `myMC.mouseChildren = false` only if the children do not need their own mouse events.
