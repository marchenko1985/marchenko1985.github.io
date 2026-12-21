import 'reflect-metadata'

function timed(label: string): MethodDecorator {
  return (_target, key, descriptor: PropertyDescriptor) => {
    const original = descriptor.value
    descriptor.value = function (this: unknown, ...args: unknown[]) {
      const start = performance.now()
      const finish = () => console.log(label, String(key),
        Math.round(performance.now() - start), 'ms')
      try {
        const result = original.apply(this, args)
        if (result instanceof Promise) return result.finally(finish)
        finish()
        return result
      } catch (error) {
        finish()
        throw error
      }
    }
  }
}

function injectable(): ClassDecorator {
  return () => {}
}

class Locale {
  prefix = 'Hello'
}

@injectable()
class Greeter {
  constructor(private locale: Locale) {}

  @timed('sync')
  greet(name: string) { return this.locale.prefix + ', ' + name }

  @timed('async')
  async later(name: string) { return this.greet(name) }

  @timed('error')
  fail() { throw new Error('expected') }
}

type Constructor<T = any> = new (...args: any[]) => T
const instances = new Map<Constructor, unknown>()

function resolve<T>(type: Constructor<T>): T {
  if (!instances.has(type)) {
    const deps: Constructor[] = Reflect.getOwnMetadata('design:paramtypes', type) ?? []
    instances.set(type, new type(...deps.map(dep => resolve(dep))))
  }
  return instances.get(type) as T
}

async function run() {
  const service = resolve(Greeter)
  if (service !== resolve(Greeter)) throw new Error('Expected one instance')
  if (service.greet('Ada') !== 'Hello, Ada') throw new Error('Lost receiver')
  if (await service.later('Lin') !== 'Hello, Lin') throw new Error('Lost result')
  try { service.fail() }
  catch (error) {
    if (error instanceof Error && error.message === 'expected') return
    throw error
  }
  throw new Error('Exception was swallowed')
}
run().catch(error => { throw error })
