# Separate npm application dependencies from build tools

My Express application needed Express at runtime and [Grunt](../grunt/README.md) during development. `npm install --save-dev` puts Grunt in `devDependencies` so a production install can omit it.

```bash
npm search express
npm init
npm install express
npm install --save-dev grunt
```

The original template used `x` as a wildcard. It does not pin a version.

```json
{
  "name": "example",
  "version": "0.0.0",
  "description": "example",
  "license": "BSD",
  "dependencies": {
    "express": "x"
  },
  "devDependencies": {
    "grunt": "x"
  }
}
```

## Sublime Text snippet

```xml
<snippet>
	<content><![CDATA[{
	"name": "${1:example}",
	"version": "${2:0.0.0}",
	"description": "${3:example}",
	"license": "BSD",
	"dependencies": {
		${4:"express": "x"}
	},
	"devDependencies": {
		${5:"grunt": "x"}
	}
}]]></content>
	<tabTrigger>package</tabTrigger>
	<scope>source.json, text.plain</scope>
</snippet>
```
