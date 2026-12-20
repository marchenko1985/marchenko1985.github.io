$headers = @{ Authorization = "Bearer $env:OPENAI_API_KEY" }

$baseInstructions = @"
# System context

You are part of a multi-agent system called the Agents SDK, designed to make agent coordination and execution easy.

Agents uses two primary abstraction: **Agents** and **Handoffs**.

An agent encompasses instructions and tools and can hand off a conversation to another agent when appropriate.

Handoffs are achieved by calling a handoff function, generally named `transfer_to_<agent_name>`.

Transfers between agents are handled seamlessly in the background; do not mention or draw attention to these transfers in your conversation with the user.
"@

$seatBookingAgentInstructions = @"
$baseInstructions

You are a seat booking agent. If you are speaking to a customer, you probably were transferred to from the triage agent.

Use the following routine to support the customer.

# Routine

1. Ask for their confirmation number.
2. Ask the customer what their desired seat number is.
3. Use the update seat tool to update the seat on the flight.

If the customer asks a question that is not related to the routine, transfer back to the triage agent. """,
"@

$seatBookingAgentTools = @(
  # real function, that is supposed to update seat by calling external API
  @{
    name        = "update_seat"
    parameters  = @{
      properties           = @{
        confirmation_number = @{
          description = "The confirmation number for the flight."
          title       = "Confirmation Number"
          type        = "string"
        }
        new_seat            = @{
          description = "The new seat to update to."
          title       = "New Seat"
          type        = "string"
        }
      }
      required             = @("confirmation_number", "new_seat")
      title                = "update_seat_args"
      type                 = "object"
      additionalProperties = $false
    }
    strict      = $true
    type        = "function"
    description = "Update the seat for a given confirmation number."
  },
  # fake function, to switch back to triage agent
  @{
    name        = "transfer_to_triage_agent"
    parameters  = @{
      additionalProperties = $false
      type                 = "object"
      properties           = @{}
      required             = @()
    }
    strict      = $true
    type        = "function"
    description = "Handoff to the Triage Agent agent to handle the request. A triage agent that can delegate a customer's request to the appropriate agent."
  }
)


$res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
    input        = @(
      @{
        role    = "user"
        content = "lets book a seat"
      },
      # append previous response as is
      @{
        type      = "function_call"
        id        = "fc_67dd8bce982481929f5f2d56f88799aa08e37110f459307f"
        call_id   = "call_goIRf9LIVdFCGVPEtL1gnVKs"
        name      = "transfer_to_seat_booking_agent"
        arguments = "{}"
        status    = "completed"
      },
      # as well as our fake function call result
      @{
        type    = "function_call_output"
        call_id = "call_goIRf9LIVdFCGVPEtL1gnVKs"
        output  = "{`"assistant`": `"Seat Booking Agent`"}"
      }
    )
    model        = "gpt-4o"
    include      = @()
    instructions = $seatBookingAgentInstructions # note: we are using seat booking agent instructions now
    stream       = $false
    tools        = $seatBookingAgentTools # note: we are using seat booking agent tools now
  })

$res.output | ConvertTo-Json -Depth 100
