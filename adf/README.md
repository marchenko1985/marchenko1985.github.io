# Convert a Jira ADF description to HTML and Markdown in Node.js

Jira returned a description as an Atlassian Document Format tree. The Markdown transformer I tried lacked an encoder, so I used HTML as the intermediate format. Thanks to [Petr for the original example](https://gist.github.com/ThePlenkov/f800bc78cb33fc489d457ab8a4751413).

In `adf.ts`, parse the JSON with the Atlaskit schema, encode the document as HTML and pass it to Showdown. This prototype sets a global document in Node. Isolate it from concurrent requests and sanitize untrusted output before rendering.

```typescript
import { defaultSchema } from "@atlaskit/adf-schema/schema-default";
import { JSONDocNode, JSONTransformer } from "@atlaskit/editor-json-transformer";
import { JIRATransformer } from "@atlaskit/editor-jira-transformer";
import { Converter } from "showdown";
import { JSDOM } from "jsdom";

// https://gist.github.com/ThePlenkov/f800bc78cb33fc489d457ab8a4751413
export function htmlify(adf: JSONDocNode) {
  const jiraTransformer = new JIRATransformer(defaultSchema);
  const jsonTransformer = new JSONTransformer(defaultSchema);
  const parsed = jsonTransformer.parse(adf);
  const dom = new JSDOM("<!DOCTYPE html><html><head></head><body></body></html>");
  globalThis.document = dom.window.document;
  const html = jiraTransformer.encode(parsed);
  return html;
}

// TBD: there is MarkdownTransformer, but at moment it does not implement encode
export function markdownify(adf: JSONDocNode) {
  const converter = new Converter();
  const html = htmlify(adf);
  const dom = new JSDOM(html);
  const markdown = converter.makeMarkdown(html, dom.window.document);
  return markdown;
}
```

## Check the conversion

Save this as `adf.test.ts` and run `npm test` with the original package settings below. Include a real ticket with mentions or embedded cards in regression tests. Plain Markdown can lose those details.

```typescript
import { describe, it, expect } from "vitest";
import { JSONDocNode } from "@atlaskit/editor-json-transformer";
import { htmlify, markdownify } from "./adf";

describe("ADF", () => {
  describe("HTML", () => {
    it("can convert hello world example", () => {
      expect(htmlify(hello)).toBe("<p>Hello World</p>");
    });
  });

  describe("Markdown", () => {
    it("can convert hello world example", () => {
      expect(markdownify(hello)).toBe("Hello World\n\n");
    });
  });
});

const hello: JSONDocNode = {
  type: "doc",
  version: 1,
  content: [
    {
      type: "paragraph",
      content: [
        {
          type: "text",
          text: "Hello World",
        },
      ],
    },
  ],
};
```

```json
{
  "scripts": {
    "test": "vitest"
  },
  "dependencies": {
    "@atlaskit/editor-jira-transformer": "^10.1.5",
    "@atlaskit/editor-json-transformer": "^8.24.2",
    "jsdom": "^26.1.0",
    "showdown": "^2.1.0"
  },
  "devDependencies": {
    "vitest": "^3.1.4"
  }
}
```
