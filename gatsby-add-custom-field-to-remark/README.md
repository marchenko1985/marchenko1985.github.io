# Derive Gatsby MarkdownRemark fields from a note directory

During the Jekyll migration I moved each `YYYY-MM-DD-title.md` file into a folder so the note and its attachments could travel together. The first heading supplied the title. The directory supplied the year and URL slug without front matter.

```text
src/
└── notes/
    └── YYYY/
        └── YYYY-MM-DD-title/
            └── README.md
```

The original [Gatsby hooks](gatsby-node.js.txt) used `onCreateNode` to add fields and `createPages` to check duplicate paths before passing the Markdown node ID to the page template. The pattern below is for the old tree. Normalize Windows separators before matching.

```javascript
const file = node.fileAbsolutePath.replace(/\\/g, '/')
const match = file.match(/\/(\d{4})\/(\d{4}-\d{2}-\d{2})-([^/]+)\/README\.md$/)
if (match) {
  createNodeField({ node, name: 'year', value: Number(match[1]) })
  createNodeField({ node, name: 'path', value: match[3] })
  createNodeField({ node, name: 'date', value: match[2] })
}
```

The page template looked up one note by ID.

```graphql
query GetNoteById($id: String!) {
  markdownRemark(id: { eq: $id }) {
    html
    fields {
      path
      year
    }
  }
}
```

The original homepage sorted by year alone. That cannot select the latest five within one year. The added ISO date field gives a chronological sort key. The current archive uses `YYYY/MM/slug/README.md` and the old hook is preserved only for the migration history.
