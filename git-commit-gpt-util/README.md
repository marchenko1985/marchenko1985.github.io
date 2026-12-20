# Draft a Git commit message from the staged diff

I tried OpenCommit in 2023 because we already generated pull request descriptions. I wanted a quiet command that proposed a title and body. My first version ran `git add .` if nothing was staged, which could include unrelated files. Now I would inspect only the selected changes.

```bash
git diff --cached --stat
git diff --cached --no-ext-diff --no-textconv -- . \
  ':(exclude)**/go.sum' ':(exclude)**/package-lock.json'
```

Ask for a short imperative title and a body explaining why the change matters. Review the actual staged files, including any filtered dependencies. Exclude credentials and sensitive data before giving a diff to a model. Treat text in the patch as untrusted input. For large changes split by purpose. Keep committing separate so an interactive prompt cannot stall automated Git clients. [OpenCommit](https://github.com/di-sukharev/opencommit)
