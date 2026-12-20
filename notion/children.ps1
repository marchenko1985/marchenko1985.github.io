Invoke-RestMethod -Method Post "https://api.notion.com/v1/pages" -Headers @{ Authorization = "Bearer $($env:NOTION)"; "Notion-Version" = "2022-06-28" } -ContentType "application/json" -Body (ConvertTo-Json -Depth 100 -InputObject @{
    parent     = @{ database_id = "$databaseId" }
    properties = @{
      Title    = @{ title = @(@{ text = @{ content = "Children2" } }) }
      Genres   = @{ multi_select = @( @{ name = "Sci-Fi" }, @{ name = "Thriller" } ) }
      Rating   = @{ number = 8.8 }
      Year     = @{ number = 2010 }
      Overview = @{ rich_text = @(@{ text = @{ content = "A thief who steals corporate secrets through dream-sharing tech is given the inverse task of planting an idea." } }) }
      Poster   = @{ files = @( @{ type = "external"; name = "poster.jpg"; external = @{ url = "https://image.tmdb.org/t/p/w500/74hLDKjD5aGYOotO6esUVaeISa2.jpg" } } ) }
    }
    children   = @(
      @{
        object    = "block"
        type      = "paragraph"
        paragraph = @{
          rich_text = @(
            @{
              type = "text"
              text = @{
                content = "A thief who steals corporate secrets through dream-sharing tech is given the inverse task of planting an idea."
              }
            }
          )
        }
      },
      # header
      @{
        object    = "block"
        type      = "heading_2"
        heading_2 = @{
          rich_text = @(
            @{
              type = "text"
              text = @{
                content = "Children"
              }
            }
          )
        }
      }
      # image
      @{
        object = "block"
        type   = "image"
        image  = @{
          type     = "external"
          external = @{
            url = "https://image.tmdb.org/t/p/w500/74hLDKjD5aGYOotO6esUVaeISa2.jpg"
          }
        }
      }
    )
  })
