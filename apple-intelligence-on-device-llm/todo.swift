import Foundation
import FoundationModels

// Compile:
//   swiftc todo.swift -framework FoundationModels -o todo
//
// Try it (simulating raw WhisperKit output):
//
// Single tasks:
//   ./todo "remind me to, uh, call dentist tomorrow"
//   ./todo "buy milk, or wait, buy milk and eggs and also bread"
//   ./todo "i need to schedual, erm, schedule a meeting with the team on friday"
//   ./todo "send the, no wait, forward the report to Sarah by end of day"
//
// Todo lists:
//   ./todo "i need to do the following, erm, clean the house, fix the bike, and reply to John"
//   ./todo "groceries for the week so, apples, hmm, apples bananas and, ugh, and yogurt and coffee"
//   ./todo "things for the trip, pack clothes, or actually pack clothes and charger, book taxi, and don't forget pasport, i mean passport"
//   ./todo "work stuff today: finish the, finish the design doc, review pull request from Mike, and update the roadmap prezentation"
//
// Russian:
//   ./todo "напомни мне позвонить врачу завтра утром"
//   ./todo "список покупок: молоко, хлеб, ну и ещё яйца и масло"
//   ./todo "надо сделать сегодня, э, помыть машину, отправить письмо Ивану, и заплатить за интернет"

// --- Schemas ---

@Generable
enum TaskType {
    case singleTask
    case todoList
}

@Generable
struct SingleTask {
    @Guide(description: "The task to do, clean and concise")
    var title: String

    @Guide(description: "Optional deadline or time mentioned")
    var deadline: String?
}

@Generable
struct TodoList {
    @Guide(description: "An optional title or topic for the list")
    var title: String?

    @Guide(description: "Each individual task as a clean list item")
    var items: [String]
}

// --- Input ---

guard CommandLine.arguments.count > 1 else {
    print("Usage: todo <raw voice transcript>")
    exit(1)
}

let raw = CommandLine.arguments.dropFirst().joined(separator: " ")

let model = SystemLanguageModel.default
guard model.isAvailable else {
    print("Apple Intelligence is not available: \(model.availability)")
    exit(1)
}

let session = LanguageModelSession()

// Low temperature across all passes — the goal is faithful extraction, not creativity.
// Seed makes classification and extraction fully deterministic: same input, same output.
// Pass 1 has no seed intentionally — minor phrasing variation is fine, hallucination is not.
let cleanOptions  = GenerationOptions(temperature: 0.2)
let strictOptions = GenerationOptions(sampling: .random(top: 50, seed: 42), temperature: 0.2)

// --- Pass 1: clean up the raw transcript ---

// Explicit English output avoids the guardrail error the model sometimes throws
// when asked to generate non-English text (unsupportedLanguageOrLocale).
// To preserve the original language instead, replace "Translate to English if needed"
// with "Keep the output in the same language as the input" — but expect occasional
// guardrail failures on Russian/Ukrainian input.
let cleaned = try await session.respond(
    to: "Clean up this voice transcript. Remove false starts, filler words, and self-corrections. Keep only the final intended meaning in plain text. Translate to English if needed. Transcript: \(raw)",
    options: cleanOptions
).content

// --- Pass 2: classify ---

let kind = try await session.respond(
    to: "Does this describe one single thing to do, or two or more separate tasks? Text: \(cleaned)",
    generating: TaskType.self,
    options: strictOptions
).content

// --- Pass 3: extract into the right shape ---

switch kind {
case .singleTask:
    let task = try await session.respond(
        to: cleaned,
        generating: SingleTask.self,
        options: strictOptions
    ).content
    print("Task:     \(task.title)")
    print("Deadline: \(task.deadline ?? "none")")

case .todoList:
    let list = try await session.respond(
        to: cleaned,
        generating: TodoList.self,
        options: strictOptions
    ).content
    if let title = list.title { print("List: \(title)") }
    for (i, item) in list.items.enumerated() {
        print("  \(i + 1). \(item)")
    }
}
