# RSA and AES between the browser and the server

We have an piece of code to encrypt/decrypt string which is copy pasted everywhere for decade

You can not imagine how hard it was to migrate this to another language

The rule of thumb: whenever we are talking about cryptogrgaphy we must have openssl and at least one more lanugage examples

Think of this: imagine that we take any engineer and ask him to add encryption, he probably will find something in internet, check that it is working and use it

But what if tomorrow you will tell him that we need to work with that data in another language as well - here is where the pain will begin

Another rule of thumb: DO NOT rely on defaults, they are different which leads to problems when you are trying to migrate things, be as clear as possible, thats the implicit vs explicit story

YoutTube suggested me to watch great video about cryptography concepts

https://www.youtube.com/watch?v=NuyzuNBFWxQ

And I was wondering, OK, we have some basic concepts and examples in nodejs, can we have the same in other languages?

As a results I have put examples of as much as possible implementations in a single place:

https://github.com/mac2000/cryptography

The idea was to have ready to use examples of diffent algorythms without worrying if they will work in another language

Also it was really fun and paintfull at the same time, but at least from now on I do recognize that there are different kinds of RSA keys as well as different paddings

But there is one really cool side effect

Modern JavaScript inside browser can do all actual cryptography tasks

With that in place we can do some crazy things

How about that:

- we are not going to store any secrets and/or keys - everything will be generated on the fly each time
- both client and server have their own RSA keys
- client and server are going to exchange their public keys for followup encrypted transfer
- because RSA has limits we will use AES instead
- and to safely transfer AES key we will use partner RSA key
- which closes the circle - it is like an HTTPS over HTTP

Here is frotnend example:

[Full example `index.html`](index.html.txt)

Here is code for backend:

[Full example `index.js`](index.js.txt)

You may run it like so:

```bash
docker run -it --rm -p 3000:3000 -v ${PWD}/index.js:/code/index.js -v ${PWD}/index.html:/code/index.html -w /code node node index.js
```

Then opep [http://localhost:3000/](http://localhost:3000/) to see detailed explanation

You should see something like that:

![screenshot](screenshot.png)

Partial examples of how the same can by done in other languages can be found [here](https://github.com/mac2000/cryptography)

Examples for AES encrypt/decrypt for dotnet, golang, nodejs, php, python, openssl can be found [here](https://github.com/mac2000/cryptography/tree/main/05_symmetric/aes)

Examples for RSA encryp/decrypt once again for many languages can be found [here](https://github.com/mac2000/cryptography/tree/main/06_asymmetric/rsa/02_pkcs8_private_key_and_spki_public_key/oaep_padding)
