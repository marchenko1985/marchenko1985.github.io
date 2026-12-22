# My TypeScript repository baseline

A practical guide for solo and team projects · Examples tested with Bun 1.5.0

I want to be able to clone a project I last touched six months ago, find one command that checks it, understand how it ships and know how to undo a release. The same should be true for a teammate or an agent opening it for the first time.

This is the single reference for starting a repository or reviewing an existing one. It records personal defaults shared across solo projects and team services. A repository can have good reasons to differ. Keep those decisions beside the code. See [lessons from migrations](#lessons-from-migrations) for examples.

## How to use this guide

| If you are… | Start here |
| --- | --- |
| Creating a repository | [Choose the stack](#choose-the-stack), then [set up a clean checkout](#set-up-a-clean-checkout) |
| Reviewing an existing project | [Inventory before changing anything](#inventory-before-changing-anything) |
| Setting up a solo or team workflow | [Pre-push](#pre-push), [CI](#continuous-integration) and [merge policy](#merge-policy) |
| Delegating to Claude Code or Codex | [Agent instructions](#agent-instructions) and [dependency maintenance](#dependency-maintenance) |
| Shipping or trying a different runtime | [Release and recovery](#release-and-recovery) and [compilation experiments](#when-to-try-bun-compile) |
| Deciding whether the work is done | [Acceptance checklist](#acceptance-checklist) |

### A starting prompt for an agent

> Read this guide and the repository's own instructions. Identify the project type, current commands, integrations and deployment path. For an existing project, run the current checks first and report what already fails. Compare the setup with this guide. Separate small housekeeping changes from migrations and product work. Preserve intentional exceptions, propose anything consequential before changing it, and update affected docs as you go. Verify the actual behavior of new checks. Report what you ran, what you could not verify and what is live. Follow the authorization for this task before pushing, merging or deploying.

## Choose the stack

Start with **Bun for the developer workflow**. Prefer a single tool for installation, scripts, formatting, type-aware linting, type checks and tests. Accept minor differences in secondary rules when this removes a tool. Keep a specialist tool when it protects an important behavior that a simpler setup misses.

Make three decisions separately. What installs dependencies? What builds and checks the code? What runs in production? A successful install answers only the first question.

| Project | First choice | What earns confidence |
| --- | --- | --- |
| Small service, CLI or MCP connector | Execute TypeScript directly with Bun. Add packaging only when useful. | Real entry point, assets, shutdown, authenticated read and rejected anonymous access |
| Next.js application | Bun for packages and checks, supported Node runtime for Next.js to start | Generate route types, build, serve, check real data, navigation and hydration |
| Content or documentation site | Bun where the generator supports it | Build all languages, check representative pages and run the automated sync through a PR |
| Framework-heavy website | Keep the supported build chain while testing alternatives independently | Route extraction, SSR, hydration, forms, metadata and mobile layout |
| Browser extension | Keep the extension builder and framework type checker | Load a packaged build in a clean profile, verify permissions, identifiers and messaging |
| Worker or stream processor | Bun with explicit startup and readiness behavior | Replay, lag, state size, event accounting and a real downstream result |

For new projects, prefer the current stable TypeScript release supported by the framework. TypeScript 7 is the reference here. Keep the TypeScript package when the framework, editor or specialized checker needs it. Run source directly where supported. A frontend bundler or framework build can still be essential.

## Inventory before changing anything

1. Identify the owner, default branch, active contributors and whether the project is experimental, maintained or being retired. Check for pending contributions.
2. Record package managers, lockfiles, runtime versions, scripts, generated files, test discovery, agent instructions, deployment targets and rollback. Find **every writer to main**, including timers, release scripts and content bots.
3. Check the actual GitHub rules in effect, merge methods, job names and reporting apps on recent PR and default-branch commits. A workflow file alone cannot tell you what is enforced.
4. Run a frozen install, the existing local gate and a representative build. Save counts for tests, warnings, duplication and ignored paths. Note any network-dependent fallback that turns an incomplete build green.
5. Classify each difference as **keep**, **fix now**, **experiment separately** or **defer**. Write down the reason. Start with a small reversible PR. Keep dependency sweeps, broad reformatting and behavior changes out of it.

Use this row once per repository. Distinguish “absent”, “failed” and “could not inspect”.

| Revision | Current gate | Missing or broken | Intentional difference | Proposed change | Proof after merge |
| --- | --- | --- | --- | --- | --- |
| Branch and SHA | Local, CI and required jobs | Evidence | Reason and owner | Scope and rollback | Live SHA or artifact and smoke result |

## Set up a clean checkout

- Always include `.editorconfig`, `.gitattributes` and `.gitignore`. For containers, add `.dockerignore` and explicitly limit the build context.
- Commit a single lockfile per independently installed project. For Bun, commit `bun.lock` and use `bun install --frozen-lockfile` in CI. Remove an old lockfile after confirming no build or deploy path reads it.
- Set `packageManager` when it selects tooling or drives CI. Pin CI and production where reproducibility matters. Allow compatible newer local versions unless the project demonstrates a real incompatibility. Avoid accumulating runtime managers and version files by default.
- Start with a short README containing prerequisites, install, development, checks, release, rollback and links to deeper docs. Provide sample configuration with placeholders. Document who can obtain real values and how rotation works.
- Keep application logic, infrastructure adapters and generated code identifiable. Give each folder an actual job. A small app usually needs only `src/`, `test/` and a few scripts. Split into domain, client, server and API layers once their import boundaries matter.

### Minimal dotfiles

`.editorconfig`

```ini
root = true

[*]
charset = utf-8
end_of_line = lf
indent_style = space
indent_size = 2
insert_final_newline = true
trim_trailing_whitespace = true

[*.md]
trim_trailing_whitespace = false

[Makefile]
indent_style = tab
```

`.gitattributes`

```gitattributes
* text=auto eol=lf
*.png binary
*.jpg binary
*.webp binary
*.woff2 binary
*.pdf binary
*.zip binary
```

`.gitignore`

```gitignore
node_modules/
dist/
coverage/
.next/
*.tsbuildinfo
.DS_Store
.env
.env.*
!.env.example
```

Review generated directories before ignoring them. Some clients and schemas are deliberately versioned. Ignore rules have no effect on files Git already tracks.

## One command for quality

The following starter targets a **small Bun service** with a `src/index.ts` entry point and Bun tests. Merge the fields into the existing package. Versions are a tested example. Refresh them deliberately when starting a new project.

`package.json`

```json
{
  "name": "example-service",
  "private": true,
  "type": "module",
  "packageManager": "bun@1.5.0",
  "scripts": {
    "prepare": "lefthook install",
    "dev": "bun --watch src/index.ts",
    "start": "bun src/index.ts",
    "format": "bun fmt --no-script '**/*.{ts,tsx,js,json,jsonc,css}'",
    "format:check": "bun fmt --no-script --check '**/*.{ts,tsx,js,json,jsonc,css}'",
    "lint": "bun lint --no-script --type-aware --max-warnings=0",
    "typecheck": "bun check --no-script --noEmit",
    "test": "bun test",
    "unused": "bun x --bun knip",
    "dedup": "bun x --bun jscpd --config .jscpd.json --fail-on-empty --silent .",
    "check": "bun run format:check && bun run lint && bun run typecheck && bun test && bun run unused && bun run dedup"
  },
  "devDependencies": {
    "@types/bun": "1.5.0",
    "lefthook": "2.1.12"
  }
}
```

Initialize Git and add the hook files below before the first install. Run `bun install` to create the lockfile. Format once with `bun run format`, review the diff, and run `bun run check`. Verify the same commands from a clean checkout with a frozen install.

- **One check, no source edits.** Autofixes belong in explicit commands. Use `--no-script` where a project script would shadow a Bun built-in or recurse.
- **On-demand tools.** Use `bun x` or `npx` for occasional utilities such as Knip and jscpd. This keeps weekly dependency maintenance smaller. A frozen project lockfile does not freeze those tools. Pin a known-good version when a change disrupts CI or repeatability matters.
- **Avoid false greens.** Check the file count and test count. Run Knip against the real entry points, add standalone scripts it missed and explain exceptions. A plugin loaded from a config file can look unused. Prove it works before adding a narrow exclusion.
- **Adapt by project.** For Next.js, run `next typegen` before the type check. For Vue, keep `vue-tsc` where needed. For a repo with import boundaries, run the boundary checker in `check`. Include Markdown and YAML validation when those files carry content or automation.

### TypeScript defaults

`tsconfig.json`

```json
{
  "compilerOptions": {
    "target": "ESNext",
    "module": "Preserve",
    "moduleResolution": "bundler",
    "types": ["bun"],
    "noEmit": true,
    "allowImportingTsExtensions": true,
    "verbatimModuleSyntax": true,
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noImplicitOverride": true,
    "noImplicitReturns": true,
    "noFallthroughCasesInSwitch": true,
    "noUnusedLocals": true,
    "noUnusedParameters": true,
    "allowUnreachableCode": false,
    "allowUnusedLabels": false,
    "skipLibCheck": true
  },
  "include": ["src", "scripts", "test"]
}
```

Preserve framework-generated settings and add its generated types. Match the target to the runtime. A browser library may need separate TypeScript projects to keep server globals out of client code. Validate untrusted JSON at the boundary. A type assertion on a network response performs no validation.

### Lint and format

`bunfig.toml`

```toml
[fmt]
printWidth = 120

[lint]
typeAware = true

[lint.rules]
"eslint/complexity" = ["error", { max = 15 }]
"eslint/max-depth" = ["error", { max = 4 }]
"eslint/max-lines" = ["error", { max = 300, skipBlankLines = true, skipComments = true }]
"eslint/max-lines-per-function" = ["error", { max = 80, skipBlankLines = true, skipComments = true }]
"import/no-cycle" = "error"
```

The values give small services room to grow. Pick a width that suits the code. Two existing UI projects use 320. Matching the existing width in one migration reduced the initial formatter diff from 105 files to two.

| Constraint | Small service starting point | Larger UI example |
| --- | --- | --- |
| Cyclomatic complexity | 15 | 25–30 |
| Nesting depth | 4 | 4 |
| Lines per file | 300 | 400 |
| Lines per function | 80 | 150 |
| Warnings | Zero on a new project | Cap measured warnings and lower the cap with fixes |
| Duplication | Review every clone | Start close to the measured level and tighten it |

A cognitive complexity score and a cyclomatic complexity score measure different things. Re-measure when changing linters. If one long component exceeds a useful project limit, scope an exception to that file and explain when to remove it. Split along real responsibilities. Avoid turning readable functions into chains of tiny wrappers.

Prefer strict type-aware rules. Look for unhandled promises, unsafe values, unbound methods and cycles. For React, enable checks for hook order, dependencies, keys, unsafe HTML and accessibility. Add a deliberate violation to a temporary file and verify the check catches it. Remove the probe afterward.

On a project with existing Oxlint and Oxfmt configs, try `bun lint --no-script --type-aware --doctor` and `bun fmt --no-script --doctor` first. Bun can reuse existing configs. A JavaScript plugin can still be necessary even after removing its previous runner. Avoid keeping duplicate configurations.

### Duplication and tests

`.jscpd.json`

```json
{
  "format": ["typescript", "tsx"],
  "ignore": ["**/node_modules/**", "**/dist/**", "**/coverage/**", "**/.next/**", "**/*.d.ts"],
  "threshold": 2,
  "reporters": ["console"],
  "gitignore": true
}
```

Review fixtures, generated clients, templates and repetitive content separately. A 2% example makes sense only when the scan covers meaningful code. On a fresh scaffold every file may fall below the detection threshold. With `--fail-on-empty` this fails the check. Start enforcing duplication once there is enough code to scan, and confirm that the scanner sees it. Report when a command silently skips a language or directory.

Use `bun test` where its behavior matches production. Vitest is a good choice for framework-specific transforms, browser integration or intentional Node coverage. Compare discovery, assertions, fake clocks, timezone behavior, mocks and fixtures during migration. Cover the calculation, authorization decision or state transition most likely to hurt a user. Add a regression test before fixing a subtle bug.

## Pre-push

Let humans and agents make intermediate commits while several files are changing. Run the complete fast suite before push. Use CI for expensive builds and external integration checks. Retain the local guard even when a repository also has server protection if it saves needless failed pushes.

`lefthook.yml`

```yaml
min_version: "2.0.0"
pre-push:
  jobs:
    - script: check.sh
      runner: sh
      use_stdin: true
```

`.lefthook/pre-push/check.sh`

```sh
#!/bin/sh
set -eu
while read -r local_ref local_sha remote_ref remote_sha; do
  if [ "$remote_ref" = refs/heads/main ]; then
    echo "Push a feature branch and open a PR. Direct pushes to main are blocked." >&2
    exit 1
  fi
done
exec bun run check
```

Make the script executable and commit the file mode. Adjust the destination for another default branch. Git supplies one line per ref. The third field is the destination, so the hook catches `HEAD:main`, a deletion, or one prohibited ref inside a multi-ref push.

**Why a separate script?** An inline Lefthook job can be skipped when Git has no new files to push. A commit already on a remote feature branch can still advance main. Verify this against a disposable bare remote. Push a feature commit first, then dry-run the same commit to main. It must fail. Also test a normal feature push, a failing check, a mixed push and a branch called `main-fix`.

## Continuous integration

Use explicit action versions and read-only permissions by default. Keep job names stable. This example is for a small service. Add the appropriate deployable artifact job before configuring required checks.

`.github/workflows/ci.yml`

```yaml
name: CI
on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

jobs:
  check:
    runs-on: ubuntu-latest
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: oven-sh/setup-bun@v2
        with:
          bun-version-file: package.json
      - run: bun install --frozen-lockfile
      - run: bun run check
```

An install with `--ignore-scripts` skips the hook installer and dependency lifecycle scripts. Use it in CI or a deployment checkout only after testing the complete build in that mode. A transitive Bun binary once shadowed the installed runtime. Check the version inside scripts too. In that project, setting `bun = true` under `[run]` and using `bun x` fixed the mismatch.

| Deliverable | Suggested gate | A meaningful assertion |
| --- | --- | --- |
| HTTP service | `check` and `image` | Run the built image, inspect health and auth responses, send SIGTERM |
| Content site | `lint` and `build`, plus tests where useful | Inspect generated output and a representative synchronized page |
| Interactive site | `check` and `build`, plus targeted E2E | Check hydrated content, navigation and mobile layout |
| Browser extension | Types, lint, tests, boundaries, packaging and E2E | Inspect the manifest, install the ZIP and exercise an extension flow |
| Worker | `check`, deployability and publication checks | Validate the build on PRs and publish immutable images only from trusted refs |

A required job must report on every relevant PR. Avoid top-level path filters that leave a required check pending. If a data-only backup should skip CI, scope that exception to the intended push event. Keep privileged publishing separate from PR validation.

## Merge policy

Use a pull request even when working alone. It gives CI a specific revision to evaluate and leaves a record of what changed, why and how it was verified.

### Team repositories

Prefer an active GitHub branch ruleset. Inspect inherited rules and classic protection first. Update an existing ruleset in place where possible. When replacing classic protection, verify equivalent effective rules before removing the old rule.

| Setting | Starting point |
| --- | --- |
| Target | Default branch, or `refs/heads/main` if tied specifically to main |
| Safety | Block deletion and force pushes. Leave the bypass list empty, including for admins. |
| Review | Require a PR. Start with zero mandatory approvals where the team permits it. Explicitly set `require_extra_approval_for_unattributed_changes` to `false` for that policy. |
| History | Allow squash only in both the ruleset and repository. Disable merge commits and rebase merges. Delete merged branches automatically. |
| Checks | Require the exact job names observed on PRs and main. Bind to the reporting app, normally GitHub Actions (15368). Check for jobs with duplicate names. |
| Branch freshness | Keep strict mode where concurrent changes make it worthwhile. Small low-churn services can avoid repeated rebuilds. |

Preserve existing review, linear history and conversation requirements unless a change was agreed. Read back the effective rules on the protected branch and on a feature branch. Check an actual PR for missing or unexpectedly optional jobs. A no-bypass policy means an Actions outage may require an administrator to edit the rules for an emergency release.

### Solo private repositories

When the account plan lacks private branch protection, keep the pre-push guard and write the merge procedure in `CLAUDE.md`. Local hooks can be skipped or absent, including in the web UI. They check the current working tree. CI checks the pushed revision.

For a PR you are authorized to merge, record its head first. Replace the example number.

```sh
pr=42
head_sha=$(gh pr view "$pr" --json headRefOid --jq .headRefOid)
gh pr checks "$pr" --watch
gh pr view "$pr" --json headRefOid,mergeable,statusCheckRollup
```

Compare the results with the expected jobs in the workflow. Confirm each expected check succeeded for the same head and relevant base. A missing, skipped, cancelled, failed or pending mandatory job means stop. Check conflicts and any review requirements. If the head changed, repeat the checks. Only then run `gh pr merge "$pr" --squash --match-head-commit "$head_sha"`. Confirm the merged revision and its deployment separately.

### Automated content and data

Have a sync bot update one dedicated branch and reuse its open PR. Use an identity with the minimum permissions needed to trigger PR checks. Events created by the default workflow token can suppress follow-up workflows. Test the full path with a real change. Skip unchanged output, serialize overlapping runs and squash automatically only after the expected jobs pass for that head. On failure leave the PR open and request the designated maintainers as reviewers. The review request can be enough notification.

Review scheduled backups separately. A production process writing data directly to main may break when protection changes. Move it to a dedicated data branch, storage or a checked PR flow first. Verify the next scheduled write and a restore.

## Dependency maintenance

Use weekly updates with seven days of cooldown for routine versions, including manual bumps. Triage security fixes promptly. Document exceptions and keep them scoped. Group compatible minor and patch releases. Isolate majors, runtime changes and risky migrations.

`.github/dependabot.yml`

```yaml
version: 2
updates:
  - package-ecosystem: bun
    directory: /
    schedule:
      interval: weekly
      day: monday
    cooldown:
      default-days: 7
    groups:
      dev-tooling:
        dependency-type: development
        update-types: [minor, patch]
      runtime:
        dependency-type: production
        update-types: [minor, patch]
  - package-ecosystem: github-actions
    directory: /
    schedule:
      interval: weekly
      day: monday
    cooldown:
      default-days: 7
```

Match the ecosystem to the lockfile. Add Docker where images are maintained. Check Dependabot's first update log and verify the directories it discovered. Check runtime references in Docker, CI, package metadata and type declarations together. On-demand tools may be outside this coverage.

### A reusable update skill

Adapt this as `.claude/skills/dependabot/SKILL.md`. Keep project-specific commands and deployment requirements in the repository.

```markdown
---
name: dependabot
description: Review dependency updates, compatibility and newly available checks.
---

1. Read the project instructions. Inspect open PRs, the current lockfile and known failures.
2. Check release dates, cooldown, advisories, release notes and supported runtimes.
3. For lint, format and framework tools check new rules, removed options and defaults.
   Enable useful rules after reviewing actual findings. Explain narrow exceptions.
4. Review dependency and lockfile changes. Keep unrelated rewrites separate.
5. Run the full local check, production build and any integration test affected by the change.
6. Recheck other PRs after each authorized merge. Confirm superseded updates really disappeared.
7. Report failures, deferred majors and deployment verification. Update affected docs.
```

## Agent instructions

Keep one authoritative `CLAUDE.md`. If an agent discovers `AGENTS.md`, give it a short pointer such as “Read CLAUDE.md in this directory before making changes. It contains the project instructions.” Use a symlink where all supported checkouts handle it. Check nested instructions and framework-generated guidance before consolidating. Preserve useful local differences.

The README teaches a person how to run the project. Runbooks explain operations. Agent instructions highlight the decisions an agent might otherwise get wrong. A useful starter follows.

```markdown
# Working in this repository

- Read the README and the runbook for the area you are changing.
- Use Bun and the committed lockfile. Run bun run check before pushing.
- Work on a branch and open a PR. Never push directly to main.
- Verify every expected CI job on the current revision before an authorized squash merge.
- Keep tests and documentation current in the same change without waiting for a separate request.
- Regenerate generated files from their source. Explain exceptions and existing failures.
- Distinguish local checks, CI, merge, release and live verification in the handoff.
```

For an unprotected repository add “GitHub does not enforce required checks here. Manually verify the complete list before merging.” Name the jobs. Record any local setup, generated paths, data ownership or release conditions an agent cannot infer. Delete instructions that no longer apply.

## Release and recovery

Decide what counts as a release. For automatic deployment, merge to the default branch only after CI and configure the host to wait for CI where supported. For a separately promoted image, build once, record its immutable tag or digest, and change the production manifest in a release PR. Verify that the image exists and the diff changes only the intended version. Avoid a second local release script that competes with Git.

1. **Before shipping**, record the running revision, health, rollback target and any data migration. Make a restorable backup when state is at risk. Check that the old version can read the new data.
2. **During the rollout**, match the deployed commit or image to the merged change. Look for pull failures, restarts, warnings and readiness. A merged PR may still be waiting for a build or a separate promotion.
3. **Verify one real outcome.** Read through the signed-in client, render a generated page, or follow an event through to its destination. Check failure behavior as well. Record what remains untested if access is missing.
4. **Recover** by reverting the release manifest to the previous digest or promoting the last known good deployment. Reconcile the tracked configuration with production. Repeat the smoke test and confirm data integrity. Document any irreversible step before running it.

Keep local operations reproducible where the project needs them. Document required environment variable names, access, rotation and a harmless connectivity check. Separate server login, repository deploy keys and runtime credentials. Pin the server host key and avoid hidden dependencies on one person's SSH aliases. Keep secrets out of examples, logs, images and client bundles. Test recovery from a machine that has the necessary network access.

Check hosting-specific behavior. A local Docker build can succeed with unsupported cache mounts on the deployment platform. A framework host can install packages with Bun and run server code on Node. Record the versions actually used. For live data directories, keep deploys from overwriting the current state and verify timers after restart.

## When to try bun compile

Consider ahead-of-time compilation for a self-contained worker, CLI or connector with a stable entry point. Start with the ordinary runtime and measure a baseline. A framework that expects a writable build tree, runtime plugins or dynamically discovered routes needs a separate feasibility test.

With Bun 1.5, `bun compile` selects AOT. A standalone executable can also bundle JavaScript without AOT. Test these independently if you need to attribute a performance change.

```sh
bun compile src/index.ts --outfile ./service-aot
bun compile --no-aot src/index.ts --outfile ./service-js
```

Build for the production architecture and libc. Include required assets explicitly, for example `--asset instructions.md`. Start the artifact from an empty directory without the source checkout. Test dynamic imports, native dependencies, trusted certificates, time zones, file permissions, graceful shutdown and authenticated network calls. Check the final container as a non-root user. A minimal image still needs the runtime files the program reads.

| Question | Measure |
| --- | --- |
| Is distribution smaller? | Compressed registry layers, unpacked image and executable bytes separately |
| Is startup faster? | Image pull, process start, first useful response, replay and time to live separately |
| Does it process more efficiently? | Events per second and CPU seconds per million events on comparable workloads |
| Does it stay healthy? | Peak and steady RSS, heap, state cardinality, lag, errors and restarts through an overnight cycle |
| Are results correct? | Compare outputs with a known input or an independent count, then check the downstream effect |

Keep the old image available. A smaller backlog can shorten replay without any runtime improvement. Different key counts can change memory demand. Compare the same input when possible and label observations from different traffic windows accordingly. Keep compilation only when the benefit justifies the build and debugging cost.

## Acceptance checklist

- [ ] A fresh clone installs from the lockfile and runs the documented checks without editing tracked files.
- [ ] Formatting, type errors, lint violations and a failing test each make the expected command fail.
- [ ] Tests, unused-code checks and duplication scans cover real files. Generated output stays out of the results.
- [ ] A normal topic push passes. A broken one fails. The main guard handles mixed refs and previously pushed commits.
- [ ] PR checks run under the expected names and reporting app. Merge policy is either enforced or documented for manual verification.
- [ ] A production-like build starts with the intended runtime. A representative user flow works.
- [ ] Automated writers, dependency updates and backups still work. The recovery path is documented.
- [ ] README, onboarding, agent instructions and deployment docs agree. The handoff distinguishes verified results from follow-up work.

## Lessons from migrations

| Observation | Reusable decision |
| --- | --- |
| An Angular build depended on a loader the alternative runtime could not execute. | Keep the supported Node build until route extraction and rendered pages pass. Migrate other tools independently. |
| A Next.js app needed generated route types during a clean check. | Generate them explicitly before checking types. Test without a developer's warm build cache. |
| A component library loaded a plugin through configuration. | Verify the plugin's effect before accepting an unused-dependency finding. |
| A documentation sync previously wrote to the protected branch. | Move the writer to a checked PR and observe a real scheduled run before declaring success. |
| A worker rebuilt several hours of state before going live. | Track replay completion and live readiness separately. Compare state with an independent count. |
| A connector answered its health endpoint before an authenticated read was tested. | Verify a harmless read through the client people actually use. |
| A local hook skipped a push with no new files. | Read destination refs from Git and test a commit already present on another remote branch. |

Keep project names, revisions, exact measurements and release evidence in the relevant PR or runbook. Update this guide when a lesson changes how the next repository should be built.
