// Create the local game
await client.SendAsync(new Request
{
    CreateGame = new RequestCreateGame
    {
        Realtime = true,
        LocalMap = new LocalMap
        {
            MapPath = "D:/Battlenet/StarCraft II/Maps/Flat64.SC2Map"
        },
        PlayerSetup =
        {
            new PlayerSetup
            {
                Type = PlayerType.Participant
            },
            new PlayerSetup
            {
                Race = Race.Terran,
                Type = PlayerType.Computer,
                Difficulty = Difficulty.Medium
            }
        }
    }
});
Console.WriteLine(await client.ReceiveAsync());
// { "createGame": { }, "id": 0, "status": "init_game" }

// Join
await client.SendAsync(new Request
{
    JoinGame = new RequestJoinGame
    {
        Race = Race.Zerg,
        Options = new InterfaceOptions
        {
            Raw = true,
            Score = true
        }
    }
});
Console.WriteLine(await client.ReceiveAsync());
// { "joinGame": { "playerId": 1 }, "id": 0, "status": "in_game" }

// Map information
await client.SendAsync(new Request { GameInfo = new RequestGameInfo() });
Console.WriteLine(await client.ReceiveAsync());

// Unit type data
await client.SendAsync(new Request { Data = new RequestData
{
    UnitTypeId = true
} });
Console.WriteLine(await client.ReceiveAsync());

// Observation
await client.SendAsync(new Request { Observation = new RequestObservation() });
Console.WriteLine(await client.ReceiveAsync());

// Local debug state
await client.SendAsync(new Request { Debug = new RequestDebug { Debug =
{
    // disable fog of war (now observation will show us all units on the map)
    new DebugCommand { GameState = DebugGameState.ShowMap },
    // will allow us to send commands to any unit on the map
    new DebugCommand { GameState = DebugGameState.ControlEnemy },
    // create 40 worker
    new DebugCommand { CreateUnit = new DebugCreateUnit { Owner = 1, UnitType = 104, Quantity = 40, Pos = new Point2D { X = 40.0f, Y = 40.0f}} }
}} });
Console.WriteLine(await client.ReceiveAsync());

// Chat
await client.SendAsync(new Request { Action = new RequestAction { Actions = { new Action { ActionChat = new ActionChat { Channel = ActionChat.Types.Channel.Broadcast, Message = "Hello" } } } } });
Console.WriteLine(await client.ReceiveAsync());
// { "action": { "result": [ "Success" ] }, "id": 0, "status": "in_game" }

// Text overlay
await client.SendAsync(new Request
{
    Debug = new RequestDebug
    {
        Debug =
        {
            new DebugCommand
            {
                Draw = new DebugDraw
                {
                    Text =
                    {
                        new DebugText
                        {
                            Text = "Hello"
                        },
                        new DebugText
                        {
                            Color = new Color {R = 255, G = 0, B = 0},
                            Size = 24, // 8 default
                            VirtualPos = new Point { X = 0.5f, Y = 0.5f },
                            Text = "Hello World"
                        }
                    }
                }
            }
        }
    }
});

// Geometry overlay
await client.SendAsync(new Request
{
    Debug = new RequestDebug
    {
        Debug =
        {
            new DebugCommand
            {
                Draw = new DebugDraw
                {
                    Lines =
                    {
                        new DebugLine
                        {
                            Color = new Color { R = 255, G = 0, B = 0 },
                            Line = new Line
                            {
                                P0 = new Point { X = 0, Y = 0, Z = 20 },
                                P1 = new Point { X = 255, Y = 255, Z = 20 }
                            }
                        }
                    },
                    Boxes =
                    {
                        new DebugBox
                        {
                            Color = new Color { R = 255, G = 0, B = 0 },
                            Min = new Point { X = 24.0f, Y = 24.0f, Z = 10.0f },
                            Max = new Point { X = 28.0f, Y = 28.0f, Z = 16.0f },
                        }
                    }
                }
            }
        }
    }
});
