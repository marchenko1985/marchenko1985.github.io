# OpenAI PowerShell Function Calls

Short note of how OpenAI can be used with Tools (similar to Llama tools)

## How it works

Side by side with prompt, we are going to pass tools definition in jsonschema format

So if usual request looks like this:

`hello.ps1`

```powershell
$res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers @{"Content-Type" = "application/json"; "Authorization" = "Bearer $($env:OPENAI_API_KEY)" } -Body (ConvertTo-Json -Depth 100 -InputObject @{
    model             = "gpt-4o"
    input             = @(
      @{
        role    = "system"
        content = @(
          @{
            type = "input_text"
            text = "You are assistant"
          }
        )
      },
      @{
        role    = "user"
        content = @(
          @{
            type = "input_text"
            text = "Hello"
          }
        )
      }
    )
    text              = @{
      format = @{
        type = "text"
      }
    }
    temperature       = 1
    max_output_tokens = 2048
    top_p             = 1
    store             = $true
  })

$res.output | ConvertTo-Json -Depth 100
```

and response is:

```json
{
  "type": "message",
  "id": "msg_67dd6e5b3bc08192ae7416b7916c587a034d4d1feea88755",
  "status": "completed",
  "role": "assistant",
  "content": [
    {
      "type": "output_text",
      "text": "Hi there! How can I assist you today?",
      "annotations": []
    }
  ]
}
```

All we need to do is to pass tools definitions like so:

`weather.ps1`

```powershell
$res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers @{"Content-Type" = "application/json"; "Authorization" = "Bearer $($env:OPENAI_API_KEY)" } -Body (ConvertTo-Json -Depth 100 -InputObject @{
    model             = "gpt-4o"
    input             = @(
      @{
        role    = "system"
        content = @(
          @{
            type = "input_text"
            text = "You are weather assistant"
          }
        )
      },
      @{
        role    = "user"
        content = @(
          @{
            type = "input_text"
            text = "What is the weather in Kiev?"
          }
        )
      }
    )
    text              = @{
      format = @{
        type = "text"
      }
    }
    tools             = @(
      @{
        type        = "function"
        name        = "get_weather"
        description = "Determine weather in my location"
        parameters  = @{
          type                 = "object"
          properties           = @{
            location = @{
              type        = "string"
              description = "The city and state e.g. San Francisco, CA"
            }
            unit     = @{
              type = "string"
              enum = @("c", "f")
            }
          }
          additionalProperties = $false
          required             = @("location", "unit")
        }
        strict      = $true
      }
    )
    temperature       = 1
    max_output_tokens = 2048
    top_p             = 1
    store             = $true
  })

$res.output | ConvertTo-Json -Depth 100
```

and output will be:

```json
{
  "type": "function_call",
  "id": "fc_67dd6eeb077c8192ae4b5cb3ea34879e0c5ae11b9c2089fb",
  "call_id": "call_M6vaQLRWeHenyuvLtsTgZhOK",
  "name": "get_weather",
  "arguments": "{\"unit\":\"c\",\"location\":\"Kiev, Ukraine\"}",
  "status": "completed"
}
```

Note how different it is, it is not an text message anymore, but rather function fall

It is our job to perform this call and pass result back to the model, so it can form the response

Lets pretend that weather api give us response:

```json
{ "temperature": 5 }
```

We pass this back to the model so it can form human readable response like so:

`weather2.ps1`

```powershell
$res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers @{"Content-Type" = "application/json"; "Authorization" = "Bearer $($env:OPENAI_API_KEY)" } -Body (ConvertTo-Json -Depth 100 -InputObject @{
    model             = "gpt-4o"
    input             = @(
      @{
        role    = "system"
        content = @(
          @{
            type = "input_text"
            text = "You are weather assistant"
          }
        )
      },
      @{
        role    = "user"
        content = @(
          @{
            type = "input_text"
            text = "What is the weather in Kiev?"
          }
        )
      },
      # append previous response as is
      @{
        type      = "function_call"
        id        = "fc_67dd6eeb077c8192ae4b5cb3ea34879e0c5ae11b9c2089fb"
        call_id   = "call_M6vaQLRWeHenyuvLtsTgZhOK"
        name      = "get_weather"
        arguments = "{`"unit`":`"c`",`"location`":`"Kiev, Ukraine`"}"
        status    = "completed"
      },
      # as well as function call response
      @{
        type    = "function_call_output"
        call_id = "call_M6vaQLRWeHenyuvLtsTgZhOK" # keep track of the call_id
        output  = "{`"temperature`":5}"
      }
    )
    text              = @{
      format = @{
        type = "text"
      }
    }
    tools             = @(
      @{
        type        = "function"
        name        = "get_weather"
        description = "Determine weather in my location"
        parameters  = @{
          type                 = "object"
          properties           = @{
            location = @{
              type        = "string"
              description = "The city and state e.g. San Francisco, CA"
            }
            unit     = @{
              type = "string"
              enum = @("c", "f")
            }
          }
          additionalProperties = $false
          required             = @("location", "unit")
        }
        strict      = $true
      }
    )
    temperature       = 1
    max_output_tokens = 2048
    top_p             = 1
    store             = $true
  })

$res.output | ConvertTo-Json -Depth 100
```

model will recognize conversation history, function call and its response, and form following:

```json
{
  "type": "message",
  "id": "msg_67dd705b92ec8192a1f0149080dda4e50c5ae11b9c2089fb",
  "status": "completed",
  "role": "assistant",
  "content": [
    {
      "type": "output_text",
      "text": "The current temperature in Kiev, Ukraine is 5°C.",
      "annotations": []
    }
  ]
}
```

## MacOS manage Music and Volume with OpenAI via PowerShell

As example, lets built an bot that will manage MacOS Music and Volue

Our functions are:

**get current volume level**

```bash
osascript -e "output volume of (get volume settings)"
```

**set volume level**

```bash
osascript -e "set volume output volume 50"
```

**mute**

```bash
osascript -e "set volume with output muted"
```

**unmute**

```bash
osascript -e "set volume without output muted"
```

**player state**

```bash
osascript -e 'tell application "Music" to player state'
```

**next song**

```bash
osascript -e 'tell application "Music" to next track'
```

**previous song**

```bash
osascript -e 'tell application "Music" to previous track'
```

**play/pause**

```bash
osascript -e 'tell application "Music" to playpause'
```

**stop**

```bash
osascript -e 'tell application "Music" to stop'
```

**get current song name**

```bash
osascript -e 'tell application "Music" to name of current track'
```

Here is an example with tool definitions:

[Full example `song.ps1`](song.ps1)

it will respond with:

```json
{
  "type": "function_call",
  "id": "fc_67dd7920cf2c819298b39b3ff3e79c6d002defc744541390",
  "call_id": "call_52fbENg733i3fGx3x0hmirnn",
  "name": "get_current_song_name",
  "arguments": "{}",
  "status": "completed"
}
```

our job now is to call script:

```pwsh
$result = osascript -e 'tell application "Music" to name of current track'
```

and pass it back to the model

[Full example `song2.ps1`](song2.ps1)

response will be something like:

```json
{
  "type": "message",
  "id": "msg_67dd79c35a24819298f019f942b5c1ce002defc744541390",
  "status": "completed",
  "role": "assistant",
  "content": [
    {
      "type": "output_text",
      "text": "The current song playing is \"Maria (I Like It Loud).\"",
      "annotations": []
    }
  ]
}
```

and now it is time to combine everything together

[Full example `demo.ps1`](demo.ps1)

And here is transcript:

```log
Enter message: is music playing?
No, the music is currently stopped.
Enter message: start it
The music has been started.
Enter message: make it louder
I've increased the volume to 35%.
Enter message: play next song
The next song is now playing.
Enter message: what song is that?
The current song playing is "Statement."
```

And technically you can do almost anything with such approach, and imagine what can be done if you add text to speech on top

To see, what other osascript script available open `Script Editor.app` and from `File` menu choose `Open Dictionary...` - popup with all possible and impossible applications will be shown, just choose one you want to play with and scrip editor will show you what's available.
