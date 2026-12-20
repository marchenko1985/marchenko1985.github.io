# Compile SCSS and scope a reset with Compass

I used the Ruby-based [Compass mixins](http://compass-style.org/docs/reference/compass/) to generate browser-specific CSS in 2011. These commands describe that toolchain. Current [Sass](https://sass-lang.com/) doesn’t include Compass.

Install the Ruby gem

```bash
gem install compass
```

Create a project

```bash
compass create my1
```

Compile the SCSS sources in the generated project (the original used `src`)

```bash
compass compile my1
```

Import the mixin before including it

```scss
@import 'compass/css3/border-radius';

.simple {
  @include border-radius(5px);
}
```

The historical compiler emitted these prefixes

```css
.simple {
  -moz-border-radius: 5px;
  -webkit-border-radius: 5px;
  -o-border-radius: 5px;
  -ms-border-radius: 5px;
  -khtml-border-radius: 5px;
  border-radius: 5px;
}
```

Force a production build

```bash
compass compile -e production --force my1
```

Request compressed output explicitly

```bash
compass compile --output-style compressed --force my1
```

For inline blocks, load the corresponding module

```scss
@import 'compass/css3/inline-block';
```

Include the mixin inside a selector

```scss
.test {
  @include inline-block;
}
```

The most useful feature for me was `nested-reset`. It limited reset rules to a component’s descendants. Other styles could still reach them through inheritance and the cascade.

```scss
@import 'compass/reset/utilities';

.my {
  @include nested-reset;
}
```

Watch the project and rebuild when a source file changes

```bash
compass watch my1
```
