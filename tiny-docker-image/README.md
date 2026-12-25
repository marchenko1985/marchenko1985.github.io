# How small can a Docker image get if all it does is say hello?

The mini challenge in October 2020 was to build the smallest Docker image we could. Somebody suggested C. Once the image contained a single executable, I got curious about how much of that executable I could remove by writing the program in assembly.

## Start with an empty filesystem

Save this as `main.c`.

```c
#include <stdio.h>

int main (void)
{
	printf ("Hello World\n");
}
```

The original build used the GCC image as a workshop and copied just the result into an empty image. Here's the trimmed Dockerfile.

```dockerfile
FROM gcc AS build
WORKDIR /code
COPY main.c .
RUN gcc -o main -static main.c

FROM scratch
COPY --from=build /code/main /main
ENTRYPOINT ["/main"]
```

The exec form matters because there's no shell to interpret a command. There's no dynamic loader either. Static linking solves that problem by bringing the required library code along inside the executable.

## Skip the C runtime

All I needed from Linux was a way to write a string to standard output and exit. This was my original `hello.s` for 32-bit x86 Linux.

```asm
.data
msg:
  .ascii "Hello, world!\n"
  .set len, . - msg

.text

.globl _start
_start:
  # write
  mov $4,   %eax
  mov $1,   %ebx
  mov $msg, %ecx
  mov $len, %edx
  int $0x80

  # exit
  mov $1,   %eax
  xor %ebx, %ebx
  int $0x80
```

Execution starts at `_start`. The first interrupt requests system call 4 (`write`) with file descriptor 1, the address of the string and its length. The assembler calculates the length by subtracting the address of the first byte from the position just after the string. The second interrupt requests system call 1 (`exit`) with status zero.

The assembly Dockerfile used the same two stages.

```dockerfile
FROM gcc AS build
WORKDIR /code
COPY hello.s .
RUN as --32 hello.s -o hello.o
RUN ld -melf_i386 -s hello.o -o hello

FROM scratch
COPY --from=build /code/hello /hello
ENTRYPOINT ["/hello"]
```

## The 96 bytes that made it run here

When I revisited the challenge, Docker built the image but running it gave me `exec /hello: exec format error`. The host was x86-64 and couldn't execute this 32-bit binary. A container still relies on the host kernel.

Here's a new x86-64 Linux version. The system call numbers and argument registers change along with the instruction used to enter the kernel.

```asm
.section .rodata
msg: .ascii "Hello, world!\n"
.set len, . - msg
.text
.globl _start
_start:
  mov $1, %eax
  mov $1, %edi
  lea msg(%rip), %rsi
  mov $len, %edx
  syscall

  mov $60, %eax
  xor %edi, %edi
  syscall
```

To try it, save this version as `hello.s` and replace the two assembly build commands with these.

```dockerfile
RUN as --64 hello.s -o hello.o
RUN ld -s hello.o -o hello
```

On an x86-64 Linux Docker host, use the same commands for each Dockerfile.

```sh
docker build -t tiny-hello .
docker run --rm tiny-hello
docker image inspect --format '{{.Size}}' tiny-hello
```

## What took up the space?

I rebuilt the binaries locally with GCC 14.2.0 and GNU binutils 2.44 and copied each into its own scratch image. These are measurements from the revisit. The original Dockerfiles used an unpinned GCC image, so the numbers will vary.

| Build | Executable bytes | Docker run |
| --- | ---: | --- |
| Static C | 758,448 | Hello World |
| Original i386 assembly | 8,392 | Exec format error |
| New x86-64 assembly | 8,488 | Hello, world! |

Docker reported the same size as the executable for each of these single-file images. Registry compression and image metadata affect the download size.

The original comparison gave assembly a head start. The linker flag `-s` stripped symbols from the assembly executable. Running `strip -o stripped main` on the C build brought it down to 676,288 bytes. Most of the difference remained.

The useful trick was going straight to the kernel. C can do that too. And even the assembly executable still has ELF headers and alignment gaps. Run `readelf -lW hello` and compare the file offsets of the loadable segments to see where the next few kilobytes might be hiding.
