import SwiftUI
import CryptoKit
import SafariServices

struct AnonymousView: View {
    @State private var isVisible = false
    var body: some View {
        VStack(spacing:20) {
            Image(systemName: "lock").imageScale(.large).foregroundStyle(.tint)
            Text("Anonymous")
            // Link("Login", destination: url) // will open real safari
            Button("Login") { isVisible.toggle() }.popover(isPresented: $isVisible, content: {
                SafariWebView(url: url)
            })
        }
    }

    private var url: URL {
        let codeVerifier = UUID().uuidString
        let codeChallenge = Data(SHA256.hash(data: Data(codeVerifier.utf8))).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .trimmingCharacters(in: ["="])

        var url = URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        url.append(queryItems: [
            URLQueryItem(name:"response_type",value: "code"),
            URLQueryItem(name:"client_id",value: "98400000000-700000000000000000000000000000va4.apps.googleusercontent.com"),
            URLQueryItem(name:"redirect_uri",value: "com.googleusercontent.apps.98400000000-700000000000000000000000000000va4:/callback"),
            URLQueryItem(name:"scope",value: "openid profile email https://www.googleapis.com/auth/drive.readonly"),
            URLQueryItem(name:"state",value: codeVerifier),
            URLQueryItem(name:"code_challenge",value: codeChallenge),
            URLQueryItem(name:"code_challenge_method",value: "S256")
        ])

        return url
    }
}

struct AuthenticatedView: View {
    @AppStorage("access_token") var accessToken: String?
    @AppStorage("refresh_token") var refreshToken: String?
    @State private var message = "Authenticated"
    var body: some View {
        VStack(spacing:20) {
            Image(systemName: "lock.open").imageScale(.large).foregroundStyle(.tint)
            Text(message)
            Button("Demo", action: demo)
            Button("Refresh", action: renew)
            Button("Logout", action: logout)
        }
    }

    func logout() {
        accessToken = nil
        refreshToken = nil
    }

    func demo() {
        var url = URL(string: "https://www.googleapis.com/drive/v3/files")!
        url.append(queryItems: [URLQueryItem(name:"q",value:"mimeType='application/vnd.google-apps.spreadsheet'")])
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken!)", forHTTPHeaderField: "Authorization")
        URLSession.shared.dataTask(with: request) { (data, response, error) in
            if let error = error {
                print("Error: \(error)")
                return
            }
            guard let data = data else {
                print("No data received")
                return
            }
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                    if let files = json["files"] as? [Any] {
                        print("Got \(files.count) files")
                        message = "Got \(files.count) files"
                    }
                }
            } catch {
                print(error.localizedDescription)
            }
        }.resume()
    }

    func renew() {
        var parameters = URLComponents()
        parameters.queryItems = [
            URLQueryItem(name: "grant_type", value: "refresh_token"),
            URLQueryItem(name: "refresh_token", value: refreshToken),
            URLQueryItem(name: "client_id", value: "98400000000-700000000000000000000000000000va4.apps.googleusercontent.com")
        ]

        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = parameters.query?.data(using: .utf8)

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Error: \(error)")
                return
            }
            guard let data = data else {
                print("No data received")
                return
            }
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                    if let accessToken = json["access_token"] as? String {
                        self.accessToken = accessToken
                        print("refreshed")
                        message = "Refreshed"
                    } else {
                        print("token missing in json")
                        self.accessToken = nil
                        self.refreshToken = nil
                    }
                }
            } catch {
                print(error.localizedDescription)
            }
        }.resume()
    }
}

struct ContentView: View {
    @AppStorage("access_token") var accessToken: String?
    @AppStorage("refresh_token") var refreshToken: String?

    var body: some View {
        if accessToken != nil && refreshToken != nil {
            AuthenticatedView()
        } else {
            AnonymousView()
        }
    }
}

@main
struct GoogleOpenIdConnectApp: App {
    @AppStorage("access_token") var accessToken: String?
    @AppStorage("refresh_token") var refreshToken: String?

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL(perform: { url in
                    guard let url = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return }
                    guard let codeVerifier = url.queryItems?.first(where: { $0.name == "state" })?.value else { return }
                    guard let code = url.queryItems?.first(where: { $0.name == "code" })?.value else { return }
                    // guard let scope = url.queryItems?.first(where: { $0.name == "scope" })?.value else { return }

                    var requestBodyComponents = URLComponents()
                    requestBodyComponents.queryItems = [
                        URLQueryItem(name: "code", value: code),
                        URLQueryItem(name: "code_verifier", value: codeVerifier),
                        URLQueryItem(name: "client_id", value: "98400000000-700000000000000000000000000000va4.apps.googleusercontent.com"),
                        URLQueryItem(name: "redirect_uri", value: "com.googleusercontent.apps.98400000000-700000000000000000000000000000va4:/callback"),
                        URLQueryItem(name: "grant_type", value: "authorization_code"),
                    ]

                    var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
                    request.httpMethod = "POST"
                    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
                    request.httpBody = requestBodyComponents.query?.data(using: .utf8)

                    Task {
                        let (data, response) = try await URLSession.shared.data(for: request)
                        do {
                            if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                                if let accessToken = json["access_token"] as? String, let refreshToken = json["refresh_token"] as? String {
                                    self.accessToken = accessToken
                                    self.refreshToken = refreshToken
                                } else {
                                    print("tokens missing in json")
                                    self.accessToken = nil
                                    self.refreshToken = nil
                                }
                            } else {
                                print("invlid json")
                                self.accessToken = nil
                                self.refreshToken = nil
                            }
                        } catch {
                            print(error.localizedDescription)
                        }
                    }
                })
        }
    }
}

struct SafariWebView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        return SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {

    }
}
