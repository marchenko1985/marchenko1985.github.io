# What did a Docker container write before it crashed?

A process exits before I can open a shell. Restarting it might overwrite the file I want to inspect. My old Docker workshop had a useful trick for this. Docker keeps the writable layer of a stopped container until the container is removed.

## Reproduce a failed run

Here is a small reconstruction. Leave out `--rm` and run the commands interactively because the first command deliberately exits with status 7.

```sh
docker run --network none --name failed-job ruby:3.3-alpine \
  sh -c 'echo started; echo stopped > /tmp/result; exit 7'
docker logs failed-job
docker inspect --format '{{.State.ExitCode}}' failed-job
docker diff failed-job
```

The log only says `started`. On Docker 29.9.2 I also saw these changes.

```text
C /tmp
A /tmp/result
```

`C` means changed, `A` added and `D` deleted. The directory changed because the process added a file. To read it without starting the container, ask Docker to stream a tar archive to standard output and extract the contents to the terminal.

```sh
docker cp failed-job:/tmp/result - | tar -xOf -
```

That printed `stopped`. For a binary file, copy it to a fresh local path instead.

## When the path is unknown

```sh
docker ps -a -s --filter name=failed-job
docker inspect --format '{{json .Mounts}}' failed-job
docker export failed-job | tar -tf - | grep '^tmp/'
```

The first size in the size column measures the writable layer. The virtual size includes image layers that other containers can share. Neither tells you how much space the logs or mounted volumes consume.

The export lists the merged filesystem, including unchanged image files. If a volume covers a directory, the export shows the underlying directory from the container filesystem. Inspect the actual volume separately before concluding the application lost its data.

Once finished with this example, remove the test container with `docker rm failed-job`.
