# Test a sealed HTTP client against a loopback Kestrel server

The third-party PeopleClient was sealed and exposed no interface. It did let me choose the service URL. I could therefore test the HTTP contract by giving the client a real local endpoint.

The [xUnit example](FakeRemoteServer.cs) uses an ASP.NET Core web host and a list scoped to one test. GET `/people` starts empty. POST accepts a JSON person, returns 201 and makes Michael visible to the next GET. A JSON null produces 400 and unknown paths produce 404. The sample uses HttpClient to exercise the stub. Pass the same base URI to the vendor client to test its serialization.

```csharp
.UseKestrel(options => options.Listen(System.Net.IPAddress.Loopback, 0))
```

Port zero asks the OS to choose an available port. Omitting the port entirely can select a fixed default. Read `IServerAddressesFeature.Addresses` after `StartAsync`. This permits parallel tests without sharing ports or state. The simple list assumes sequential requests within each test.
