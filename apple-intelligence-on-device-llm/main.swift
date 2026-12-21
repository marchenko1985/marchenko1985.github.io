import Foundation
import FoundationModels

guard CommandLine.arguments.count > 1 else {
    print("Usage: ask <question>")
    exit(1)
}

let question = CommandLine.arguments.dropFirst().joined(separator: " ")

let model = SystemLanguageModel.default
guard model.isAvailable else {
    print("Apple Intelligence is not available: \(model.availability)")
    exit(1)
}

let session = LanguageModelSession()
let response = try await session.respond(to: question)
print(response.content)
