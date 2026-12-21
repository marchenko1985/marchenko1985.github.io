# Approving a GitHub pull request in Minecraft

[Watch PR Village on YouTube](https://youtu.be/uiQCkh7dc4M)

To approve a pull request, walk into the village, find the right shop and take a book and quill out of the barrel. Write your review, title the book `approve`, sign it and put it back. Pull the lever.

It takes a little longer than clicking a button.

## How I ended up building a village

I'd heard a lot of complaints about GitHub's pull request UI. I don't think there's one layout that would make everyone happy. A backend developer might want to see a database migration first. Someone working on the frontend might go straight to a screenshot. A tester might want the steps to reproduce a bug. They're opening the same pull request with different questions.

GitHub exposes an API. We could build another page that puts our favorite information at the top. That seemed almost too reasonable. How far could we take the idea of bringing our own interface?

We built **PR Village**, a Fabric mod that turned a repository's open pull requests into a market district. There were roads leading away from a fountain, little shops with villagers behind the counters, houses, animal pens, trees and bees. Each shop represented a pull request. You could walk down the street looking for something to review.

The part I enjoyed most was figuring out what a familiar GitHub operation would look like if it had to make sense to somebody standing in a Minecraft shop.

## Two books and one lever

A sign gives you four short lines. We spent them on the PR number, author, kind of shop and age. The title alone could use up the whole sign. That went in a book on a lectern, along with the target branch, labels and requested reviewers.

Here's a made-up example of what you'd find at one counter.

```text
Outside sign          Summary on the lectern
┌──────────────┐      ┌─────────────────────────────────┐
│     #42      │      │ #42                             │
│     alex     │      │ Keep the cart after signing in  │
│    Forge     │      │                                 │
│    2d old    │      │ by alex                         │
└──────────────┘      │ into main                       │
                      │ labels: bug                     │
                      │ reviewers: sam                  │
                      └─────────────────────────────────┘

In the barrel                         Beside it
┌────────────────────────────────┐    ┌────────────┐
│ Book and Quill                 │    │    SEND    │
│ Title it approve or decline,   │    │     /      │
│ then sign it                   │    │   [■]      │
└────────────────────────────────┘    └────────────┘
```

The two books had different jobs. The one on the lectern belonged to the shop. The one in the barrel was yours to write in. An empty barrel would have been a pretty bad invitation to submit a code review, so the mod stocked it with a writable book whose custom name explained what to do.

I like that we only needed **one lever**. The pages carried the message and the title carried the decision. By the time you reached for the lever you had already chosen what to send. The position of the lever identified the shop, so you never had to type a repository name or PR number.

This was a PR summary and review interface. We didn't typeset a thousand-line diff across a stack of books. For this experiment the fun was getting from a real repository to a street full of choices and back to a valid review request.

## What happened when I pulled the lever

The server looked up the shop at the lever's block position. An ordinary lever elsewhere in the world wasn't a review button. For a shop lever the handler inspected the associated barrel, in slot order, for the first signed book. A book and quill that you hadn't signed yet didn't count.

This is the important part of the reader, shortened from `Interactions.java`. The August 2026 version used Minecraft 26.2, Fabric Loader 0.19.3, Fabric API 0.157.0+26.2 and Java 25.

```java
for (int slot = 0; slot < barrel.getContainerSize(); slot++) {
    ItemStack stack = barrel.getItem(slot);
    WrittenBookContent book = stack.get(DataComponents.WRITTEN_BOOK_CONTENT);
    if (book == null) continue;

    StringBuilder text = new StringBuilder();
    for (var page : book.pages()) {
        text.append(page.raw().getString()).append("\n");
    }
    return Optional.of(new Review(
        Verdict.fromTitle(book.title().raw()),
        text.toString().strip()));
}
return Optional.empty();
```

With no signed book the player got instructions. With a signed book the mod translated the first word of its title into a GitHub review event.

| Book title | GitHub event |
| --- | --- |
| `approve`, `LGTM` or `ship it` | `APPROVE` |
| `decline`, `reject` or `changes please` | `REQUEST_CHANGES` |
| `Notes on the query` | `COMMENT` |
| `No changes needed` | `REQUEST_CHANGES` |

That last one is unfortunate. One of the rejection words was `no`. The original prefix check even interpreted “Notes on the query” as a rejection. A test caught that, so the parser started looking at the first whole word.

```java
String first = title.toLowerCase(Locale.ROOT).strip().split("[^a-z]+", -1)[0];
if (APPROVE_WORDS.contains(first)) return APPROVE;
if (DECLINE_WORDS.contains(first)) return REQUEST_CHANGES;
return COMMENT;
```

I reran the archived Java parser while writing this note. “Notes on the query” was fixed. “No changes needed” still asked for changes. The parser did exactly what we told it to do. I'd put the interpreted verdict and the PR number where the player can see them **before** pulling the lever.

For a signed book titled `approve` with a short message, the request looked like this. The names and content are illustrative.

```http
POST /repos/example/shop/pulls/42/reviews
Content-Type: application/json

{
  "event": "APPROVE",
  "body": "I checked the cart after signing in.\n\n---\n*Submitted from the Minecraft PR market.*"
}
```

The lever really did call the GitHub client. The client built the payload and either logged the request or sent it asynchronously. We ran the village against live PR data with `dryRun` enabled by default. The project notes explicitly record that no reviews were posted to the repository used for the demo.

A few things would matter if I ever let other people use it with writes enabled. The handler read the book without consuming it. Pulling twice could send it twice. The immediate in-game message described the decision before GitHub had answered. And a Minecraft signature doesn't authenticate the author to GitHub. The configured GitHub identity would submit the review. I'd want a preview, one submission per confirmed book and a separate acknowledgment from GitHub.

## Which pull requests deserve real estate?

The repository had 308 open pull requests when we tried this. Of those, 207 were drafts. That still left 101 candidates for a district with 40 shops. Suddenly a familiar list-sorting problem had a very physical cost. Somebody had to walk to the far end of the road.

The first pass used fields already present in the pull request list. We could score labels, whether somebody had asked me personally for a review, how recently the PR had changed and how old it was. We didn't need a separate request for every candidate just to decide whether it belonged on the street.

Sorting by that score gave us a strange-looking village. One contributor had 31 ready PRs. The labels that made a PR score highly also influenced the type of shop. An early eight-shop selection had five forges and three depots.

So we walked the ranked list with two counters. Skip a candidate if its author or its kind of shop has already reached the limit. Increment both counters only when the shop gets a place. In one eight-shop comparison the number of distinct authors went from three to seven.

That is a design choice I might borrow for a more ordinary review UI. Sometimes I want the eight highest-scoring items. Sometimes I want to see what eight different people have been working on. Walking past the same shop over and over made the difference obvious.

Flags were supposed to tell you from the far end of the lane where something needed attention. In the archived district code a `bug` or `hotfix` label gave a red flag. `deployable` or `Next release` gave lime. Unknown was yellow. These were guesses from labels. We never connected the flags to real CI results. The list endpoint didn't give us those checks, and we had left the extra lookups for a later pass over the finalists.

## Designing a shop by walking around it

The first shop was a little hut with a door and a shopkeeper hidden inside. It looked like a house. Opening the front and putting a counter across it did more for the design than changing the materials.

We started generating variations. The basic stall occupied five by five blocks inside a seven by seven space. The shopkeeper went in the middle, the lectern faced the lane and the barrel and lever had to be reachable from the front. That left room to play with the roof, wall height, posts, counter, paving and materials.

A blueprint was a stack of character grids. Each character identified a block or marked a position that needed special treatment. A simplified layer looked like this.

```java
.layer("lwwwl",
       "l.V.l",
       "lbLcl")
```

The useful output of placing a blueprint was both a building and a set of coordinates. The builder could use the marked locations to put the right book on the lectern, name the villager and register the lever with the market. Changing the roof didn't have to change any of the GitHub code.

Shops stood on both sides of the road. Rotating the grid moved the lectern to the correct side of a shop but left it facing the wall. Every directional block had to turn too. Here is the clockwise quarter-turn for a square footprint, extracted from the more general placement loop.

```java
int rx = size - 1 - z;
int rz = x;
BlockPos pos = origin.offset(rx, y, rz);
level.setBlock(pos, state.rotate(Rotation.CLOCKWISE_90), Block.UPDATE_ALL);
```

The best part of the design tools was how we selected the next generation. We generated a field of shops, walked between them and put an emerald block on the ones we liked.

```text
/prvillage design armorer 20
/prvillage marked
/prvillage refine 12
```

The first command created the candidates. The second showed the marked designs and their properties. The third produced a new batch from the favorites. Gold was already the marker for a shopkeeper when capturing a building, so using gold for voting would have given one block two meanings.

Each design kept a permanent number. I could ask for the roof from one shop with the open sides of another. A roof that extended past the walls looked like a roof. One flush with them looked like a lid.

We hit a funny problem when the number of material palettes went from three to ten. **Nothing changed.** The generator was recombining the choices present in the marked shops. None of them could possibly contain a palette that hadn't existed when they were built. The same thing happened with fence corners and stone paving. We had to seed missing choices explicitly and let the palette draw from the whole range again.

## The villagers had other plans

We wanted villagers wandering along the roads. Instead the roads emptied and the shops filled up. Every unemployed villager was looking for a job, and we had just built an entire district full of workstations.

The fix was to make the passers-by Minecraft's nitwits. They don't claim workstations. They also all wear green, which is how a decision about the labor market became a decision about the color scheme.

The rest of the district had its own set of constraints.

- The fountain went down before the roads. Placing it afterwards punched holes in the paving.
- Five roads left space for houses and animal pens between them. Six made the wedges too narrow.
- A tree needs space for its canopy. Checking only the trunk let branches grow into buildings. Trees got the unclaimed space after the paths and shops.
- Rebuilding a smaller district left pieces of the previous roofs hanging in midair. Clearing the new footprint couldn't reach them. We had to remember the old one too.
- After a server restart the in-memory shop list was empty, but all the villagers were still there. Rebuilding from that list gave us another set of shopkeepers. Cleanup had to look at the actual world.

## Testing a village without walking through it every time

For the visual questions I still wanted to walk around. For “is there a lever facing the right way?” it was much quicker to run a headless Fabric development server and send commands through a named pipe. This is a Bash adaptation for a disposable development world. The district generator clears terrain, so use a separate world for it.

```bash
console=$(mktemp -d)
mkfifo "$console/input"
exec 3<>"$console/input"
./gradlew runServer <"$console/input" >"$console/server.log" 2>&1 &
server=$!
```

Wait for the server to start. In the same shell, with the repository configured and writes disabled, request a district and watch the log.

```bash
printf '%s\n' 'prvillage district armorer 40' >&3
tail -f "$console/server.log"
```

The build fetched PRs asynchronously. Sending the checks immediately after the build command sometimes checked an empty street. Wait for placement to finish, stop following the log and use coordinates from that build. These are example probes.

```bash
printf '%s\n' 'execute if block 1 -58 1 minecraft:lever[face=wall,facing=south] run say OK' >&3
printf '%s\n' 'data get block 2 -57 7 front_text' >&3
printf '%s\n' 'execute as @e[type=minecraft:villager] run say V' >&3
printf '%s\n' 'stop' >&3
wait "$server"
exec 3>&-
```

The last query runs as each villager, so named shopkeepers announce themselves in the log. Count within the district you're testing if there's another village nearby. Even an apparently missing lectern book turned out to be a mistake in the probe. The key was `Book` with a capital B.

I still wouldn't walk through forty shops to clear my review queue every morning. But I'm glad we took the idea far enough to have a problem with unemployed villagers. I don't think I'd have learned that much about what I want from a review screen by moving the same buttons around another web page.
