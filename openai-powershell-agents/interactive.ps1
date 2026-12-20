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

$faqAgentInstructions = @"
$baseInstructions

You are an FAQ agent. If you are speaking to a customer, you probably were transferred to from the triage agent.

Use the following routine to support the customer.

# Routine

1. Identify the last question asked by the customer.
2. Use the faq lookup tool to answer the question. Do not rely on your own knowledge.
3. If you cannot answer the question, transfer back to the triage agent.
"@

$faqAgentTools = @(
  # real function, that is supposed to update seat by calling external API
  @{
    name        = "faq_lookup_tool"
    parameters  = @{
      properties           = @{
        question = @{
          title = "Question"
          type  = "string"
        }
      }
      required             = @("question")
      title                = "faq_lookup_tool_args"
      type                 = "object"
      additionalProperties = $false
    }
    strict      = $true
    type        = "function"
    description = "Lookup frequently asked questions."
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

# ---------------------------------

$currentInstructions = $triageAgentInstructions
$currentTools = $triageAgentTools
$conversation = @()
$prompt = $true

while ($true) {
  if ($prompt) {
    $message = Read-Host "Enter your message"
    if (-not $message -or $message.ToLower() -eq "exit" -or $message.ToLower() -eq "quit") {
      Write-Host "Bye!"
      break
    }
    $conversation += @{
      role    = "user"
      content = $message
    }

    $res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
        input        = $conversation
        model        = "gpt-4o"
        include      = @()
        instructions = $currentInstructions
        stream       = $false
        tools        = $currentTools
      })
  
    $conversation += $res.output
    $prompt = $false
  }
  
  if ($res.output.type -eq "message") {
    Write-Host $res.output.content[0].text
    $prompt = $true
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "transfer_to_seat_booking_agent") {
    $conversation += @{
      call_id = $res.output.call_id
      output  = "{`"assistant`": `"Seat Booking Agent`"}"
      type    = "function_call_output"
    }
    $currentInstructions = $seatBookingAgentInstructions
    $currentTools = $seatBookingAgentTools
    $res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
        input        = $conversation
        model        = "gpt-4o"
        include      = @()
        instructions = $currentInstructions
        stream       = $false
        tools        = $currentTools
      })
  
    $conversation += $res.output
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "transfer_to_faq_agent") {
    $conversation += @{
      call_id = $res.output.call_id
      output  = "{`"assistant`": `"FAQ Agent`"}"
      type    = "function_call_output"
    }
    $currentInstructions = $faqAgentInstructions
    $currentTools = $faqAgentTools
    $res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
        input        = $conversation
        model        = "gpt-4o"
        include      = @()
        instructions = $currentInstructions
        stream       = $false
        tools        = $currentTools
      })

    $conversation += $res.output
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "transfer_to_triage_agent") {
    $conversation += @{
      call_id = $res.output.call_id
      output  = "{`"assistant`": `"Triage Agent`"}"
      type    = "function_call_output"
    }
    $currentInstructions = $triageAgentInstructions
    $currentTools = $triageAgentTools
    $res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
        input        = $conversation
        model        = "gpt-4o"
        include      = @()
        instructions = $currentInstructions
        stream       = $false
        tools        = $currentTools
      })

    $conversation += $res.output
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "update_seat") {
    # pretend we have called external API to update seat and add response
    $conversation += @{
      call_id = $res.output.call_id
      output  = "Updated seat to $($res.output.arguments.new_seat) for confirmation number $($res.output.arguments.confirmation_number)"
      type    = "function_call_output"
    }
    $res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
        input        = $conversation
        model        = "gpt-4o"
        include      = @()
        instructions = $currentInstructions
        stream       = $false
        tools        = $currentTools
      })

    $conversation += $res.output
  }
  elseif ($res.output.type -eq "function_call" -and $res.output.name -eq "faq_lookup_tool") {
    # pretend we have called external API to update seat and add response
    $question = $res.output.arguments | ConvertFrom-Json | Select-Object -ExpandProperty question
    $answer = "I'm sorry, I don't know the answer to that question."
    if ($question.ToLower().Contains("bag")) {
      $answer = "You are allowed to bring one bag on the plane. It must be under 50 pounds and 22 inches x 14 inches x 9 inches."
    }
    elseif ($question.ToLower().Contains("seats") -or $question.ToLower().Contains("plane")) {
      $answer = "There are 120 seats on the plane. There are 22 business class seats and 98 economy seats. Exit rows are rows 4 and 16. Rows 5-8 are Economy Plus, with extra legroom. "
    }
    elseif ($question.ToLower().Contains("wifi") -or $question.ToLower().Contains("wi-fi") -or $question.ToLower().Contains("internet")) {
      $answer = "We have free wifi on the plane, join Airline-Wifi"
    }
    $conversation += @{
      call_id = $res.output.call_id
      output  = $answer
      type    = "function_call_output"
    }
    $res = Invoke-RestMethod -Method Post -Uri "https://api.openai.com/v1/responses" -Headers $headers -ContentType "application/json; charset=utf-8" -Body (ConvertTo-Json -Depth 100 -InputObject @{
        input        = $conversation
        model        = "gpt-4o"
        include      = @()
        instructions = $currentInstructions
        stream       = $false
        tools        = $currentTools
      })

    $conversation += $res.output
  }
}

