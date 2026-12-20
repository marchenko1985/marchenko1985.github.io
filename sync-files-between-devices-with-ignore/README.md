# Sync a desktop and laptop while ignoring node_modules

My desktop and MacBook were rarely online together. I ran a third [Resilio Sync](https://www.resilio.com/individuals/) peer on an always-on server. It could receive changes from the laptop and pass them to the desktop later.

```mermaid
sequenceDiagram
    Laptop->>Server: Upload changes while the desktop is offline
    Server->>Desktop: Sync when the desktop comes online
    Desktop->>Server: Return later edits
    Server->>Laptop: Catch up on reconnect
```

The easy detail to miss was that `.sync/IgnoreList` is **local to each peer**. I added `node_modules` on all three machines. Review the [ignore rules](https://help.resilio.com/hc/en-us/articles/205458165-Ignoring-files-in-Sync-Ignore-List-) before syncing an existing project.

The [Kubernetes deployment](sync.yml) used Resilio Sync 2.7.2. I changed the default 55555 to 30555 to fit the NodePort range. The service port, pod port and `listening_port` had to agree. Defining `shared_folders` in the configuration disabled interactive folder management in that setup.

The manifest illustrates the layout with a placeholder share key. Keep the real configuration in a Secret. A host path ties the server copy to one node. Use persistent storage if the pod can move. Replicating deletions between peers is also a reason to keep separate backups.

![The synchronized folder in Resilio Sync](sync.png)
