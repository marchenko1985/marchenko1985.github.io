# GO Lang AES Encrypt/Decrypt

From time to time there is a need to encrypt/decrypt something

Based on [previous notes](https://github.com/mac2000/cryptography) here is small helper

[Full example `main.go`](main.go)

Notes:

- in my case, it is used to encrypt/decrypt short living cookies, so by intent, i want `key` to be generated each time - aka it will rotate eventually and there is no need to hide/steal it
- in case of persistance is required just pass key from outside
- for AES key must be 32 bytes and IV - 16 bytes
- to simplify things we are writing/reading IV first, and then dealing with rest of the bytes, otherwise they should be passed separate

[Original dependencies and project settings](dependencies.txt)
