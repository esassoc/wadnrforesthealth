---
name: review
allowed-tools: Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git show:*), Bash(git rev-parse:*), Bash(git merge-base:*), Bash(git ls-files:*), Read, Grep, Glob
description: Code review of the current card's changes against develop (unpushed commits and pending changes), on a card branch or on develop itself
disable-model-invocation: false
---

Card work is done either on a branch (`feature/…`, `features/WADNR-1234_shortTitle`, `fix/…`, `security/…`) merged by PR into `develop`, or committed directly on `develop`. A `hotfix/…` branch merges into `main`. Review the **card's changes**: everything committed since the work left its base, plus pending working-tree changes (uncommitted modifications, additions, deletions, and renames, staged or not).

If the user passed a commit or range as an argument (e.g. `/review abc1234` or `/review abc1234..def5678`), review that via `git show <commit>` or `git diff <range>` instead. This is how to review work already pushed to `develop`.

Follow these steps:

1. **Find the base** — `git rev-parse --abbrev-ref HEAD` gives the branch. The base is `git merge-base origin/develop HEAD`, including when HEAD *is* `develop`: that covers its unpushed commits. For `main` or a `hotfix/` branch use `git merge-base origin/main HEAD`. Use the remote-tracking ref, not the local branch: a stale local `develop` puts the merge base below the branch point and pulls other people's commits into the diff. Fall back to the local branch only if the remote-tracking ref is missing, and say so in Notes. Never `git fetch`. Call the result `<base>` below.

2. **Inventory changes** — run `git diff --name-status <base> -- :/` for tracked changes, committed or pending, and `git ls-files --full-name --others --exclude-standard -- :/` for untracked files. Both list paths from the repo root whatever the current directory; pass each path on as `:/<path>` so it resolves from any directory. Don't build the list from `git status --porcelain`: it shows only pending changes and quotes paths with spaces (every release script). Read untracked files that look like intended additions whole, since `git diff` does not show them, and note that they need `git add`. Ignore build and test output (`bin/`, `obj/`, `*.user`, `TestResults/`, `test-results/`, `playwright-report/`) and `.playwright-mcp/`. When some files are staged and others are not, the staged set is what is about to be committed: check that nothing it references is defined only in an unstaged hunk or untracked file (a component using a DTO field while the regenerated model is unstaged, say). Report that as a Blocker with the `git add <path>` one-liner.

3. **Capture the diff** — `git diff <base>` over the changed paths (or `git diff <range>` / `git show <commit>` for the argument case). For binary files, just note the path and size. Do not review these generated files line by line:
   - `WADNR.EFModels/Entities/Generated/`
   - `WADNR.Web/src/app/shared/generated/`
   - `WADNR.API/swagger.json`

   Do check that each generated change has a source change that explains it, and that no hand edit was made there.

4. **Locate adjacent context** — read the root `CLAUDE.md` and the `.claude/rules/` files for the layers touched: `angular-patterns.md` (WADNR.Web), `dotnet-patterns.md` (API, EFModels, Models, Common), `database-patterns.md` (WADNR.Database), `write-tests.md` (tests). Where a rule and the surrounding code disagree, check the code before reporting a violation; if the rule is stale, say so in Notes. If the project memory index has an entry for the card, compare its recorded scope decisions against the diff: a contradiction is a finding.

5. **Review the diff** for the following, in order of priority:
   - **Correctness**: logic errors, off-by-one, null-deref, wrong overload chosen, broken happy path, broken edge cases. Trace each non-trivial code path mentally.
   - **Backend conventions** (`dotnet-patterns.md`): controller → static helper → projection; `AsNoTracking()` on read-only queries; `.Select(projection)` rather than `.Include()`; no EF entity returned from a controller; no static lookup dictionary inside an EF projection; no `.Distinct()` on an entity with a geometry column. Name DTOs like the neighbouring ones in the same folder.
   - **Frontend conventions** (`angular-patterns.md`): `<form-field>` instead of raw inputs; grid columns from `UtilityFunctionsService`; `…AsSelectDropdownOptions` for enum dropdowns; theme tokens instead of raw values; BEM; no Bootstrap classes; the `<div class="modal">` wrapper with the action button left of Cancel; the built-in loading directives. A component whose template reads fields assigned in a `subscribe` callback must be `ChangeDetectionStrategy.Eager`, or the view won't refresh.
   - **Routes**: a new or changed route's `canActivate` guard matches the API controller's authorization attribute, and a route with a form has `UnsavedChangesGuard`.
   - **Accessibility** (WCAG 2.2 AA): labelled inputs, accessible names on icon-only buttons, no click handlers on `div`/`span`, contrast from the safe tokens, `alt` text, `mapAriaLabel` on maps.
   - **Schema and generated code**: a schema change edits the table definition in `WADNR.Database/dbo/Tables/`, and the scaffolded entities are in step with it. An API contract change comes with a regenerated `swagger.json` and `shared/generated/` output. A schema-only change needs no release script. A data script is wrapped in the `DatabaseMigration` check, takes the next number in `Scripts/ReleaseScripts/`, and is listed in `Script.PostDeployment.ReleaseScripts.sql`. A lookup table change edits its MERGE script.
   - **Audit logging**: code that overwrites a geometry column adds its own `AuditLog` row, because `AuditLogHelper` skips geometry.
   - **Legacy parity**: when the change migrates a page from the legacy MVC app, compare it with the legacy controller and view. That code is no longer in the working tree; read it from history with `git show 6eab64853^:Source/ProjectFirma.Web/<path>`. Compare sections, columns, labels, validation, conditional visibility, authorization. A difference the card asks for is not a finding.
   - **Performance**: N+1 queries, projections fetching more than the page needs, geometry loaded where it isn't used, per-row work in grid column definitions, blocking work in a request that belongs in a Hangfire job.
   - **Test coverage**: do tests in `WADNR.API.Tests/` (MSTest), Vitest specs, or Playwright specs in `WADNR.Web/e2e-tests/` cover the changed behavior? Note absence without demanding it. A new Vitest spec only runs if its path matches `test.options.include` in `WADNR.Web/angular.json`. A new integration test must restore the data it changes, since those tests run against a real database.
   - **Security** (lighter than `/security-review` — flag obvious risks only): a missing or too-loose authorization attribute, SQL built by concatenation, HTML shown without going through the shared sanitizer.
   - **Code quality**: copy-paste with slight variation that should be unified, stringly-typed booleans, leaky abstractions, comments narrating what the code does (vs why), redundant defensive checks against impossible states, dead imports or `using` directives, leftover `console.log`. Flag any `WADNR-` card number in an added code comment (the `wadnr-` CSS and selector prefix is fine).
   - **Documentation and skills** (`CLAUDE.md`, `.claude/`, other Markdown): the names, paths and commands it cites exist, examples agree with each other and with the other docs, and a rename is carried through every casing (`FundSource`, `fundSource`, `fund-source`).
   - **Skill applicability**: if the change migrates a page, grid, map or workflow, or adds a CRUD modal, compare it with the matching skill (`migrate-page`, `migrate-grid`, `migrate-map`, `migrate-workflow`, `crud-modal`) and flag skipped steps.

6. **For each finding**, include: file path with `:line` (from the diff hunk header), a one-line description, severity (Blocker/High/Medium/Low/Nit), and a concrete fix. Cite the relevant `CLAUDE.md`, rules or skill section when applicable. **Number the findings** (and any UX suggestions) so the user can pick fixes by number — the report is the deliverable, so don't wrap the fixes into a plan-approval prompt.

7. **Output format** — render a structured Markdown report:

```
# Code review

**Scope:** N tracked files, M lines changed (per `git diff <base> --stat`), plus K untracked files
**Repository:** <root from `git rev-parse --show-toplevel`> on <branch>, against <base ref and short SHA>

## Overview
<2–4 sentences: what the change does and why, inferred from the diff>

## Findings

### 1. [Severity] <one-line title> — <file>:<line>
<one-paragraph description, including the fix>

(repeat per finding, numbered across the whole report; group by severity; omit section if no findings)

## Notes
- Pre-existing issues (not introduced by this change): <list, or "none">
- Out-of-scope (binary files, generated code, vendored deps): <list, or "none">
- Skill applicability: <which skills should have been followed; whether they were>

## Verdict
<Approve / Approve with non-blocking notes / Request changes>
```

Notes:
- Do not run git commands that touch the network or change state (`git fetch`, `git pull`, `git push`, `git commit`, `git add`, `git restore`, `git checkout`, `git stash`).
- Do not modify any files. This command is read-only. It does not build; `/precommit-review` does.
- If `git diff <base>` is empty, there are no untracked additions, and no commit or range was passed, report that, mention that pushed work can be reviewed by passing a commit or range, and exit. Do not invent a review.
- Keep the review thorough but concise. Skip stylistic nits not called out in `CLAUDE.md` or `.claude/rules/`. Don't pad with restatements of the diff.
