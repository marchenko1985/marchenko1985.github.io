// Run from an empty directory with TypeScript 5.9.3 installed.
// Parse the workflow as text. Do not execute its actions.
import ts from "typescript";

const source = `
const pulls = await github.listPullRequests({ state: "open" });
if (pulls.error) { throw pulls.error; }
const ready = await array.filter({ list: pulls.data, where: (pull) => !pull.draft });
if (ready.length > 0) {
  const sent = await mail.send({ items: ready });
  if (sent.error) { throw sent.error; }
}
`;

function parse(text: string) {
  const result = ts.transpileModule(text, {
    reportDiagnostics: true,
    compilerOptions: { target: ts.ScriptTarget.ESNext, module: ts.ModuleKind.ESNext }
  });
  if (result.diagnostics?.length) throw Error("Invalid source");
  return ts.createSourceFile("workflow.ts", text, ts.ScriptTarget.Latest, true);
}

type Item = { step: string; action: string; input: string }
          | { condition: string; then: Item[] }
          | { error: string };

function read(node: ts.Statement): Item {
  if (ts.isIfStatement(node) && ts.isBlock(node.thenStatement) && !node.elseStatement)
    return { condition: node.expression.getText(), then: node.thenStatement.statements.map(read) };
  if (ts.isThrowStatement(node)) return { error: node.expression.getText() };
  if (ts.isVariableStatement(node) && node.declarationList.flags & ts.NodeFlags.Const
      && node.declarationList.declarations.length === 1) {
    const decl = node.declarationList.declarations[0];
    if (ts.isIdentifier(decl.name) && decl.initializer && ts.isAwaitExpression(decl.initializer)) {
      const call = decl.initializer.expression;
      if (ts.isCallExpression(call) && ts.isPropertyAccessExpression(call.expression)
          && ts.isIdentifier(call.expression.expression) && call.arguments.length === 1
          && ts.isObjectLiteralExpression(call.arguments[0])) {
        return { step: decl.name.text, action: call.expression.getText(), input: call.arguments[0].getText() };
      }
    }
  }
  throw Error("Unsupported statement: " + node.getText());
}

function tree(text: string) {
  return parse(text).statements.map(read);
}
console.log(JSON.stringify(tree(source), null, 2));

// Change only the guard threshold. Refuse if the source shape has changed.
function threshold(text: string, minimum: number) {
  if (!Number.isSafeInteger(minimum) || minimum < 0) throw Error("Invalid threshold");
  tree(text);
  const file = parse(text);
  const matches = file.statements.filter(ts.isIfStatement)
    .map(node => node.expression)
    .filter(ts.isBinaryExpression)
    .filter(expr => expr.left.getText() === "ready.length" &&
      expr.operatorToken.kind === ts.SyntaxKind.GreaterThanToken && ts.isNumericLiteral(expr.right));
  if (matches.length !== 1) throw Error("Expected one ready.length guard");
  const literal = matches[0].right;
  const updated = text.slice(0, literal.getStart()) + minimum + text.slice(literal.end);
  const guard = tree(updated).find(item => "condition" in item &&
    item.condition === "ready.length > " + minimum);
  if (!guard) throw Error("Edit failed");
  return updated;
}

console.log(threshold(source, 2));
