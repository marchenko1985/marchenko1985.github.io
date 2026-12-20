# Import movies into Notion with PowerShell

Each movie is a page. The database schema determines the shape of each property, while the body of the page consists of child blocks. This example uses Notion API version `2022-06-28`. Newer versions separate databases and data sources.

Create a [Notion integration](https://www.notion.so/profile/integrations), grant it access to the database through Connections and set `NOTION` in the environment. Search the objects the integration can see, then assign the matching ID to `$databaseId`.

```powershell
Invoke-RestMethod -Method Post "https://api.notion.com/v1/search" -Headers @{ Authorization = "Bearer $($env:NOTION)"; "Notion-Version" = "2022-06-28" } -ContentType "applicaion/json" -Body (ConvertTo-Json -Depth 100 -InputObject @{
  query = ""
  filter = @{
    property = "object"
    value = "database"
  }
}) | Select-Object -ExpandProperty results | Where-Object object -EQ "database" | Select-Object id, @{n="title";e={ $_.title.plain_text }}
```

Create Title (title), Genres (multi-select), Rating and Year (numbers), Poster (files) and Overview (rich text). Try one insert before importing a collection.

```powershell
Invoke-RestMethod -Method Post "https://api.notion.com/v1/pages" -Headers @{ Authorization = "Bearer $($env:NOTION)"; "Notion-Version" = "2022-06-28" } -ContentType "application/json" -Body (ConvertTo-Json -Depth 100 -InputObject @{
    parent     = @{ database_id = "$databaseId" }
    properties = @{
      Title    = @{ title = @(@{ text = @{ content = "Inception" } }) }
      Genres   = @{ multi_select = @( @{ name = "Sci-Fi" }, @{ name = "Thriller" } ) }
      Rating   = @{ number = 8.8 }
      Year     = @{ number = 2010 }
      Overview = @{ rich_text = @(@{ text = @{ content = "A thief who steals corporate secrets through dream-sharing tech is given the inverse task of planting an idea." } }) }
      Poster   = @{ files = @( @{ type = "external"; name = "poster.jpg"; external = @{ url = "https://image.tmdb.org/t/p/w500/xlaY2zyzMfkhk0HSC5VUwzoZPU1.jpg" } } ) }
    }
  })
```

## Import a sample

Set `TMDB` to a TMDB read token. The popular and top-rated lists can overlap. Deduplicate by movie ID before using this beyond a demo. Rerunning the import creates more pages.

```powershell
$genres = Invoke-RestMethod "https://api.themoviedb.org/3/genre/movie/list?language=en" -Headers @{ Authorization = "Bearer $($env:TMDB)" } | Select-Object -ExpandProperty genres
$movies = @()
$movies += Invoke-RestMethod "https://api.themoviedb.org/3/movie/popular?language=en-US&page=1" -Headers @{ Authorization = "Bearer $($env:TMDB)" } | Select-Object -ExpandProperty results | Select-Object title, overview, @{n = 'poster'; e = { "https://image.tmdb.org/t/p/w500$($_.poster_path)" } }, @{n = 'rating'; e = { $_.vote_average } }, @{n = 'year'; e = { [int]$_.release_date.Substring(0, 4) } }, @{n = 'genres'; e = { $_.genre_ids | ForEach-Object { $genres | Where-Object id -eq $_ | Select-Object -ExpandProperty name } } }
$movies += Invoke-RestMethod "https://api.themoviedb.org/3/movie/top_rated?language=en-US&page=1" -Headers @{ Authorization = "Bearer $($env:TMDB)" } | Select-Object -ExpandProperty results | Select-Object title, overview, @{n = 'poster'; e = { "https://image.tmdb.org/t/p/w500$($_.poster_path)" } }, @{n = 'rating'; e = { $_.vote_average } }, @{n = 'year'; e = { [int]$_.release_date.Substring(0, 4) } }, @{n = 'genres'; e = { $_.genre_ids | ForEach-Object { $genres | Where-Object id -eq $_ | Select-Object -ExpandProperty name } } }
$movies | ConvertTo-Json -Depth 10 | Out-File movies.json
```

```powershell
$movies = Get-Content movies.json | ConvertFrom-Json
foreach ($movie in $movies) {
  Invoke-RestMethod -Method Post "https://api.notion.com/v1/pages" -Headers @{ Authorization = "Bearer $($env:NOTION)"; "Notion-Version" = "2022-06-28" } -ContentType "application/json" -Body (ConvertTo-Json -Depth 100 -InputObject @{
      parent     = @{ database_id = "$databaseId" }
      properties = @{
        Title    = @{ title = @(@{ text = @{ content = $movie.title } }) }
        Genres   = @{ multi_select = @($movie.genres | ForEach-Object { @{ name = $_ } }) }
        Rating   = @{ number = $movie.rating }
        Year     = @{ number = $movie.year }
        Overview = @{ rich_text = @(@{ text = @{ content = $movie.overview } }) }
        Poster   = @{ files = @( @{ type = "external"; name = "poster.jpg"; external = @{ url = $movie.poster } } ) }
      }
    })
}
```

## Query by genre and year

This reads one page of results. For more, pass `next_cursor` as `start_cursor` while `has_more` is true.

```powershell
Invoke-RestMethod -Method Post "https://api.notion.com/v1/databases/$databaseId/query" -Headers @{ Authorization = "Bearer $($env:NOTION)"; "Notion-Version" = "2022-06-28" } -ContentType "application/json" -Body (ConvertTo-Json -Depth 100 -InputObject @{
    filter = @{
      and = @(
        @{
          property     = "Genres"
          multi_select = @{
            contains = "Action"
          }
        }
        @{
          property = "Year"
          number   = @{
            greater_than = 2020
          }
        }
      )
    }
  }) | Select-Object -ExpandProperty results | Select-Object @{n='title';e={ $_.Properties.Title.title.plain_text }}, @{n='year';e={ $_.Properties.Year.number }}, @{n='genres';e={ $_.Properties.Genres.multi_select | Select-Object -ExpandProperty name }}
```

## Put content below the properties

The [page creation example](children.ps1) adds a paragraph, a heading and an image in the same request. For an existing page, use its page ID for reads or updates. Setting `archived` to true on that page moves it to the trash.
