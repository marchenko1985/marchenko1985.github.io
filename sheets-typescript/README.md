# Sharing a TypeScript custom function between Google Sheets

Writing the first function was easy. The surprise came when I tried to use it in a second spreadsheet. Adding an Apps Script library made the code available to the second **script**. I still needed a local function for the formula in the cell.

## From a local file to a formula

The January 2025 experiment used clasp 2.5 with built-in TypeScript transpilation. These commands follow that version. With a newer CLI check whether you need to compile to JavaScript before pushing.

```bash
npm init -y
npm install --save-dev @google/clasp@2.5.0 @types/google-apps-script
npx clasp login
npx clasp create
```

Enable the Apps Script API in your account settings if prompted. Choose **Sheets** in the creation wizard. Save the two URLs it prints. One opens the spreadsheet and the other opens its bound script. The local project association is in `.clasp.json`.

Put a top-level function in `index.ts`. The original example used ADD, which Sheets already provides. A distinctive name makes it obvious which implementation ran.

```typescript
/** @customfunction */
function DEMO_SUM(a: number, b: number): number {
  const result = a + b
  Logger.log({ a, b, result })
  return result
}
```

Run `npx clasp status` to check the files, then `npx clasp push`. In a cell enter `=DEMO_SUM(2,3)`. Expect 5 and check the execution log for the arguments. The type annotations disappear during compilation. A range would still arrive as a two-dimensional array.

## A second spreadsheet

1. Open the source script with `npx clasp open`. Create a versioned library deployment and copy the **Script ID** from Project Settings. Anyone using the library needs access to it.
2. Open Extensions → Apps Script in the second spreadsheet. Add a library with that ID, choose the version and set its identifier to `demo`.
3. Save the following wrapper in the second bound script.

```javascript
/** @customfunction */
function ACME_SUM(a, b) {
  return demo.DEMO_SUM(a, b)
}
```

Call `=ACME_SUM(2,3)` in the sheet. The library identifier belongs in JavaScript. When changing a pinned library, publish a new version and update the consumer's selection. Pushing source alone won't move the pin.

## A separate versioning trap with spreadsheet data

I also tried to read an old spreadsheet as XLSX. These are **Drive file revisions**, independent of the Apps Script versions above. The Node experiment listed revisions, sorted the returned page by modification time, picked its earliest entry and tried this call.

```javascript
// Failed experiment. This returned the current workbook.
const response = await drive.files.export({ fileId, revisionId, mimeType })
```

The export opened successfully. Its contents were current. The [files.export endpoint](https://developers.google.com/workspace/drive/api/reference/rest/v3/files/export) takes a file ID and MIME type. Passing another property didn't select a historical snapshot.

For a repeat I'd request `id,modifiedTime,exportLinks` from [revisions.get](https://developers.google.com/workspace/drive/api/reference/rest/v3/revisions/get) for the chosen revision, inspect the formats actually available and verify a known changed cell before trusting any download. I didn't establish a working historical export in this experiment. Also, the first revision returned on one page needn't be the original version.
