# Can a TypeScript decorator wrap a method without changing its callers?

I wanted to add logging around a method in one place. The original test put `@Loggable2("adder")` on a calculator method. The caller still called `calculator.add(a, b)`. That was enough for a small piece of aspect-oriented programming.

The experiment also included a container that constructed services from their constructor parameters. Both used decorators, but only the container needed runtime type metadata.

## Replace the method once

This is the essential part of the original legacy decorator, simplified to log the method name. Avoid dumping arbitrary arguments and return values into logs.

```ts
function logCall(label: string): MethodDecorator {
  return (_target, key, descriptor: PropertyDescriptor) => {
    const original = descriptor.value
    descriptor.value = function (this: unknown, ...args: unknown[]) {
      console.log(label, String(key))
      return original.apply(this, args)
    }
  }
}
```

The decorator runs when the class is defined. The replacement function runs on every call. A calculator that only adds two arguments hides a common mistake. If I use an arrow function for the replacement or call `original(...args)`, a method reading `this.locale` can lose its receiver.

A second trap is timing an async method. Logging immediately after the call measures how quickly it returned a promise. Making the wrapper itself async changes the return type of synchronous methods. In [demo.ts](demo.ts) I keep the wrapper synchronous and attach `finally` to native promises. Synchronous throws are logged and rethrown. This deliberately small example doesn't handle arbitrary thenables or promises from a different realm. The chained promise also has a different identity.

## Why an empty class decorator did something

The container example had a theme service, a locale service and a user service. It registered constructors under symbols, looked up dependencies using reflected parameter types and cached each instance. In the shorter example I use constructors as map keys directly.

```ts
function injectable(): ClassDecorator {
  return () => {}
}

@injectable()
class Greeter {
  constructor(private locale: Locale) {}
}
```

With the legacy compiler flags below and `reflect-metadata` imported before class definitions, the decorator causes TypeScript to emit metadata. Reading `Reflect.getOwnMetadata('design:paramtypes', Greeter)` returns an array containing the Locale constructor. Resolve that class first and pass the instance to Greeter.

An interface won't survive compilation as its own runtime constructor. Two implementations of the same interface need explicit tokens or factories. A real container would also have to detect circular dependencies and decide when to dispose instances.

## Reproduce both checks

Save demo.ts in an empty directory. I used TypeScript 5.8.3 with the legacy decorator API. Standard TypeScript decorators use a different calling convention and don't support this metadata option.

```sh
npm init -y
npm install typescript@5.8.3 reflect-metadata@0.2.2
npx tsc demo.ts --experimentalDecorators --emitDecoratorMetadata --target ES2022 --module commonjs
node demo.js
```

The test resolved the same Greeter twice, checked the injected greeting and verified that a thrown error reached the caller. The async method called the decorated greeting internally, so I saw two synchronous log lines, then the async completion and the error case.
