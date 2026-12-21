import Foundation
import FoundationModels

// Compile:
//   swiftc extract.swift -framework FoundationModels -o extract
//
// Try it:
//   ./extract "My name is John, I'm 32 years old and I live in Kyiv"
//   ./extract "Sarah is a 28-year-old software engineer from Tokyo"
//   ./extract "Hi, I'm Alex, 45, currently based in Berlin"
//   ./extract "My name is Maria and I am 19"   ← no city, will print "City: unknown"

// @Generable tells the model to fill this struct directly.
// No prompt engineering needed — constrained decoding guarantees the shape.
@Generable
struct Person {
    @Guide(description: "The person's full name")
    var name: String

    @Guide(description: "The person's age as a number")
    var age: Int

    @Guide(description: "The city where the person lives")
    var city: String?   // nil if not mentioned in the input
}

guard CommandLine.arguments.count > 1 else {
    print("Usage: extract <text describing a person>")
    exit(1)
}

let input = CommandLine.arguments.dropFirst().joined(separator: " ")

let model = SystemLanguageModel.default
guard model.isAvailable else {
    print("Apple Intelligence is not available: \(model.availability)")
    exit(1)
}

let session = LanguageModelSession()
let response = try await session.respond(to: input, generating: Person.self)

let person = response.content
print("Name: \(person.name)")
print("Age:  \(person.age)")
print("City: \(person.city ?? "unknown")")
