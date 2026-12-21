# Apple Intelligence on-device LLM from a single Swift file

macOS 26 ships `FoundationModels` — a framework that gives you direct access to the on-device
~3B Apple Intelligence model. No API key, no network, no Xcode project needed. A single `.swift`
file compiled with `swiftc` is enough.

```bash
swiftc main.swift -framework FoundationModels -o ask
./ask "what is the capital of Ukraine?"
# The capital of Ukraine is Kyiv.
```

I used [main.swift](main.swift) before I started using the [fm command-line tool](../../09/fm-serve-structured-output/README.md). The Swift version is still useful when I want to call the model directly from a utility. The Mac needs Apple Intelligence enabled and the model downloaded.

```swift
import Foundation
import FoundationModels

guard CommandLine.arguments.count > 1 else { print("Usage: ask <question>"); exit(1) }

let question = CommandLine.arguments.dropFirst().joined(separator: " ")

let model = SystemLanguageModel.default
guard model.isAvailable else { print("Apple Intelligence not available: \(model.availability)"); exit(1) }

let session = LanguageModelSession()
let response = try await session.respond(to: question)
print(response.content)
```

Top-level `await` in `main.swift` just works in Swift 6 — no `@main`, no `Task {}` wrapper needed.

## @Generable — typed structured output

Save [extract.swift](extract.swift) and try the same schema with and without a city.

```sh
swiftc extract.swift -framework FoundationModels -o extract
```

Mark a struct with `@Generable` and the model fills it directly
via constrained decoding. A successful response has the declared shape. Check the values against the source text before acting on them.

```swift
@Generable
struct Person {
    @Guide(description: "The person's full name")
    var name: String

    @Guide(description: "The person's age as a number")
    var age: Int

    @Guide(description: "The city where the person lives")
    var city: String?   // nil if not mentioned
}

let response = try await session.respond(to: input, generating: Person.self)
let person = response.content  // Person, not String
print("Name: \(person.name)")
print("Age:  \(person.age)")
print("City: \(person.city ?? "unknown")")
```

```bash
./extract "Sarah is a 28-year-old software engineer from Tokyo"
# Name: Sarah
# Age:  28
# City: Tokyo

./extract "My name is Maria and I am 19"
# Name: Maria
# Age:  19
# City: unknown
```

Optional fields (`String?`, `Int?`) can come back as `nil` when the model can't extract them.
Enums work too — `@Generable enum` gives you a classification output.

## Multi-pass pipeline: classify then extract

The interesting pattern is chaining passes — each small and focused, letting the model
do one thing at a time. Good demo is parsing raw voice transcript (as if from WhisperKit)
into a typed task or todo list.

Three passes:
1. clean the raw transcript — strip filler words, false starts, self-corrections
2. classify — single task or list?
3. extract into the matching `@Generable` struct

[Full example `todo.swift`](todo.swift)

```bash
./todo "remind me to, uh, call dentist tomorrow"
# Task:     Call dentist tomorrow
# Deadline: tomorrow

./todo "things for the trip, pack clothes, or actually pack clothes and charger, book taxi, and don't forget pasport, i mean passport"
# List: Trip Essentials
#   1. Pack clothes and charger
#   2. Book a taxi
#   3. Don't forget your passport

./todo "надо сделать сегодня, э, помыть машину, отправить письмо Ивану, и заплатить за интернет"
# List: Today's Tasks
#   1. Wash the car
#   2. Send a letter to Ivan
#   3. Pay for the internet
```

Notes:

- **temperature matters a lot here.** Started with `0.7` on pass 1 and got hallucinations on
  Russian input — `"Make today"`, `"Make a list of tasks for today"` — content completely lost.
  Dropping to `0.2` across all passes fixed it. The goal is faithful extraction, not creativity,
  so low temperature is correct.

- **seed for repeatability.** `GenerationOptions(sampling: .random(top: 50, seed: 42), temperature: 0.2)`
  on classification and extraction passes reduced variation in this experiment. Pass 1
  intentionally has no seed — minor phrasing variation is fine.

- **`unsupportedLanguageOrLocale` on non-English generation.** If you ask the model to output
  Russian text it sometimes throws this error non-deterministically. My workaround was to explicitly
  tell it to output English in the cleaning prompt: `"Translate to English if needed"`. This
  also conveniently translates Russian/Ukrainian input through the pipeline so downstream passes
  usually receive English. Keep the original text to check names and deadlines.

- **classification prompt precision matters.** `"Does this describe a single task or multiple tasks?"`
  was too vague — comma-separated items often classified as single task. Changing to
  `"Does this describe one single thing to do, or two or more separate tasks?"` fixed it.

- the model is available from `SystemLanguageModel.default`. Check `model.isAvailable` before
  use — it returns false if Apple Intelligence is not enabled in Settings, device is not eligible
  (requires Apple Silicon, A17 Pro or later), or model assets are still downloading.

- the model I tested had a context window of 4096 tokens total (input + output combined). For anything larger you need
  to chunk manually or escalate to a cloud model.

- `LanguageModelSession` is stateful — calling `respond()` while `isResponding == true` throws.
  For parallel calls, create separate sessions.
