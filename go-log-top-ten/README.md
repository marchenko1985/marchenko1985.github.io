# Four Go workers took longer to count IP addresses than one loop

I wanted the ten most frequent client addresses in a log. Each line started with an IP followed by a space. The July 2023 experiment recorded **28.85 ms** for a reader feeding four workers and **17.40 ms** for a sequential pass over the same file.

Those numbers came from one run. The sequential pass ran second and could have benefited from a warm file cache. The timers included sorting and printing. I would use the result to choose a starting implementation, not to predict a speedup on another machine.

## Where the workers met again

The reader sent each line through a channel buffered to 100. Four goroutines took the first field, matched an IPv4 regex and incremented a shared map under a mutex. The sequential version even kept the same locked increment. Very little work happened between a channel receive and the next lock.

There was a separate bug in both versions. I sorted a slice, copied the first ten entries into a map and printed the map. That kept the right set but lost the ranking. For equal counts the original sort also left the cutoff ambiguous.

## The version I would start with

This reconstruction keeps the sorted slice and breaks ties by address. It uses `netip` so it can reject malformed addresses and handle IPv6. It assumes a bare address, without a port, in the first field. Run it with `go run main.go < access.log` using Go 1.18 or later.

```go
package main

import (
    "bufio"
    "fmt"
    "log"
    "net/netip"
    "os"
    "sort"
    "strings"
)

func main() {
    counts := make(map[netip.Addr]int)
    scanner := bufio.NewScanner(os.Stdin)
    scanner.Buffer(make([]byte, 64*1024), 1024*1024)
    for scanner.Scan() {
        field, _, ok := strings.Cut(scanner.Text(), " ")
        if !ok { continue }
        if ip, err := netip.ParseAddr(field); err == nil {
            counts[ip.Unmap()]++
        }
    }
    if err := scanner.Err(); err != nil { log.Fatal(err) }

    ips := make([]netip.Addr, 0, len(counts))
    for ip := range counts { ips = append(ips, ip) }
    sort.Slice(ips, func(i, j int) bool {
        a, b := ips[i], ips[j]
        if counts[a] == counts[b] { return a.Less(b) }
        return counts[a] > counts[b]
    })
    for i, ip := range ips {
        if i == 10 { break }
        fmt.Println(ip, counts[ip])
    }
}
```

With `192.0.2.1` and `::ffff:192.0.2.1`, `Unmap` deliberately counts both against the same address. If parsing becomes expensive enough to parallelize, I would try batches and a private map per worker, merge once at the end, and time repeated passes in alternating order. With many distinct addresses those extra maps can cost more memory than the original.
