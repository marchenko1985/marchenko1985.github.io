// In-memory project. Node 24.22.3 and TypeScript 5.9.3.
// No project files are read or changed. The imports describe synthetic modules.
import ts from "typescript";
import assert from "node:assert/strict";

const files = new Map<string, string>([
  ["/google.ts", "export declare function sendEmail(input: { to: string }): void;"],
  ["/agenda.ts", `import * as google from "./google";
google.sendEmail({ to: "demo@example.invalid" });`],
  ["/inbox.ts", `import * as mail from "./google";
mail.sendEmail({ to: "demo@example.invalid" });`],
  ["/other.ts", `const other = { sendEmail() {} };
other.sendEmail();
const description = "sendEmail";
export {};`],
]);

const host: ts.LanguageServiceHost = {
  getCompilationSettings: () => ({
    noLib: true, target: ts.ScriptTarget.ESNext, module: ts.ModuleKind.ESNext,
    moduleResolution: ts.ModuleResolutionKind.Bundler
  }),
  getScriptFileNames: () => [...files.keys()],
  getScriptVersion: () => "1",
  getScriptSnapshot(name) {
    const text = files.get(name);
    return text === undefined ? undefined : ts.ScriptSnapshot.fromString(text);
  },
  getCurrentDirectory: () => "/",
  getDefaultLibFileName: () => "/lib.d.ts",
  fileExists: name => files.has(name),
  readFile: name => files.get(name),
};
const service = ts.createLanguageService(host);
const declaration = "/google.ts";
const start = files.get(declaration)!.indexOf("sendEmail");
const changes = service.findRenameLocations(declaration, start, false, false);
assert(changes);
const updated = new Map(files);
for (const change of changes.slice().sort((a, b) => b.textSpan.start - a.textSpan.start)) {
  const { fileName, textSpan: { start, length } } = change;
  const text = updated.get(fileName)!;
  assert.equal(text.slice(start, start + length), "sendEmail");
  updated.set(fileName, text.slice(0, start) + "deliverEmail" + text.slice(start + length));
}
service.dispose();
assert.equal(changes.length, 3);
assert(updated.get(declaration)!.includes("function deliverEmail"));
assert(updated.get("/agenda.ts")!.includes("google.deliverEmail"));
assert(updated.get("/inbox.ts")!.includes("mail.deliverEmail"));
assert.equal(updated.get("/other.ts"), files.get("/other.ts"));
for (const [name, text] of updated) console.log(name, text);
