# Which Nx libraries can go when an application is retired?

My first script walked the dependencies of an application and printed an Nx remove command for each project it reached. The generator could refuse a removal when something still depended on it. That left me working out the order by trial and error.

The important question runs in the opposite direction. **Who else depends on the projects I just found?** If a second app uses a shared button, the button's icon library must survive too, even when the second app never imports the icon directly.

## Cross the boundary once, then follow the dependencies

The PowerShell experiment used `npx nx dep-graph --file=graph.json`. A companion JavaScript file imported private Nx helpers. This reconstruction uses the exported graph instead. With newer Nx versions try `npx nx graph --file=graph.json`.

Save this as `candidates.cjs` and run `node candidates.cjs shop` next to the export.

```js
const { nodes, dependencies } = require("./graph.json").graph;
const root = process.argv[2];
const projects = Object.keys(nodes);
if (!projects.includes(root)) throw Error("Unknown project");

function reachable(starts) {
  const seen = new Set();
  const todo = [...starts];
  while (todo.length) {
    const name = todo.pop();
    if (seen.has(name)) continue;
    seen.add(name);
    for (const { target } of dependencies[name] ?? []) {
      if (Object.hasOwn(nodes, target)) todo.push(target);
    }
  }
  return seen;
}

const retiring = reachable([root]);
const outside = projects.filter(p => !retiring.has(p));
const needed = reachable(outside);
if (needed.has(root)) throw Error("Another project depends on the app");

for (const name of [...retiring].sort()) {
  console.log(needed.has(name) ? "keep" : "review", name);
}
```

Try this small `graph.json` with Node 18 or later.

```json
{
  "graph": {
    "nodes": {"shop": {}, "cart": {}, "admin": {}, "button": {}, "icon": {}},
    "dependencies": {
      "shop": [{"target": "cart"}, {"target": "button"}],
      "admin": [{"target": "button"}],
      "button": [{"target": "icon"}]
    }
  }
}
```

The candidates are `shop` and `cart`. Both `button` and `icon` stay. Starting the second walk at every outside project also protects a library used only by a test project or another library. The visited set handles cycles. External npm packages are outside the project set.

The output is a review list in alphabetical order. Check CI, deployment manifests, runtime imports and independently published packages before removing anything. Remove consumers first, regenerate the graph and build the remaining applications. For [enabling strict mode](../../06/nx-strict-order/README.md) I wanted the opposite order, starting with dependencies.
