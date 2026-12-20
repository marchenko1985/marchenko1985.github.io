# Keep Knockout computed values bound to a CoffeeScript model

Both computed callbacks use `=>` so `@firstName` and `@fullName` resolve on the instance. Changing the first name updates the greeting through the full name. Pass `sayHello` as a callback and it keeps its receiver. The thin-arrow `sayHi` expects a method call.

```coffee
class @Model
    constructor: ()->
        # constructor-local variable
        hi = 'Hello, '

        # public observable member examples
        @firstName = ko.observable 'Alexandr'
        @lastName = ko.observable 'Marchenko'

        # public computed member example
        @fullName = ko.computed =>
            @firstName() + ' ' + @lastName()

        # another computed that uses captured local variable
        @greeting = ko.computed =>
            hi + @fullName()

    # public method (bound to the instance)
    sayHello: => alert @greeting()

    # public method (shared prototype method)
    sayHi: -> alert @greeting()

# example how to apply bindings
$ -> ko.applyBindings new Model
```
