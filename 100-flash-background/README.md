# Filling a Flash stage with a background image without stretching it

The goal was the desktop wallpaper effect. Keep the image proportions, fill the stage and let the edges fall outside the viewport. On the web today the equivalent is `background-size: cover` with `background-position: center`.

The original ActionScript 3 example read the `bg` FlashVar and fell back to `bg.jpg`. The archived version inverted the aspect ratio for portrait images. The same calculation works for either orientation if you keep the original dimensions and choose the larger of the two scale factors.

```actionscript
stage.scaleMode = StageScaleMode.NO_SCALE;
stage.align = StageAlign.TOP_LEFT;

var loader:Loader = new Loader();
var bg:String = root.loaderInfo.parameters.bg;
if (!bg) bg = "bg.jpg";
var originalWidth:Number;
var originalHeight:Number;
loader.contentLoaderInfo.addEventListener(Event.COMPLETE, loaded);
loader.load(new URLRequest(bg));

function loaded(event:Event):void {
    addChildAt(loader, 0);
    originalWidth = loader.width;
    originalHeight = loader.height;
    stage.addEventListener(Event.RESIZE, resizeBackground);
    resizeBackground();
}

function resizeBackground(event:Event = null):void {
    var scale:Number = Math.max(stage.stageWidth / originalWidth,
                                stage.stageHeight / originalHeight);
    loader.scaleX = loader.scaleY = scale;
    loader.x = (stage.stageWidth - loader.width) / 2;
    loader.y = (stage.stageHeight - loader.height) / 2;
}
```

[Original Flash project](bg.zip). The browser plugin has since been retired.
