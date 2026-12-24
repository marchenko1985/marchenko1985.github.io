# Who’s free to practice English right now?

In 2015 I could find plenty of people on forums who wanted to practice English. What I wanted to know when I had twenty minutes to spare was who could pick up a call **right now**.

I also knew how easy it was to switch back to a shared language the moment I got stuck on a word. My idea was to put people from different countries in the same room. Pick someone whose interests overlap with yours and whose first language you probably don't speak. Now you have both a reason to keep speaking English and something to talk about.

## Walk into the room

Imagine opening the page and seeing someone from another country who wants to talk about photography. You could start by asking what they last took a picture of. You chose whom to call. The country flag was a clue, and the software never tried to decide whether you shared a language.

I had considered age, gender, country and interests for the profiles. The version I saved asked for a Skype name, age and discussion topics. It detected the country automatically and remembered those four values in local storage. Gender didn't make it into the saved model.

The room even had one permanent occupant, Skype's `echo123` test service. You could check your microphone before calling a stranger, even if nobody else had joined yet. The browser handed the call to Skype with a link like `skype:echo123?call`. That left one interesting problem for the site to solve.

## A connection and an invitation to call were different things

I was trying out ASP.NET SignalR 2.2.0. The Knockout.js client kept two flags. Opening the page started the connection, but only pressing **Join** put you on the list.

| Connected | Joined | What the page showed |
| --- | --- | --- |
| No | No | Disconnected |
| Yes | No | Away |
| Yes | Yes | Online |

Suppose I join first. When you join, my browser gets one new row. Your browser needs everyone who was already there, so it asks for the whole list once. After that we both listen for arrivals and departures.

These are the original hub methods. The static list lived in the web process. SignalR supplied the connection ID, and a `[JsonIgnore]` attribute kept it out of the profiles sent to browsers.

```csharp
public void Join(User user)
{
    user.ConnectionId = Context.ConnectionId;
    Users.Add(user);
    Clients.AllExcept(Context.ConnectionId).UserJoined(user);
}

public IList<User> List()
{
    return Users;
}

public override Task OnDisconnected(bool stopCalled)
{
    var user = Users.FirstOrDefault(u => u.ConnectionId == Context.ConnectionId);
    if (user == null) return base.OnDisconnected(stopCalled);
    Clients.All.UserLeaved(user);
    Users.Remove(user);
    return base.OnDisconnected(stopCalled);
}
```

Pressing **Leave** removed the entries for that connection immediately. Closing a tab relied on SignalR detecting the disconnect. The spelling `UserLeaved` survived on both sides. Here's the original browser code for joining and receiving those changes.

```js
self.hub.client.userJoined = function (user) {
    if (self.joined() && user) self.users.push(new User(user));
};

self.hub.client.userLeaved = function (user) {
    if (self.joined() && user)
        self.users.remove(function (item) { return item.Skype === user.Skype });
};

self.join = function () {
    self.hub.server.join(self.user()).done(function () {
        self.joined(true);
        self.hub.server.list().done(function (users) {
            self.users(ko.utils.arrayMap(users, function (user) {
                return new User(user);
            }));
        });
    });
};
```

## What two tabs reveal

Join twice under the same Skype name and close one tab. The server removes one connection. Everyone else's browser removes **both** rows because it compares Skype names. A newcomer fetching the list can still see you while the people already there think you left.

I'd give each room entry an opaque ID and use that same ID for arrivals, departures and the initial list. I'd also reconcile the list on reconnect. The old client reset itself to Away even when SignalR recovered a connection the server still remembered.

There was a more human limit to the design. Once two people started talking in Skype, the room had no idea they were busy. If I rebuilt it, I'd keep the explicit invitation to call, let it expire, and give people a way to pause it when they picked up.
