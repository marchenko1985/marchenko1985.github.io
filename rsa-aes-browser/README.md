# Interoperability notes from a browser and Node.js encryption demo

We had copied the same string encryption routine between projects for years. Porting it exposed assumptions that a round trip in one language never tested. I wanted a browser to encrypt a message that Node could read and then reverse the direction.

The [browser](index.html.txt) and [Node.js server](index.js.txt) generated separate RSA keys. Each side exchanged its public key and used the recipient’s key to wrap a fresh AES key. The original example used AES-CBC for the body. Its browser settings were a 32-byte key, a 16-byte IV and RSA-OAEP with SHA-1. Public keys used SPKI and private keys used PKCS#8. These details document an old format.

For a compatibility test record the byte encoding of the input, key formats, IV, padding and Base64 boundaries. Compare the recovered plaintext across implementations. Randomized encryption should give different ciphertext on repeated runs.

The demo does not authenticate exchanged public keys or protect the CBC payload against tampering. Keep HTTPS. For a new application use an established authenticated protocol and maintained libraries. [Related cross-language examples](https://github.com/mac2000/cryptography)
