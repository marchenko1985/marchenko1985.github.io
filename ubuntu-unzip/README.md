# List and extract a ZIP archive on Ubuntu

Install `unzip` once. Check the archive layout with `-l` so you know whether the files already sit inside a top-level folder. Extract as your regular user into a fresh directory.

```bash
sudo apt-get install unzip
unzip -l wordpress.zip
unzip wordpress.zip -d extracted
```
