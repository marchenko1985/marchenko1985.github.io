# Let the caller decide what a Go movie store looks like

My `movies` package had a concrete store with methods for listing, adding, updating and resetting movies. A service needed only two of those. I wanted the service to describe those two operations without making the store import the service or explicitly declare that it implemented anything.

The small detail I had forgotten was why I printed two different addresses in the demo. Was I copying the store when I passed it to the constructor?

## Recreate the experiment

Run `go mod init example.org/demo` in an empty directory. Save this reduced version of the provider as `movies/store.go`. The map and lock belong to one store.

```go
package movies

import "sync"

type Movie struct{ ID, Title string }

type Store struct {
    mu sync.RWMutex
    data map[string]Movie
}

func New() *Store { return &Store{data: make(map[string]Movie)} }

func (s *Store) AddMovie(m Movie) {
    s.mu.Lock()
    defer s.mu.Unlock()
    s.data[m.ID] = m
}

func (s *Store) GetMovies() []Movie {
    s.mu.RLock()
    defer s.mu.RUnlock()
    out := make([]Movie, 0, len(s.data))
    for _, m := range s.data {
        out = append(out, m)
    }
    return out
}
```

Put the interface next to the consumer in `main.go`.

```go
package main

import (
    "fmt"
    "example.org/demo/movies"
)

type MoviesStorage interface {
    GetMovies() []movies.Movie
    AddMovie(movies.Movie)
}

type Service struct{ storage MoviesStorage }

func NewService(storage MoviesStorage) Service {
    fmt.Printf("interface variable %p, underlying store %p\n", &storage, storage)
    return Service{storage: storage}
}

func main() {
    s := movies.New()
    fmt.Printf("pointer variable %p, store %p\n", &s, s)
    service := NewService(s)
    service.storage.AddMovie(movies.Movie{ID: "1", Title: "The Matrix"})
    fmt.Println(s.GetMovies()[0].Title)
}
```

Run `go run .`. The first address on each line differs. One is the address of a pointer variable and the other is the address of an interface variable. The second addresses match. The interface holds a copy of the pointer, so the movie added through the service is visible through the original store. No mutex was copied.

Try changing `NewService(s)` to `NewService(*s)`. Compilation fails because the methods have pointer receivers. The fact that Go lets you call a pointer method on an addressable value doesn't put that method in the value type's method set.

A read-only consumer can independently ask for just `GetMovies`. The store need never know about either interface. There is still a dependency on the shared `movies.Movie` type, and returning a separately declared lookalike type would fail the signature check. Move the model to a neutral package if that dependency becomes a problem.
