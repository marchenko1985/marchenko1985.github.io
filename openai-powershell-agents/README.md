# Implement a model handoff in PowerShell with the Responses API

I wanted to keep an airline support conversation while narrowing the tools available at each turn. A triage agent chose between FAQ and seat booking. The handoff was a [function call](../openai-powershell-functions/README.md) that changed the active instructions and tools in my PowerShell loop.

1. The model returned `transfer_to_seat_booking_agent` with a call ID. Preserve the response output items in conversation order.
2. Match the function name against the allowed transitions for the current agent. Set the active agent to seat booking and append a matching result.

```json
{
  "type": "function_call_output",
  "call_id": "call_example",
  "output": "{\"assistant\":\"seat_booking\"}"
}
```

3. Send the updated conversation with the seat agent’s instructions and tools. Keep that state while the user supplies a confirmation number. Route unrelated requests back to triage.
4. A successful transfer only changes who handles the next turn. It does not change a reservation. The application must authorize an actual seat update and check its result separately.

The [first handoff](hello2.ps1), [scripted customer support conversation](playground.ps1) and [interactive version](interactive.ps1) illustrate the mechanism. They call a live model if configured. I would cap the number of transitions and stop on an unknown call or repeated loop. This reproduces a handoff pattern without depending on the Agents SDK.
