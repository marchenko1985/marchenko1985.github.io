# Watching a BTC candle from the macOS menu bar

I wanted to glance at the menu bar and answer two questions. Is BTC above the price where this hour started? Has enough traded this hour to get my attention?

The SwiftUI app used one symbol for both. An arrow showed direction and turned green or red once quote volume exceeded one billion USDT. A dashed question mark meant the network or socket was down. Clicking the symbol showed the latest price, volume, time until the candle closed and connection state. There were also shortcuts to open the futures page, speak a reading and quit.

## One stream, two clients

The Swift app and a separate Go process both opened this Binance USD-M futures WebSocket in March 2025. Neither depended on the other. Check the current stream URL before reusing it.

```text
wss://fstream.binance.com/ws/btcusdt_perpetual@continuousKline_1h
```

The stream repeatedly updates the same one-hour perpetual contract candle. Here's a synthetic fragment of a message.

```json
{"k":{"t":1740787200000,"T":1740790799999,"o":"85000.00","c":"85125.50","q":"1000000001.25","x":false}}
```

The close price `c` moves until `x` becomes true. Compare it with the candle open `o`, never the previous tick. The value `q` is cumulative quote volume for this candle in USDT. Adding it across messages would count the same trades repeatedly. The opening and closing times are Unix milliseconds.

## Keep the stream alive with the menu closed

The original used an observable socket client and a separate NWPathMonitor. The key is to keep the client alive at app scope. A task attached only to the popup starts too late. This compact reconstruction uses the persistent label for the receive loop and decodes just the fields needed for the icon.

```swift
import SwiftUI
import AppKit

struct Update: Decodable {
    struct Bar: Decodable {
        let o, c, q: String
        let T: Int64
    }
    let k: Bar
}

@MainActor
final class Feed: ObservableObject {
    @Published var bar: Update.Bar?

    func listen() async {
        let url = URL(string: "wss://fstream.binance.com/ws/btcusdt_perpetual@continuousKline_1h")!
        let socket = URLSession.shared.webSocketTask(with: url)
        socket.resume()
        defer {
            socket.cancel(with: .goingAway, reason: nil)
            bar = nil
        }
        do {
            while !Task.isCancelled {
                let message = try await socket.receive()
                let data: Data
                switch message {
                case .string(let text): data = Data(text.utf8)
                case .data(let bytes): data = bytes
                @unknown default: continue
                }
                bar = try JSONDecoder().decode(Update.self, from: data).k
            }
        } catch {
            print(error.localizedDescription)
        }
    }
}

@main
struct Watch: App {
    @StateObject private var feed = Feed()

    var body: some Scene {
        MenuBarExtra {
            if let b = feed.bar {
                Text("BTC \(b.c) USDT")
                Text("Volume \(b.q) USDT")
                Text(Date(timeIntervalSince1970: Double(b.T) / 1000), style: .timer)
            }
            Button("Quit") { NSApp.terminate(nil) }
        } label: {
            ZStack {
                if let b = feed.bar, let open = Double(b.o),
                   let close = Double(b.c), let quote = Double(b.q) {
                    let up = close >= open
                    Image(systemName: up ? "arrow.up.circle" : "arrow.down.circle")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(quote > 1e9 ? (up ? Color.green : Color.red) : Color.primary,
                                         Color.primary)
                } else {
                    Image(systemName: "questionmark.circle.dashed")
                }
            }
            .task { await feed.listen() }
        }
    }
}
```

Use a macOS 13 or later app target with outgoing network connections enabled if sandboxed. Set the Info.plist key `LSUIElement` to true for a menu-only app. This minimal loop stops on disconnect. For a daily utility I'd restore reconnect with backoff, cancel the old socket on sleep and mark a stale feed unknown even when the network path still looks healthy.

## When should it make a sound?

The Swift prototype played a sound when the colored symbol appeared. A view can reappear without a market event. The Go version compared successive values against one, two and three billion and gated notifications to local hours 08 through 23. I'd take that idea one step further and track the candle explicitly.

```go
type Alerts struct {
    start int64
    level int
    ready bool
}

func (a *Alerts) Update(start int64, quote float64) []int {
    level := 0
    for level < 3 && quote >= float64(level+1)*1e9 {
        level++
    }
    if !a.ready {
        *a = Alerts{start, level, true}
        return nil
    }
    if start < a.start { return nil }
    if start > a.start { a.start, a.level = start, 0 }
    var crossed []int
    for a.level < level {
        a.level++
        crossed = append(crossed, a.level)
    }
    return crossed
}
```

This revision deliberately starts silently if I open the app halfway through a busy hour. A jump from 0.9 to 2.1 billion in the same candle returns both levels. A repeated update stays quiet. Keep the state across reconnects and outside the view. The same pattern works for a build queue or any other counter that resets on a schedule.
