package main

import (
	"bytes"
	"crypto/sha512"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"net/http"
	"net/url"
	"os"
	"path"
)

var online bool
var target string
var cache string
var port int

type CacheRequest struct {
	Method string
	Path   string
	Body   []byte
}

type CacheResponse struct {
	Status int
	Header http.Header
	Body   []byte
}

type CacheEntry struct {
	Request  CacheRequest
	Response CacheResponse
}

func main() {
	flag.StringVar(&target, "target", "https://api.nuget.org", "proxy target")
	flag.StringVar(&cache, "cache", "./cache", "cache directory")
	flag.BoolVar(&online, "online", true, "online mode")
	flag.IntVar(&port, "port", 8080, "port to listen")
	flag.Parse()

	fmt.Println("nucache")
	fmt.Println()
	fmt.Println("target:", target)
	fmt.Println("cache:", cache)
	fmt.Println("online:", online)
	fmt.Println("port:", port)
	fmt.Println()
	fmt.Println("commands to switch between proxy and nuget:")
	fmt.Println("  dotnet nuget list source")
	fmt.Println("  dotnet nuget remove source nuget.org")
	fmt.Printf("  dotnet nuget add source http://localhost:%d/v3/index.json --name=nuget.org\n", port)
	fmt.Println("  dotnet nuget add source https://api.nuget.org/v3/index.json --name=nuget.org")
	fmt.Println()
	fmt.Println("commands to switch online/offline:")
	fmt.Printf("  curl http://localhost:%d/online\n", port)
	fmt.Printf("  curl http://localhost:%d/offline\n", port)
	fmt.Println()
	fmt.Println("notes:")
	fmt.Println("- in online mode cache is not used at all, but all ok'ish responses are saved")
	fmt.Println("- in offline mode network is not used at all, only saved cache entries are used")
	fmt.Println("- switch between modes is manual")
	fmt.Println("- there is no concept of time to live, cache entries live forever")
	fmt.Println("- to renew cache entry just switch to online mode")
	fmt.Println("- to remove cache entry just delete its file")
	fmt.Println()
	fmt.Println("example of online log:")
	fmt.Println("Status: online, Method: GET, Path: /whatever, Key: 475676e11...")
	fmt.Println()
	fmt.Println("example of offline log:")
	fmt.Println("Status: offline, Cache: HIT, Method: GET, Path: /whatever, Key: 475676e11...")
	fmt.Println()
	fmt.Println()

	t, err := url.Parse(target)
	if err != nil {
		log.Fatal(err)
	}

	http.HandleFunc("/offline", func(w http.ResponseWriter, r *http.Request) {
		online = false
		fmt.Fprintf(w, "offline\n")
	})

	http.HandleFunc("/online", func(w http.ResponseWriter, r *http.Request) {
		online = true
		fmt.Fprintf(w, "online\n")
	})

	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		var err error
		if online {
			err = onlineHandler(w, r, t)
		} else {
			err = offlineHandler(w, r)
		}
		if err != nil {
			fmt.Println(err)
			w.WriteHeader(500)
			w.Write([]byte(err.Error()))
		}
	})

	log.Fatal(http.ListenAndServe(fmt.Sprintf(":%d", port), nil))
}

func onlineHandler(w http.ResponseWriter, r *http.Request, t *url.URL) error {
	e := CacheEntry{
		Request: CacheRequest{
			Method: r.Method,
			Path:   r.URL.String(),
			Body:   reuse(r),
		},
		Response: CacheResponse{},
	}
	k := key(e.Request)
	fmt.Printf("Status: online, Method: %s, Path: %s, Key: %s\n", r.Method, r.URL, k)

	r.Host = t.Host
	r.URL.Scheme = t.Scheme
	r.URL.Host = t.Host
	r.RequestURI = ""

	res, err := http.DefaultClient.Do(r)
	if err != nil {
		return err
	}

	resb, err := io.ReadAll(res.Body)
	if err != nil {
		return err
	}
	res.Body = io.NopCloser(bytes.NewReader(resb))

	e.Response.Status = res.StatusCode
	e.Response.Header = res.Header
	e.Response.Body = resb

	eb, err := json.Marshal(e)
	if err != nil {
		return err
	}

	if res.StatusCode < 400 {
		err = os.WriteFile(path.Join(cache, k), eb, 0644)
		if err != nil {
			return err
		}
	}

	transmit(w, e.Response)
	return nil
}

func offlineHandler(w http.ResponseWriter, r *http.Request) error {
	k := key(CacheRequest{
		Method: r.Method,
		Path:   r.URL.String(),
		Body:   reuse(r),
	})

	b, err := os.ReadFile(path.Join(cache, k))
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			code := 404
			fmt.Printf("Status: offline, Cache: MISS, Method: %s, Path: %s, Key: %s, Status: %d\n", r.Method, r.URL, k, code)
			w.WriteHeader(code)
			return nil
		}
		return err
	}

	var e CacheEntry
	err = json.Unmarshal(b, &e)
	if err != nil {
		return err
	}

	fmt.Printf("Status: offline, Cache: HIT, Method: %s, Path: %s, Key: %s, Status: %d\n", r.Method, r.URL, k, e.Response.Status)
	transmit(w, e.Response)
	return nil
}

func reuse(r *http.Request) []byte {
	b, _ := io.ReadAll(r.Body)
	r.Body = io.NopCloser(bytes.NewBuffer(b))
	return b
}

func transmit(w http.ResponseWriter, r CacheResponse) {
	for k, vv := range r.Header {
		for _, v := range vv {
			r.Header.Add(k, v)
		}
	}
	w.WriteHeader(r.Status)
	w.Write(r.Body)
}

func key(r CacheRequest) string {
	h := sha512.New()
	h.Write([]byte(r.Method))
	h.Write([]byte(r.Path))
	h.Write(r.Body)
	bs := h.Sum(nil)
	return fmt.Sprintf("%x", bs)
}
