# Handle Responses API function calls in a PowerShell loop

I tried a macOS assistant that could read the current song and control playback. The model receives tool descriptions. PowerShell executes only the specific operations that I implement.

For example, this returns the output volume for one `function_call` item from `$response.output`. Keep the model output in the conversation before appending tool results.

```powershell
$conversation += @($response.output)
foreach ($call in $response.output) {
    if ($call.type -ne 'function_call') { continue }
    if ($call.name -ne 'get_volume_level') { throw 'Unsupported tool' }
    $volume = osascript -e 'output volume of (get volume settings)'
    if ($LASTEXITCODE -ne 0) { throw 'Could not read volume' }
    $conversation += @{
        type = 'function_call_output'
        call_id = $call.call_id
        output = ConvertTo-Json -Compress -InputObject @{ level = [int]$volume }
    }
}
```

On the next request send that conversation and the tool definitions. Use `call_id` to associate each result with its request. Stop once the model returns the answer. Bound the tool loop and handle multiple calls, failures and cancellation explicitly.

The [song example](song.ps1) and [follow-up](song2.ps1) led to a [Music and volume demo](demo.ps1). That prototype assumes one tool call at a time and changes real playback settings. The revised setter validates integer levels from 0 to 100 before invoking AppleScript. Keep the commands fixed and treat model arguments as untrusted input. Use the [handoff example](../openai-powershell-agents/README.md) to change the set of tools available to the next turn.
