# Schedule separate database and site backups on a LAMP server

I wanted daily, weekly and monthly archives with email reports. I used [AutoMySQLBackup](https://sourceforge.net/projects/automysqlbackup/) for the databases and [Simple Bash Backup](https://sourceforge.net/projects/simplebashbu/) for site files. Their configurations handled retention. Cron only had to launch them once per day.

My original CentOS host lacked the `mail` command, so the file backup couldn’t send its report. Installing `mailx` supplied the missing client. Delivery also depends on the local mail configuration.

## Check the scheduler separately

I linked the scripts into `/etc/cron.daily/` with their `.sh` extensions. Some versions of `run-parts` ignore names containing dots. On systems with the Debian implementation, list the selected jobs without executing them.

```bash
run-parts --test /etc/cron.daily
```

Use executable, administrator-owned scripts in a protected location and extensionless job names when required. Keep database credentials outside the command line. The Windows download step used [Wget](https://gnuwin32.sourceforge.net/packages/wget.htm). Use authenticated encrypted transport and keep archives outside the public web root.

A useful restore check pairs a database dump with the corresponding file archive. Restore both into a disposable instance and open a page with an uploaded attachment.

[Original LAMP backup reference](http://www.nardin.info/2010/07/backup-lamp.html)
