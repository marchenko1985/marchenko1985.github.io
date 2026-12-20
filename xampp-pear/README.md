# XAMPP Pear

**List installed packages**

```bash
C:\xampp\php\pear.bat list
```

**Install package with all dependencies**

```bash
C:\xampp\php\pear.bat install PACKAGE -a
```

**Help**

```bash
C:\xampp\php\pear.bat help COMMAND
```

**Upgrade**

```bash
C:\xampp\php\pear.bat upgrade-all
```

**Channels**

[Guide users commandline channels](http://www.developertutorials.com/pear-manual/guide.users.commandline.channels.html)

**PEAR.INI**

Add `PHP_PEAR_SYSCONF_DIR` sys variable that point to php’s dir

**BETA**

To install beta use something like this:

```bash
pear install channel://pear.php.net/PEAR_Frontend_Web-0.7.5
```

**Pear webinstaller**

```bash
pear install pear/PEAR#webinstaller
```
