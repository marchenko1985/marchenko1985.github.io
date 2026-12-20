import SwiftUI

@main
struct ColimaMenuApp: App {
    @State private var changing: Bool = false
    @State private var running: Bool = colima("status").contains("colima is running")

    var body: some Scene {
        MenuBarExtra("Colima", systemImage: "shippingbox") {
            AppMenu(changing: $changing, running: $running)
        }
    }
}

struct AppMenu: View {
    @Binding var changing: Bool
    @Binding var running: Bool

    var label: String {
        if changing {
            return "Applying..."
        }
        return running ? "Stop" : "Start"
    }

    var body: some View {
        Button(action: {
            changing = true
            DispatchQueue.global(qos: .background).async {
                print(colima(self.running ? "stop" : "start"))
                DispatchQueue.main.async {
                    changing = false
                    running.toggle()
                }
            }
        }, label: { Text(label) }).keyboardShortcut("s").disabled(changing)

        Divider()

        Button(action: { NSApplication.shared.terminate(nil) }, label: { Text("Quit") }).keyboardShortcut("q")
    }
}

func colima(_ command: String) -> String {
    return runShellCommand(command: "colima \(command)")
}

func text(_ pipe: Pipe) -> String {
    return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

func runShellCommand(command: String) -> String {
    let process = Process()
    let stdout = Pipe()
    let stderr = Pipe()
    process.executableURL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHELL"]!)
    process.arguments = ["-l", "-c", command]
    process.standardOutput = stdout
    process.standardError = stderr
    process.environment = ProcessInfo.processInfo.environment

    do {
        try process.run()
        let err = text(stderr)
        if err != "" {
            return err
        }
        return text(stdout)
    } catch {
        let err = text(stderr)
        if err != "" {
            return err
        }
        return error.localizedDescription
    }
}
