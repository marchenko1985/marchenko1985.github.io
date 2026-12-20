# text to speech

Usually, when I need some oversimplified text to speech, good old:

```bash
say "Hello World"
```

is good, enough

If, there is need for something similar in web we may use

```js
speechSynthesis.speak(new SpeechSynthesisUtterance('Hello World'))
```

But, if you need more than few words, you will quickly realize that built in tools are kind of now good enough

I have played with few available text to speech apis but they all are not good enough as well

Here is an example I have ended up so far

## Murf

`murf.ps1`

```powershell
$style = @(
  "Promo",
  "Narration",
  "Newscast Formal",
  "Meditative",
  "Sad",
  "Angry",
  "Conversational",
  "Newscast Casual",
  "Furious",
  "Sorrowful",
  "Terrified",
  "Inspirational"
) | Get-Random

$notification = "Processed 1000 items ins 05:23:05. Go check out results."

$res = Invoke-RestMethod -Method Post -Uri "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash-lite:generateContent?key=$($env:GEMINI_API_KEY)" -ContentType "application/json" -Body (ConvertTo-Json -Depth 100 -InputObject @{
    contents          = @(
      @{
        role  = "user"
        parts = @(
          @{
            text = $notification
          }
        )
      }
    )
    systemInstruction = @{
      parts = @(
        @{
          text = "You will receive an event message. Your goal is to rewrite it in human friendly short message that will be passed via text to speech, using $style style. Output message max length is 250."
        }
      )
    }
    generationConfig  = @{
      temperature      = 1
      topK             = 40
      topP             = 0.95
      maxOutputTokens  = 300
      responseMimeType = "text/plain"
    }
  })

$notification = $res.candidates[0].content.parts[0].text

$res = Invoke-RestMethod -Method Post -Uri "https://api.murf.ai/v1/speech/generate" -ContentType "application/json" -Headers @{ "api-key" = $env:MURF_API_KEY } -Body (ConvertTo-Json -Depth 100 -InputObject @{
    voiceId                 = "en-US-natalie"
    style                   = $style
    text                    = $notification
    rate                    = 0
    pitch                   = 0
    sampleRate              = 48000
    format                  = "MP3"
    channelType             = "MONO"
    pronunciationDictionary = @{}
    encodeAsBase64          = $false
    variation               = 1
    audioDuration           = 0
    modelVersion            = "GEN2"
    multiNativeLocale       = "en-US"
  })

Invoke-WebRequest -Uri $res.audioFile -OutFile "notification.mp3"
file notification.mp3
afplay notification.mp3
Remove-Item murf.mp3
```

<audio controls src="murf.mp3"></audio>

Note: there are free plans in both Geminni and Murft, which is quite perfect if you do not need call it often

## OpenAI

Just got an notification about [openai.fm](https://www.openai.fm) which does also performs quite well

[Full example `openai.ps1`](openai.ps1)

<audio controls src="openai.mp3"></audio>

## Sesame

This one is probably most promesing at the moment of writing, but there is no api yet
