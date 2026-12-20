# Checking which PEAR installation XAMPP uses on Windows

When several PHP installations share a machine, run the PEAR launcher from the same XAMPP directory as PHP. Compare the package directory with the include path before reinstalling a package.

```cmd
C:\xampp\php\pear.bat list
C:\xampp\php\pear.bat config-get php_dir
C:\xampp\php\php.exe -r "echo get_include_path();"
C:\xampp\php\pear.bat help install
```

The old setup used `PHP_PEAR_SYSCONF_DIR` to point at the directory containing `pear.ini`. In a command prompt, set it for the current session and check the effective configuration.

```cmd
set "PHP_PEAR_SYSCONF_DIR=C:\xampp\php"
C:\xampp\php\pear.bat config-show
```

To install a specific package with its optional dependencies, replace `PACKAGE` with its actual name.

```cmd
C:\xampp\php\pear.bat install -a PACKAGE
```

The original notes also used `channel://pear.php.net/PEAR_Frontend_Web-0.7.5` to pin a beta release. That was the version syntax for a historical web installer. For a missing class, check PHP's actual include path first. A blanket `upgrade-all` can change every project sharing the installation.
