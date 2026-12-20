package main

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"encoding/base64"
	"fmt"
)

type Cryptographer struct{ aead cipher.AEAD }

func New() (*Cryptographer, error) {
	key := make([]byte, 32)
	if _, err := rand.Read(key); err != nil {
		return nil, err
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return nil, err
	}
	aead, err := cipher.NewGCMWithRandomNonce(block)
	if err != nil {
		return nil, err
	}
	return &Cryptographer{aead}, nil
}

func (c *Cryptographer) Encrypt(value string) string {
	sealed := c.aead.Seal(nil, nil, []byte(value), []byte("session"))
	return base64.RawURLEncoding.EncodeToString(sealed)
}

func (c *Cryptographer) Decrypt(cookie string) (string, error) {
	data, err := base64.RawURLEncoding.DecodeString(cookie)
	if err != nil {
		return "", err
	}
	value, err := c.aead.Open(nil, nil, data, []byte("session"))
	if err != nil {
		return "", err
	}
	return string(value), nil
}

func main() {
	c, err := New()
	if err != nil {
		panic(err)
	}
	value, err := c.Decrypt(c.Encrypt("Hello, World!"))
	if err != nil {
		panic(err)
	}
	fmt.Println(value)
}
