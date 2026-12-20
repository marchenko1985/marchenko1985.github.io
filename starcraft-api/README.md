# Read the StarCraft II protobuf API directly from C#

I followed a [bot tutorial](https://www.youtube.com/watch?v=qpxdB67wJIk) and [beat the medium computer](https://www.youtube.com/watch?v=tFx4fopImtE) with a Terran three-barracks Marine and Marauder push using [python-sc2](https://github.com/BurnySc2/python-sc2). I wanted to see how much of the work a strongly typed client could do with the [underlying protocol](https://github.com/Blizzard/s2client-proto/blob/master/docs/protocol.md).

## Start the local API

The working directory mattered on Windows. Launching from outside the Support directory produced `Required library 'icuuc52.dll' does not exist`. My paths were specific to this build. A black window with a game cursor meant the client was waiting for requests.

```bat
cd "D:\Battlenet\StarCraft II\Support"
"D:\Battlenet\StarCraft II\Versions\Base86383\SC2.exe" -listen 127.0.0.1 -port 8168 -displaymode 0 -windowwidth 1024 -windowheight 768 -windowx 0 -windowy 0
```

Copy the [protobuf definitions](https://github.com/Blizzard/s2client-proto/tree/master/s2clientprotocol) under `s2clientprotocol`. I used .NET 6 and generated classes in `obj/Debug/net6.0/s2clientprotocol` with these packages and project items.

```bash
dotnet add package Grpc.Net.Client
dotnet add package Google.Protobuf
dotnet add package Grpc.Tools
```

```xml
<ItemGroup>
    <Protobuf Include="s2clientprotocol/*.proto" GrpcServices="Client" />
</ItemGroup>
```

## Check the binary round trip

```csharp
var ws = new ClientWebSocket();
ws.ConnectAsync(new Uri("ws://127.0.0.1:8168/sc2api"), CancellationToken.None).Wait();
Console.WriteLine("Connected");
```

```csharp
var req = new Request { Ping = new RequestPing() };
await ws.SendAsync(req.ToByteArray(), WebSocketMessageType.Binary, true, CancellationToken.None);
```

One WebSocket receive can return just part of a protobuf message. Append only `Count` bytes each time and wait for `EndOfMessage`. Rewind the accumulated stream before parsing.

```csharp
using var message = new MemoryStream();
var buffer = new ArraySegment<byte>(new byte[65536]);
WebSocketReceiveResult part;
do
{
    part = await ws.ReceiveAsync(buffer, CancellationToken.None);
    if (part.MessageType != WebSocketMessageType.Binary)
        throw new InvalidDataException("Expected a binary response");
    message.Write(buffer.Array!, buffer.Offset, part.Count);
} while (!part.EndOfMessage);
message.Position = 0;
var response = Response.Parser.ParseFrom(message);
```

The original ping returned this build information.

```json
{ "ping": { "gameVersion": "5.0.8.86383", "dataVersion": "22EAC562CD0C6A31FB2C2C21E3AA3680", "dataBuild": 86383, "baseBuild
": 86383 }, "id": 0, "status": "launched" }
```

## From a game to observations

The [request excerpts](protocol.cs) assume a small client with `SendAsync` and `ReceiveAsync` handling one request and response at a time. They show the message shapes, not a standalone application.

1. Create the local game with `Flat64.SC2Map` and join with raw observations enabled. Check the error enum and details on each response. I left the game after 20 seconds in the first test. Leaving instead of quitting let me reuse the process.
2. Read `GameInfo` for map grids, dimensions and starting locations. Request `Data` for static definitions such as the Zerg worker, unit type 104.
3. Repeatedly request `Observation`. My first action selected the tag of a worker of type 104 and issued ability 23. Check ownership and handle no matching worker before building the action. Several commands can share one action request. This game was real-time. A stepped game also needs step requests.

## Decode the map

For the one-bit placement and pathing grids I read the most significant bit first. For a pixel at `(x, y)` compute `i = x + y * width`, then test `(data[i / 8] & (1 << (7 - i % 8))) != 0` using integer division. Check the reported bits per pixel before decoding another layer.

![Cells the units can traverse](PathingGrid.png)

![Cells available for structures](PlacementGrid.png)

Terrain height used one byte per pixel. I reversed the row index when writing the bitmap. The conversion in the sample was `-100 + 200 * value / 255.0`. Use the terrain layer’s own dimensions for both axes. Visibility and creep arrive with the changing observations.

![Terrain height rendered in grayscale](TerrainHeight.png)

## Inspect the local test

Debug messages let me set up a repeatable situation, send chat and draw text or geometry. The next draw request replaced earlier overlays. I used the bottom-left map origin for world coordinates and kept points inside the reported dimensions.

![Text overlay from the local debug run](DebugText.png)
