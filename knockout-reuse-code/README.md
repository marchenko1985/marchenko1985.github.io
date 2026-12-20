# Initialize a Knockout child model with its parent constructor

Calling `Parent.apply` with the child as `this` creates fresh observables and computed values for every instance. This fixes the shared-state problem in the [earlier inheritance example](../../../2013/01/knockout-inheritance/README.md).

```js
function Parent(name) {
  var self = this
  self.name = ko.observable(name)
  self.message = ko.computed(function () {
    return 'Hello ' + self.name()
  })
  self.sayHi = function () {
    alert(self.message())
  }
}
```

```js
function Child() {
  var self = this
  Parent.apply(self, ['Alex'])
  //ko.utils.extend(self, new Parent('Alex')); // another way
  // From now there is all methods and properties of Parent model
  self.sayHi()
}
```

The constructor call supplies the parent’s instance members. It leaves the child’s prototype chain unchanged. Copying members from a separate parent object can leave closures pointing at that other object.
