# Read UML class relationships through PHP examples

Look at what one class knows about another, who owns the state and whether their lifetimes are tied together. Passing an object through a constructor alone does not establish ownership. In the last two diagrams, `implements` realizes an interface and `extends` specializes a class.

## Association

### Unidirectional

A car holds a reference to its engine. The engine has no reference back to the car.

![Unidirectional Association](uml_basics/Association/Unidirectional/UML.svg)

```php
class Engine {}

class Car {
    /**
    * @var Engine
    */
    protected $engine;
}
```

### Bidirectional

A book refers to a person and the person has a collection of books. Updating one reference does not automatically update the other.

![Bidirectional Association](uml_basics/Association/Bidirectional/UML.svg)

```php
class Book {
    /**
    * @var Person
    */
    protected $person;
}

class Person {
    /**
    * @var array Books[]
    */
    protected $books;
}
```

### Composition

Composition means exclusive ownership of a part. Here Slim creates its own container, either immediately or lazily. The design assumes the container belongs to this instance.

![Composition Association](uml_basics/Association/Composition/UML.svg)

```php
class Set {}

class Slim {
    /**
    * @var Set
    */
    protected $container;

    function __construct() {
        $this->container = new Set();
    }

    // -- OR --

    /**
    * @return Set
    */
    public function getContainer() {
        if ($this->container == null) {
            $this->container = new Set();
        }
        return $this->container;
    }
}
```

### Aggregation

Aggregation describes parts that can exist independently. The mailer receives a transport whose lifetime can extend beyond that of the mailer.

![Aggregation Association](uml_basics/Association/Aggregation/UML.svg)

```php
class Swift_Transport {}

class Swift_Mailer {
    /**
    * @var Swift_Transport
    */
    protected $transport;

    /**
    * @param Swift_Transport $transport
    */
    public function __construct(Swift_Transport $transport)
    {
        $this->transport = $transport;
    }

    // -- OR --

    /**
    * @param Swift_Transport $transport ;
    * @return Swift_Mailer
    */
    public static function newInstance(Swift_Transport $transport)
    {
        return new self($transport);
    }
}
```

## Dependency

The controller uses a request in one operation without retaining it.

![Dependency](uml_basics/Dependency/UML.svg)

```php
class Request {}

class HomeController {
    public function indexAction(Request $request) {}
}
```

## Realization (Implementation)

![Implementation](uml_basics/Realization/UML.svg)

```php
interface LoggerInterface {}

class ConsoleLogger implements LoggerInterface {}
```

## Generalization (Inheritance)

![Inheritance](uml_basics/Generalization/UML.svg)

```php
class Response {}

class HttpResponse extends Response {}
```
