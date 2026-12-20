# Create and extract ZIP archives on Ubuntu

To keep a folder name at the archive root, change to its parent before running `zip -r`. Passing an absolute path can preserve more directory components than you intended. See [how to inspect the contents first](../../01/ubuntu-unzip/README.md).

Install both tools

```bash
sudo apt-get install zip
sudo apt-get install unzip
```

Extract the archive

```bash
unzip myarchive.zip
```

Archive a directory recursively

```bash
cd /path/to/my
zip -r myarchive.zip folder
```

http://help.ubuntu.com/community/FileCompression

http://ubuntuforums.org/showthread.php?t=83877
