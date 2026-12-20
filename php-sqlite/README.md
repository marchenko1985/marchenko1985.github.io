# Compare Doctrine DBAL, PDO and SQLite3 with one in-memory PHP query

Each example creates a fresh in-memory database, inserts one user and filters on `age > 10`. Expect `Alexandr Marchenko (29)`. SQLite concatenates the name with `||`. Keep the same connection through the whole test or the in-memory table disappears.

The DBAL version uses the older statement API. In the PDO example the option key is `PDO::ATTR_ERRMODE`. The earlier snippet accidentally used the exception mode itself as the key. With SQLite3, `execute` returns the result object that supplies `fetchArray`.

## DBAL

```php
<?php
use Doctrine\DBAL\Configuration;
use Doctrine\DBAL\DriverManager;

require_once 'vendor/autoload.php';

$connection = DriverManager::getConnection([
    'driver' => 'pdo_sqlite',
    //'path' => 'database.sqlite3',
    'memory' => true
], new Configuration());


$connection->exec("CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    age INTEGER DEFAULT 0
)");

$connection->insert('users', ['first_name' => 'Alexandr', 'last_name' => 'Marchenko', 'age' => 29]);

$stmt = $connection->prepare("SELECT first_name || ' ' || last_name AS full_name, age FROM users WHERE age > :age");

$stmt->execute(['age' => 10]);

while($user = $stmt->fetch(PDO::FETCH_ASSOC)) {
    echo $user['full_name'] . ' (' . $user['age'] . ')' . PHP_EOL;
}
```

## PDO

```php
<?php
$connection = new PDO('sqlite::memory:', null, null, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
//$connection = new PDO('sqlite:database.sqlite3', null, null, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);


$connection->exec("CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    age INTEGER DEFAULT 0
)");

$stmt = $connection->prepare("INSERT INTO users VALUES(NULL, :first_name, :last_name, :age)");
$stmt->execute(['first_name' => 'Alexandr', 'last_name' => 'Marchenko', 'age' => 29]);

$stmt = $connection->prepare("SELECT first_name || ' ' || last_name AS full_name, age FROM users WHERE age > :age");

$stmt->execute(['age' => 10]);

while($user = $stmt->fetch(PDO::FETCH_ASSOC)) {
    echo $user['full_name'] . ' (' . $user['age'] . ')' . PHP_EOL;
}
```

## SQLite3

```php
<?php
$connection = new SQLite3(':memory:');
//$connection = new SQLite3('database.sqlite3');


$connection->exec("CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    age INTEGER DEFAULT 0
)");

$stmt = $connection->prepare("INSERT INTO users VALUES(NULL, :first_name, :last_name, :age)");
$stmt->bindValue(':first_name', 'Alexandr');
$stmt->bindValue(':last_name', 'Marchenko');
$stmt->bindValue(':age', 29);
$stmt->execute();

$stmt = $connection->prepare("SELECT first_name || ' ' || last_name AS full_name, age FROM users WHERE age > :age");
$stmt->bindValue(':age', 10);
$result = $stmt->execute();
while($user = $result->fetchArray(SQLITE3_ASSOC)) {
    echo $user['full_name'] . ' (' . $user['age'] . ')' . PHP_EOL;
}
```
