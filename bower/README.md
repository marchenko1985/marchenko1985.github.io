# Read a legacy Bower manifest and resolve jQuery versions

I used [Bower](https://bower.io/) to fetch browser libraries separately from npm build tools. It required Node, npm and Git. These commands explain a 2013 checkout. Bower is no longer maintained for new projects.

```bash
npm install -g bower
bower init
bower search jquery
bower install jquery#1.8.x
bower uninstall jquery
```

The version after `#` selects the jQuery 1.8 series. Check the actual component directory before reusing the [Grunt build](../grunt/README.md).

```json
{
  "name": "example",
  "version": "0.0.0",
  "ignore": ["**/.*", "node_modules", "components"],
  "dependencies": {
    "bootstrap": "x"
  },
  "devDependencies": {
    "qunit": "1.x"
  }
}
```

I also used this Sublime Text snippet to create the manifest.

```xml
<snippet>
	<content><![CDATA[{
	"name": "${1:example}",
	"version": "${2:0.0.0}",
	"ignore": [
		"**/.*",
		"node_modules",
		"components"
	],
	"dependencies": {
		${3:"bootstrap": "x"}
	},
	"devDependencies": {
		${4:"qunit": "1.x"}
	}
}]]></content>
	<tabTrigger>bower</tabTrigger>
	<scope>source.json, text.plain</scope>
</snippet>
```
