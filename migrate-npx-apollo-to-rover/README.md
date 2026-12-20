# Replace Apollo service:check and service:push with Rover

The older Apollo CLI accepted a running GraphQL endpoint. Rover’s subgraph commands take SDL. Use `subgraph introspect` to obtain the federation schema and pass it through standard input with `--schema -`. I used `dracula@dev` as the graph reference and `FOO` as the registered subgraph name.

Install [Rover](https://www.apollographql.com/docs/rover/) and supply `APOLLO_KEY` through the environment. For the replacement for `service:check` I queried the local development instance.

```bash
set -o pipefail
rover subgraph introspect http://localhost:5000/graphql |
  rover subgraph check dracula@dev --name FOO --schema -
```

The equivalent of `service:push` publishes to the selected variant. The router can use an internal address different from the one reached by the build agent.

```bash
rover subgraph introspect https://foo.dev.example.org/graphql |
  rover subgraph publish dracula@dev --name FOO --routing-url http://foo/graphql --schema -
```

My original commands used different casing for the name. Match the registered name exactly. For CI save the SDL and check and publish that same file so a deployment between the two operations cannot change the schema.
