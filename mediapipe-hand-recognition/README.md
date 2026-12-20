# Track fingertips in a browser with MediaPipe Hand Landmarker

MediaPipe returns 21 landmarks per hand. In the [browser example](index.html.txt), `detectForVideo` takes a camera frame and an increasing timestamp in milliseconds. The drawing loop connects the joints, marks five fingertips in blue and highlights the index fingertip in orange.

```javascript
const tips = [4, 8, 12, 16, 20].map(i => landmarks[i]);
const indexTip = landmarks[8];
const x = indexTip.x * canvas.width;
const y = indexTip.y * canvas.height;
```

Coordinates are normalized. Match the canvas aspect ratio to the video and mirror both layers together. Only read the points when a hand is present.

![Hand skeleton and fingertip overlays on the camera feed](screenshot.png)

Save the example as `index.html` and serve it on localhost or HTTPS for camera access. The browser downloads the model before inference. See the [project settings](dependencies.txt) and [MediaPipe guide](https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker/web_js).
