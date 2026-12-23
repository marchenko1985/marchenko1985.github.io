# Look up an Active Directory user and their groups from Node.js

I started with the questions a Node application might ask Active Directory. Can this user sign in? Does a group exist? Who belongs to it? A higher-level client (`activedirectory`) had methods such as `authenticate`, `getUsersForGroup` and `isUserMemberOf`. For the profile page I wanted something more specific. Given an email address, return the display name and direct group memberships.

## One bind, one search

The later TypeScript demo wrapped the LDAP event stream in a promise. Here is a reconstruction of that part using the historical ldapjs entry.object API. Use a maintained client for new work. Start with a dedicated client bound over verified LDAPS using a directory reader account. That bind authenticates the reader. Looking up a profile says nothing about the visitor's identity.

```js
function escapeValue(value) {
  return value.replace(/[\\()*\x00]/g, c =>
    '\\' + c.charCodeAt(0).toString(16).padStart(2, '0'))
}

function profile(client, base, email) {
  const options = {
    scope: 'sub',
    filter: '(&(objectCategory=person)(objectClass=user)(mail=' +
      escapeValue(email) + '))',
    attributes: ['name', 'memberOf'],
    sizeLimit: 2
  }
  return new Promise((resolve, reject) => {
    client.search(base, options, (err, response) => {
      if (err) return reject(err)
      const rows = []
      response.on('searchEntry', entry => rows.push(entry.object))
      response.on('error', reject)
      response.on('end', result => {
        if (result.status !== 0) return reject(Error('Search incomplete'))
        if (rows.length > 1) return reject(Error('Ambiguous email'))
        if (!rows.length) return resolve(null)
        const { name, memberOf } = rows[0]
        resolve({ name, groups: [].concat(memberOf ?? []) })
      })
    })
  })
}
```

Pass the search root, for example `DC=example,DC=org`, as the base. Unbind the dedicated client in the caller's finally block. The search callback only gives us a stream. Waiting for its end lets us distinguish zero matches from a failed search and catch a second match before returning the first. The original interpolated the address directly. The reconstruction escapes LDAP filter metacharacters so a literal asterisk stays literal.

## What the UI lost

I used to take the first comma-separated part of each group DN and strip off `CN=`. Try that with `CN=Sales\, Europe,OU=Groups,DC=example,DC=org`. The label gets cut in half. Keep the full DN and use a DN parser for display. Two departments can also have groups with the same short name.

The profile can have no memberOf attribute, one value or many. Even a complete list omits the primary group and doesn't expand nested memberships. If Alice belongs to Editors and Editors belongs to Publishers, this view may show only Editors. Decide separately whether an authorization check needs transitive membership.
