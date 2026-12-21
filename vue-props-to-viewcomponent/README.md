# Checking Vue props and slots that TypeScript can't see in Rails

After we introduced TypeScript into a Rails app, we started looking for mistakes that could still slip through. Suppose we rename a prop in a Vue component and update every TypeScript caller. The type checker is happy. A Rails ViewComponent can still be building a Ruby hash with the old key and handing it to Vue at runtime.

We tried two ways to catch more of these mistakes. For existing handwritten wrappers we compared what Ruby sends with what Vue declares. For new wrappers we explored generating the repetitive mapping from the same Vue metadata.

## What a green TypeScript build can miss

Here's a small example of the Vue side.

```vue
<script setup lang="ts">
defineProps<{
  label: string
  tone?: "quiet" | "loud"
  dismissible?: boolean
}>()
</script>

<template>
  <slot name="prefix" />
  {{ label }}
  <slot />
</template>
```

The Rails side still looks like this.

```ruby
class BadgeComponent < ViewComponent::Base
  renders_one :icon

  def initialize(label: nil, tone: nil, compact: false)
    @props = { label: label, tone: tone, compact: compact }
  end

  def call
    render_vue("ui-badge", @props)
  end
end
```

Try calling `BadgeComponent.new` without arguments. Ruby accepts it. The hash now contains `label: nil`. With ordinary JSON serialization Vue receives `"label": null` even though its declaration requires a string. Checking only that both sides have a key named `label` would miss the problem.

There is a second subtlety here. An optional `tone` can be absent. Sending `null` is a different choice. If omission is intended, build the hash with just `label` and add `tone` only when supplied. That conditional assignment is also harder to analyze statically.

## Compare the two sides without booting Rails

The original report generated a JSON catalog from the Vue project using `vue-component-meta`. It indexed components by the tag passed to `render_vue`. That lets a Ruby class and a Vue component have different names. Despite the experiment's name, `storybook-diff`, the comparison didn't need screenshots or a running Storybook.

On the Ruby side, Prism parses the source into a syntax tree. I looked for the literal tag in `render_vue`, symbol keys in the hash assigned to `@props`, named slots declared with `renders_one` and optional keyword parameters in `initialize`. The original also looked in sibling ERB templates for literal tags and handled some helper methods returning hashes.

I ran the original report on the synthetic badge above and a reduced catalog. To reproduce the five findings, download [check.rb](check.rb) and [badge.rb](badge.rb) into one directory. The small reconstruction includes the catalog inline. I tested it with Ruby 3.3 and Prism 0.19.0.

```bash
ruby check.rb badge.rb
```

```text
Ruby only: ["compact"]
Vue only: ["dismissible"]
Required in Vue, optional in Ruby: ["label"]
Ruby-only slots: ["icon"]
Vue-only slots: ["prefix"]
```

These findings deserve different responses.

- Check whether `compact` still does anything. Vue may treat an undeclared prop as a fallthrough attribute. A successful render doesn't prove the old behavior survived.
- Decide whether Rails callers need `dismissible` at all. A wrapper can intentionally offer fewer options.
- Change `label: nil` to `label:` and run the check again. The warning disappears and Ruby rejects an omitted keyword. A caller can still explicitly pass `nil`.
- Check the template before replacing `icon` with `prefix`. The names alone can't tell us whether the slots serve the same purpose. The report excluded the default slot because ordinary block content needn't have a named declaration.

The key comparison is small enough to keep visible.

```ruby
stale = sent - vue[:props]
unexposed = vue[:props] - sent
possibly_missing = vue[:required] & sent & optional
```

That last line assumes the prop and keyword have the same name. The original also tried the snake_case equivalent of a camelCase prop and skipped this test for form wrappers that accepted an options hash. It suggested possible renames by substring and edit distance. I'd keep those as review hints.

The main limitation is that we parsed syntax. A later `@props[:compact] = true if small?` can change the hash. A wrapper rendering a tooltip around a badge can have two valid tags. The original selected the first recognized tag, which can compare the badge's props against the tooltip. The small checker stops on multiple literal tags. I would keep skipped wrappers visible alongside the findings.

## What if the prop name stays the same?

Try changing the allowed tones from `"quiet" | "loud"` to `"quiet" | "bold"`. The entire report stays the same. A Rails caller passing `"loud"` is now out of date. This is where generating a Ruby validation from Vue's type information becomes useful.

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
