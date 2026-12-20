package main

import (
	"encoding/json"
	"fmt"
	"net/http"
)

func main() {
	r := NewRepository("https://catfact.ninja/fact")
	fact, err := r.GetRandomFactAboutCats()
	if err != nil {
		panic(err)
	}
	fmt.Println(fact)
}

type repository struct {
	address string
	client  *http.Client
}

func NewRepository(address string) *repository {
	return &repository{
		address: address,
		client:  &http.Client{},
	}
}

func (r *repository) GetRandomFactAboutCats() (string, error) {
	resp, err := r.client.Get(r.address)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("unexpected HTTP status %d", resp.StatusCode)
	}
	var data struct {
		Fact string `json:"fact"`
	}
	err = json.NewDecoder(resp.Body).Decode(&data)
	if err != nil {
		return "", err
	}
	return data.Fact, nil
}
