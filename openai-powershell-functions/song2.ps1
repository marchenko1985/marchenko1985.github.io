$res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers @{"Content-Type" = "application/json"; "Authorization" = "Bearer $($env:OPENAI_API_KEY)" } -Body (ConvertTo-Json -Depth 100 -InputObject @{
    model             = "gpt-4o"
    input             = @(
      @{
        role    = "system"
        content = @(
          @{
            type = "input_text"
            text = "You are home assistant capable of changing volume level and control music player"
          }
        )
      },
      @{
        role    = "user"
        content = @(
          @{
            type = "input_text"
            text = "What song is playing now?"
          }
        )
      },
      # pass previous response as is
      @{
        type      = "function_call"
        id        = "fc_67dd7920cf2c819298b39b3ff3e79c6d002defc744541390"
        call_id   = "call_52fbENg733i3fGx3x0hmirnn"
        name      = "get_current_song_name"
        arguments = "{}"
        status    = "completed"
      },
      # as well as function call response
      @{
        type    = "function_call_output"
        call_id = "call_52fbENg733i3fGx3x0hmirnn" # keep track of the call_id
        output  = "{`"song_name`":`"Maria (I Like It Loud)`"}"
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
    temperature       = 1
    max_output_tokens = 2048
    top_p             = 1
    store             = $true
  })

$res.output | ConvertTo-Json -Depth 100
