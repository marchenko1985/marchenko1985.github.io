# OpenAI Agents SDK via PowerShell

After figuring out how to use [functions](/openai-powershell-functions/)

It is time to play with Agents

Key idea here is that we can not pass bazillion of tools into the model, and need to find some way to split them into chunks.

There is an [customer_service](https://github.com/openai/openai-agents-python/blob/main/examples/customer_service/main.py) example which does exactly this

If you play little bit with code and put few print statements here and ther, you may get full log of requests which will be something like [this](log.txt)

## How does it work?

At the top level we have **Triage Agent** its job is to decide to which other agent user message should be sent

We are achieving this by passing corresponding instructions and tool definitions

Here is an brief exapmle:

`hello.ps1`

```powershell
$headers = @{ Authorization = "Bearer $env:OPENAI_API_KEY" }

$baseInstructions = @"
# System context

You are part of a multi-agent system called the Agents SDK, designed to make agent coordination and execution easy.

Agents uses two primary abstraction: **Agents** and **Handoffs**.

An agent encompasses instructions and tools and can hand off a conversation to another agent when appropriate.

Handoffs are achieved by calling a handoff function, generally named `transfer_to_<agent_name>`.

Transfers between agents are handled seamlessly in the background; do not mention or draw attention to these transfers in your conversation with the user.
"@

$triageAgentInstructions = @"
$baseInstructions

You are a helpful triaging agent. You can use your tools to delegate questions to other appropriate agents.
"@

# note: tools here, are kind of fake functions to switch between available agents
$triageAgentTools = @(
  @{
    name        = "transfer_to_faq_agent"
    parameters  = @{
      additionalProperties = $false
      type                 = "object"
      properties           = @{}
      required             = @()
    }
    strict      = $true
    type        = "function"
    description = "Handoff to the FAQ Agent agent to handle the request. A helpful agent that can answer questions about the airline."
  }
  @{
    name        = "transfer_to_seat_booking_agent"
    parameters  = @{
      additionalProperties = $false
      type                 = "object"
      properties           = @{}
      required             = @()
    }
    strict      = $true
    type        = "function"
    description = "Handoff to the Seat Booking Agent agent to handle the request. A helpful agent that can update a seat on a flight."
  }
)


$res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
    input        = @(
      @{
        role    = "user"
        content = "lets book a seat"
      }
    )
    model        = "gpt-4o"
    include      = @()
    instructions = $triageAgentInstructions
    stream       = $false
    tools        = $triageAgentTools
  })

$res.output | ConvertTo-Json -Depth 100
```

which will respond like so:

```json
{
  "type": "function_call",
  "id": "fc_67dd8bce982481929f5f2d56f88799aa08e37110f459307f",
  "call_id": "call_goIRf9LIVdFCGVPEtL1gnVKs",
  "name": "transfer_to_seat_booking_agent",
  "arguments": "{}",
  "status": "completed"
}
```

So, our triage agent decided to switch context to seat booking agent based on user input, and asks us to call corresponding function.

There is no `transfer_to_seat_booking_agent` function, but, the key here is that:

1. we will append this response as is to conversation
2. we will append fake response like this `{"type": "function_call_output", "call_id": "call_VbNO0xX5vd4a6RfonLs1A0nw", "output": "{`"assistant`": `"Seat Booking Agent`"}"}`
3. change instructions and tools definition to ones belong to seat booking agent
4. pass all this back to OpenAI

e.g.: subsequent request will be:

[Full example `hello2.ps1`](hello2.ps1)

which will respond with:

```json
{
  "type": "message",
  "id": "msg_67dd8e004e208192b3ea40b3a369b8a108e37110f459307f",
  "status": "completed",
  "role": "assistant",
  "content": [
    {
      "type": "output_text",
      "text": "Sure! Please provide your confirmation number.",
      "annotations": []
    }
  ]
}
```

user will enter his confirmation number and we will call model with current instructions and tools still set to seat booking agent, which will then ask for seat number and at the end call update seat function

whenever user asks for something that current agent can not recognize - it will fallback to triage agent which will decide what to do

## PowerShell customer support agent

here is full example of commands ran one by one:

[Full example `playground.ps1`](playground.ps1)

and the same but with everything [inlined](inlined.ps1)

## Interactive sample

of course we do want something interactive, so here is combined script

[Full example `interactive.ps1`](interactive.ps1)

and its transcript:

```log
Enter your message: lets book a seat
Could you please provide your confirmation number?
Enter your message: 123
What seat number would you like to book?
Enter your message: 2B
Your seat has been successfully updated to 2B. Safe travels! If you need further assistance, feel free to ask.
Enter your message: how much bags can i bring?
You are allowed to bring one bag on the plane, and it must be under 50 pounds with dimensions not exceeding 22 inches x 14 inches x 9 inches.
```

So, key idea here is that we may have many different agents definted, with specific instructions and tools and can reuse/combine them and at the top level we will have this triage agent to choose correct agent to pass request to
