$tools = @(
  @{
    type        = "function"
    name        = "mute_volume"
    description = "Mute volume"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "unmute_volume"
    description = "Unmute volume"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "get_volume_level"
    description = "Retrieve current volume level"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "set_volume_level"
    description = "Set volume level"
    parameters  = @{
      type                 = "object"
      properties           = @{
        level = @{
          type    = "number"
          minimum = 0
          maximum = 100
        }
      }
      additionalProperties = $false
      required             = @("level")
    }
  },
  @{
    type        = "function"
    name        = "get_player_state"
    description = "Retrieve state of the player, e.g. playing, paused, stopped"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "play_next_song"
    description = "Play next song"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "play_previous_song"
    description = "Play previous song"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "player_toggle_play_pause"
    description = "Play/pause toggler"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "player_stop"
    description = "Stop player"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  },
  @{
    type        = "function"
    name        = "get_current_song_name"
    description = "Get current song name"
    parameters  = @{
      type                 = "object"
      properties           = @{}
      required             = @()
      additionalProperties = $false
    }
  }
)

$conversation = @(
  @{
    role    = "system"
    content = @(
      @{
        type = "input_text"
        text = "You are home assistant capable of changing volume level and control music player"
      }
    )
  }
)

$prompt = $true
while ($true) {
  if ($prompt) {
    $message = Read-Host "Enter message"
    if (-not $message -or $message.ToLower() -eq "exit" -or $message.ToLower() -eq "quit") {
      Write-Host "Bye!"
      break
    }

    $conversation += @{
      role    = "user"
      content = $message
    }
    $prompt = $false
  }

  $res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers @{"Content-Type" = "application/json"; "Authorization" = "Bearer $($env:OPENAI_API_KEY)" } -Body (ConvertTo-Json -Depth 100 -InputObject @{
      model             = "gpt-4o"
      input             = $conversation
      text              = @{
        format = @{
          type = "text"
        }
      }
      tools             = $tools
      temperature       = 1
      max_output_tokens = 2048
      top_p             = 1
      store             = $true
    })

  $conversation += $res.output

  if ($res.output.type -eq "message") {
    Write-Host $res.output.content[0].text
    $prompt = $true
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "mute_volume") {
    osascript -e "set volume with output muted"
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"success`":true}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "unmute_volume") {
    osascript -e "set volume without output muted"
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"success`":true}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "get_volume_level") {
    $result = [int](osascript -e "output volume of (get volume settings)")
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"level`":$result}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "set_volume_level") {
    $level = $res.output.arguments | ConvertFrom-Json | Select-Object -ExpandProperty level
    if ($level -isnot [long] -and $level -isnot [int]) { throw 'Expected an integer level' }
    if ($level -lt 0 -or $level -gt 100) { throw 'Expected a level from 0 to 100' }
    osascript -e "set volume output volume $level"
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"success`":true}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "get_player_state") {
    $result = osascript -e 'tell application "Music" to player state'
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"state`":`"$result`"}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "play_next_song") {
    osascript -e 'tell application "Music" to next track'
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"success`":true}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "play_previous_song") {
    osascript -e 'tell application "Music" to previous track'
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"success`":true}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "player_toggle_play_pause") {
    osascript -e 'tell application "Music" to playpause'
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"success`":true}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "player_stop") {
    osascript -e 'tell application "Music" to stop'
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = "{`"success`":true}"
    }
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "get_current_song_name") {
    $result = osascript -e 'tell application "Music" to name of current track'
    $conversation += @{
      type    = "function_call_output"
      call_id = $res.output.call_id
      output  = $result
    }
  }
}
