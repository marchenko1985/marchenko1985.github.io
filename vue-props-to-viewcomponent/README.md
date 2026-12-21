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

## Getting examples out of Storybook

A story can point to a shared render function that draws an entire grid. Skipping every such story dropped nine out of ten examples for one component. Each story still had its own `args` describing a useful configuration.

When `render` was just a function identifier, the extractor kept those arguments and left slots unknown. That gives a concrete example to test without guessing which markup the helper renders.

## Where to put Rails behavior

The proposed design put the prop mapping in a generated base class and form-builder integration or validation handling in a handwritten subclass. The practical test for that split is to delete and regenerate the base classes after a Vue upgrade. Any Rails customization that disappears belonged in the subclass.
