# Reading optional Vue props when generating Rails ViewComponents

The first surprise when extracting Vue prop types for Ruby was how often `vue-component-meta` returned `kind: "enum"`. Even a plain optional string could end up there. The extractor used that shape for TypeScript unions.

For example, given this declaration,

```ts
type Tone = "quiet" | "loud"
defineProps<{ tone?: Tone }>()
```

the member list looked like this in the metadata.

```json
["undefined", "\"quiet\"", "\"loud\""]
```

Keep the required flag separately. Remove the type marker `undefined` before deciding what the remaining members mean. Do this before stripping quotes, since `"undefined"` could itself be a valid string value.

- A lone `string` means the caller can supply arbitrary text.
- The pair `true` and `false` describes a boolean.
- Quoted strings like `"quiet"` and `"loud"` give a finite list of choices.
- For a mixed union, flag it for review before generating a Ruby inclusion check.

### Turning the metadata into a decision

Here is a reduced JavaScript version for the flat member lists above. Preserve the prop's required flag from the metadata alongside this result. The generated Ruby wrapper can use a finite list for inclusion checks. An opaque result means inspect the original type.

```js
function classify(members) {
  const types = members.filter(t => t !== "undefined")
  if (!types.length) return { kind: "opaque" }
  if (types.every(t => t === "true" || t === "false"))
    return { kind: "primitive", type: "boolean" }
  if (types.length === 1 && ["string", "number", "boolean"].includes(types[0]))
    return { kind: "primitive", type: types[0] }

  const values = []
  for (const t of types) {
    if (typeof t !== "string") return { kind: "opaque" }
    let value
    try { value = JSON.parse(t) } catch { return { kind: "opaque" } }
    if (typeof value !== "string" && !Number.isFinite(value))
      return { kind: "opaque" }
    values.push(value)
  }
  return { kind: "literal-union", values }
}

console.log(classify(["undefined", '"undefined"', '"quiet"']))
// { kind: 'literal-union', values: ['undefined', 'quiet'] }
```

The example accepts JSON-compatible literals. If a default is a TypeScript expression such as a factory call, leave it for review. Evaluating arbitrary source to find a Ruby default would run code during generation.

## Getting examples out of Storybook

A story can point to a shared render function that draws an entire grid. Skipping every such story dropped nine out of ten examples for one component. Each story still had its own `args` describing a useful configuration.

When `render` was just a function identifier, the extractor kept those arguments and left slots unknown. That gives a concrete example to test without guessing which markup the helper renders.

## Where to put Rails behavior

The proposed design put the prop mapping in a generated base class and form-builder integration or validation handling in a handwritten subclass. The practical test for that split is to delete and regenerate the base classes after a Vue upgrade. Any Rails customization that disappears belonged in the subclass.
