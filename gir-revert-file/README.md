# Git revert file

Use case:

We have [commit](https://bitbucket.org/rabotaua/rabota.ua/commits/9657173f88238777370caed2458554eebf4c1287) which broke the build

We suspect that problem appears after edits to csproj files

Task: revert changes to csproj but leave all other changes in place

How:

Take commit hash - `9657173f8`

List of files that we need to rolback - `Rabota4.DAC/Rabota2.DAC.csproj ... RabotaUA/RabotaUA.csproj`

Command:

```bash
git checkout 9657173f8~1 -- file1.csproj file2.csproj
```

Note: `~1` - is kind of delta to previous graph state

Link to original - [Reset or revert a specific file to a specific revision using Git?](https://stackoverflow.com/questions/215718/reset-or-revert-a-specific-file-to-a-specific-revision-using-git)
