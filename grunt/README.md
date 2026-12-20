# Build one JavaScript bundle with Grunt and Uglify

The CLI locates the project’s Grunt installation. The local `grunt-contrib-uglify` plugin provides the task. Install both project dependencies in the directory with `package.json`.

```bash
npm install -g grunt-cli
npm init
npm install grunt --save-dev
npm install grunt-contrib-uglify --save-dev
```

## Gruntfile.js

```js
module.exports = function (grunt) {
  grunt.initConfig({
    uglify: {
      build: {
        files: {
          'dist/scripts.js': ['components/jquery/jquery.js', 'components/bootstrap/docs/assets/js/bootstrap.js']
        }
      }
    }
  })
  grunt.loadNpmTasks('grunt-contrib-uglify')
  grunt.registerTask('default', ['uglify'])
}
```

Running `grunt` invokes the default task and writes `dist/scripts.js`. The array order puts jQuery before Bootstrap. My paths came from a [Bower checkout](../bower/README.md). Check them before diagnosing an empty bundle. [Plugin directory](https://gruntjs.com/plugins).
