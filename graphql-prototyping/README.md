# Prototyping a GraphQL API with Apollo Server and Node.js

To try a query shape before building a database, put the schema, three sample users and two resolvers in one file. Changing the query or the filter then takes a single edit.

The August 2024 example used an unpinned Apollo dependency and `nodemon`. This revision uses Apollo Server 5, GraphQL 16 and Node's built-in watch mode. Use Node.js 22 or 24.

```bash
mkdir playground
cd playground
npm init -y
npm install @apollo/server@5 graphql@16
```

Save the following as `playground.mjs`. If you create the file from Bash, use a quoted heredoc delimiter such as `<<'EOF'`. An unquoted delimiter lets Bash interpret the JavaScript backticks and expand `${url}` before Node sees them.

```javascript
import { ApolloServer } from '@apollo/server'
import { startStandaloneServer } from '@apollo/server/standalone'

const typeDefs = `#graphql
type User {
  id: ID!
  username: String!
}

type Query {
  me: User
  users(name: String): [User!]!
}
`

const db = {
  users: [
    { id: '1', username: 'mac' },
    { id: '2', username: 'vadim' },
    { id: '3', username: 'toma' },
  ],
}

const resolvers = {
  Query: {
    me: () => db.users.find(u => u.username === 'mac'),
    users: (_, { name }) => (name ? db.users.filter(u => u.username.includes(name)) : db.users),
  },
}

const server = new ApolloServer({ typeDefs, resolvers })
const { url } = await startStandaloneServer(server, {
  listen: { host: '127.0.0.1', port: 4000 },
})
console.log(url)
```

Start the server with `node --watch playground.mjs`. In a second terminal, query both fields in one request.

```bash
curl -sS http://127.0.0.1:4000/ \
  -H 'Content-Type: application/json' \
  --data '{"query":"{ me { username } users(name: \"di\") { id username } }"}'
```

Only `vadim` contains `di`. The filter applies to `users` and leaves `me` unchanged.

```json
{"data":{"me":{"username":"mac"},"users":[{"id":"2","username":"vadim"}]}}
```

Omit `name` to list everyone. The filter uses JavaScript's case-sensitive `includes`. The `me` resolver always returns `mac`, so this prototype says nothing about authentication.
