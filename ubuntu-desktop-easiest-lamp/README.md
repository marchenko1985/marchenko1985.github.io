# Install the Ubuntu LAMP task with tasksel

On my 2011 Ubuntu desktop I used the interactive task selector to install Apache, MySQL and PHP. The second command runs `tasksel` itself. The original `apt-get tasksel` was a typo.

```bash
sudo apt-get install tasksel
sudo tasksel
```

Choose **LAMP server** if that task is available in your release. The optional tools below were part of my development setup. The Ruby packages and PEAR channels are historical, including a retired Google Code repository.

## Haml and Compass

```bash
sudo apt-get install rubygems
sudo gem install haml
sudo gem install compass
```

## PEAR

```bash
sudo apt-get install php-pear
```

## Original PHPUnit, phpDocumentor and Zend commands

```bash
sudo pear channel-discover pear.phpunit.de
sudo pear install phpunit/PHPUnit

sudo pear channel-discover pear.php.net/PhpDocumentor
sudo pear install PhpDocumentor

sudo pear channel-discover zend.googlecode.com/svn
sudo pear install zend/zend

sudo apt-get install zend-framework-bin
```
