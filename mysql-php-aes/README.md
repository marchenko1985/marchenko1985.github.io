# Check PHP and MySQL AES interoperability with a known plaintext

I compared PHP and MySQL using `Hello World!`. The test checked ciphertext equality, two local round trips and decryption in both directions. The original output was

```text
Encryption is equal
Decryption is equal
```

The [historical comparison](comparison.php.txt) used PHP mcrypt and MySQL’s legacy defaults. The connection details have been removed and the test key replaced. The result only covers that fixture. The old `rtrim` call is not a valid padding check and can corrupt binary data. PHP removed mcrypt in 7.2.

Use `VARBINARY` or `BLOB` for ciphertext. Size the column from the maximum encoded byte length, padding and any metadata the chosen format requires. My old suggestion to add 50% was arbitrary. For new data use a supported authenticated encryption library.

[Original interoperability article](https://www.smashingmagazine.com/2012/05/replicating-mysql-aes-encryption-methods-with-php/)
