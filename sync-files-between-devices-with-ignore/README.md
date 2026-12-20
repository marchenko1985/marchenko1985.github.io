# Sync Files Between Devices With Ignore List

OneDrive, iCloud, Dropbox all them lack ability to ignore folders like node_modules, but there is [Resilio Sync](https://www.resilio.com/individuals/) which has [IgnoreList](https://help.resilio.com/hc/en-us/articles/205458165-Ignoring-files-in-Sync-Ignore-List-) feature which might solve that issue

In my case I'm syncing between desktop PC and macbook, so most of the time one of them is turned off, which makes things little bit harden

Sync can be run as a docker container described [here](https://hub.docker.com/r/resilio/sync/)

Which allows me to have something like:

When everyone online:

```mermaid
flowchart LR
    Server --> Laptop --> Desktop
    Server --> Desktop
```

And usually when just one device is online:

```mermaid
flowchart LR
    Server --> Laptop
    Desktop
```

But when desktop will be turned on it will catch up all changes.

Whenever you are adding directory to sync inside it there is `.sync/IgnoreList` **note** that it is **not synced** and should be edited on each machine

So if you wish to ignore `node_modules` from being synced you need to add it to all thre machines

And here is what I ended up with for deployment:

[Full example `sync.yml`](sync.yml)

Notes for deployment:

- was forced to change everywhere `55555` to `30555` because of given constraints, make sure for this port to be the same everywhere because it is being used by torrent procol underneath
- if you provide `shared_folders` it will automatically disable UI and ability to add/remove them
- `secret` can be generated like so `docker run -it --rm resilio/sync rslync --generate-secret`
- if you can use persistence volume instead of `hostPath`
- be sure to have same `nodePort` in service as `listening_port` in config

So from now on my desktop mess is synced between machines

![sync](sync.png)
