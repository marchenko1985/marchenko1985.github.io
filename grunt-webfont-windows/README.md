# Build a Grunt icon font from Windows using a Linux Vagrant guest

I kept the SVG sources on Windows and ran the Linux font tools against the shared `/vagrant` folder. The guest needed Node, FontForge and ttfautohint. With ttfautohint 0.9.7 I hit `malloc(): memory corruption`. I built tag `v1.1` for this experiment.

## Vagrantfile

```ruby
Vagrant.configure("2") do |config|
    config.vm.box = "ubuntu/trusty64"
    config.vm.provision :shell, path: "Provision.sh"
end
```

The Vagrantfile references a provisioning script. The original package repositories and build steps belonged to the 2014 guest. Install the tools separately if revisiting the configuration.

## package.json

```json
{
  "name": "iconfont",
  "version": "1.0.0",
  "dependencies": {},
  "devDependencies": {
    "grunt": "^0.4.5",
    "grunt-webfont": "^0.4.8"
  }
}
```

## Gruntfile.js

```js
module.exports = function (grunt) {
  grunt.initConfig({
    webfont: {
      icons: {
        src: '/vagrant/svg/*.svg',
        dest: '/vagrant/icons',
        options: {
          font: 'ri',
          syntax: 'bootstrap',
          //stylesheet: 'scss',
          relativeFontPath: '/icons',
          htmlDemoTemplate: '/vagrant/template.html',
          templateOptions: {
            classPrefix: 'ri_',
            mixinPrefix: 'ri_'
          }
        }
      }
    }
  })

  grunt.loadNpmTasks('grunt-webfont')

  grunt.registerTask('default', ['webfont'])
}
```

The `icons` target reads `svg/*.svg` and writes the font and styles under `icons`. I used `ri_` as the class prefix and pointed the stylesheet at the served icon directory. Check the font URL from the browser, since `/vagrant` is only the guest path.

## template.html

```html
<!DOCTYPE html>
<html>
  <head>
    <meta charset="utf-8" />
    <title><%= fontBaseName %></title>
    <style>
      html {font-family: sans-serif}

      body {margin: 2em auto; max-width: 60em; background:#F7F7F7; color:#333333}

      ul {
          list-style: none; padding: 0; margin: 0;

          -webkit-column-count:5; -moz-column-count:5; column-count:5;
          -webkit-column-gap:20px; -moz-column-gap:20px; column-gap:20px;
      }
      li {line-height:2em}
      i {display:inline-block; width:32px; text-align:center; font-size: 22px}

      <%= styles %>
    </style>
  </head>
  <body>
    <ul class="icons" id="icons">
      <% for (var glyphIdx = 0; glyphIdx < glyphs.length; glyphIdx++) { var glyph = glyphs[glyphIdx] %>
      <li>
        <i class="<%= classPrefix %><%= glyph %>"></i>
        <%= classPrefix %><%= glyph %>
      </li>
      <% } %>
    </ul>
  </body>
</html>
```
