# Split an MKV recording into silent video, mix, microphone and desktop audio

My recording had three audio tracks. I wanted the mix and the two sources separately so I could use the microphone without the desktop sound. Check the track order before assigning filenames.

```bash
ffprobe -v error -show_entries stream=index,codec_type,codec_name:stream_tags=title recording.mkv
```

For a recording with H.264 video and three AAC streams in mix, mic, desktop order, one FFmpeg process can write all four files.

```bash
ffmpeg -n -i recording.mkv \
  -map 0:v:0 -c copy video.mp4 \
  -map 0:a:0 -c copy mix.aac \
  -map 0:a:1 -c copy mic.aac \
  -map 0:a:2 -c copy desktop.aac
```

In `0:a:1` the first zero selects the input and the final one selects its second **audio** stream. That can be stream number 2 in the full file. Each output gets its own mapping and codec options. The MP4 is silent because only video was mapped. `-n` prevents overwriting existing files.

The May 2021 command called the tracks `all`, `mic` and `desk`. Those names describe that recording. FFmpeg cannot separate a single mixed track this way. If the audio is Opus, for example, copy it to a compatible container such as `.mka` or encode it to AAC.

I checked the adapted command on a synthetic MKV with three distinct tones. Each extracted file decoded to the same PCM samples as its corresponding input track.

## Why another recording used 0:2 for the microphone

A second command in my archive extracted video, microphone and desktop audio, skipping the mix. It used absolute stream indices. For the example above the two columns select the same streams.

| Stream | Absolute | By type |
|---|---|---|
| Video | `0:0` | `0:v:0` |
| Mix | `0:1` | `0:a:0` |
| Microphone | `0:2` | `0:a:1` |
| Desktop | `0:3` | `0:a:2` |

Insert a subtitle track before the audio and the absolute indices shift. The audio ordinals stay the same. Neither convention tells you which source is the microphone if the recorder changes the audio order. The second command also omitted `-c copy`, so FFmpeg could re-encode the tracks even though the filenames matched.
