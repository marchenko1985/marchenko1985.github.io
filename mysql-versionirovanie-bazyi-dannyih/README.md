# Why a MySQL database directory belongs outside version control

The problem in this 2010 XAMPP project was how to share database changes with teammates who already had the website's source in SVN.

The Windows workaround was a file named `mysql/data/my_data_base.sym` containing the absolute path to a database directory inside the project:

```text
D:\xampp\htdocs\my_project\my_data_base
```

That changed where the server looked for files. It did nothing to make those files a consistent snapshot. A checkout could mix table files from one point in time with storage engine state from another. The absolute path also tied the setup to one developer's machine.

For a shared project today, commit ordered SQL migrations and small, sanitized fixtures. Test that a fresh database can be built from them. Keep live database files and backups outside the repository. The `.sym` trick is a historical detail of that Windows setup.
