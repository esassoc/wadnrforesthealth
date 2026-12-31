---
name: security-review
allowed-tools: Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git show:*), Bash(git rev-parse:*), Bash(git merge-base:*), Bash(git ls-files:*), Read, Grep, Glob
description: Security review of the current card's changes against develop (unpushed commits and pending changes), on a card branch or on develop itself
disable-model-invocation: false
---

Card work is done either on a branch (`feature/…`, `features/WADNR-1234_shortTitle`, `fix/…`, `security/…`) merged by PR into `develop`, or committed directly on `develop`. A `hotfix/…` branch merges into `main`. Perform a security review of the **card's changes**: everything committed since the work left its base, plus pending working-tree changes (uncommitted modifications, additions, deletions, and renames, staged or not).

If the user passed a commit or range as an argument (e.g. `/security-review abc1234` or `/security-review abc1234..def5678`), review that via `git show <commit>` or `git diff <range>` instead. This is how to review work already pushed to `develop`.

Follow these steps:

1. **Find the base** — `git rev-parse --abbrev-ref HEAD` gives the branch. The base is `git merge-base origin/develop HEAD`, including when HEAD *is* `develop`: that covers its unpushed commits. For `main` or a `hotfix/` branch use `git merge-base origin/main HEAD`. Use the remote-tracking ref, not the local branch: a stale local `develop` puts the merge base below the branch point and pulls other people's commits into the diff. Fall back to the local branch only if the remote-tracking ref is missing, and say so in Notes. Never `git fetch`. Call the result `<base>` below.

2. **Inventory changes** — run `git diff --name-status <base> -- :/` for modified, added, deleted and renamed paths and `git ls-files --full-name --others --exclude-standard -- :/` for untracked ones. Both list paths from the repo root whatever the current directory; pass each path on as `:/<path>`. Not `git status --porcelain`: it shows only pending changes. Ignore build and test output (`bin/`, `obj/`, `*.user`, `TestResults/`, `test-results/`, `playwright-report/`) and `.playwright-mcp/`. Include infrastructure files: `Build/`, `charts/`, `docker-compose/`, `wadnr.tf`, `WADNR.GeoServer/`.

3. **Capture the diff** — for each text file from step 2, run `git diff <base> -- :/<path>`; read untracked new files whole, since `git diff` does not show them. For binary files, just note the path and size. Skip generated files under `WADNR.EFModels/Entities/Generated/` and `WADNR.Web/src/app/shared/generated/`. Do read the `WADNR.API/swagger.json` diff for endpoints or response fields the change newly exposes.

4. **Locate adjacent context** — read the root `CLAUDE.md`, the Authorization Attributes section of `.claude/rules/dotnet-patterns.md`, and the Route Guards section of `.claude/rules/angular-patterns.md`. For an attribute the change uses, read its class in `WADNR.API/Services/Authorization/`: the class, not the table, decides who gets in.

5. **Review the diff for security issues**, focusing on these categories:
   - **AuthZ / AuthN**:
     - An action with no authorization attribute falls back to "any signed-in user" (`SetFallbackPolicy` in `Startup.cs`). That is rarely the right rule for a write.
     - `[AllowAnonymous]`, `[ProjectViewFeature]` and `[ProgramViewFeature]` let everyone through. The query behind them must limit what is returned: project data goes through `ProjectVisibility.ApplyVisibilityFilter` with the calling user.
     - **IDOR**: `[ProjectEditFeature]`, `[ProjectEditAsAdminFeature]`, `[ProjectApproveFeature]` and `[ProjectPendingViewFeature]` check the specific project only when the route has a `projectID` value (`ProjectAuthorizationContext`). When the ID arrives in the form or body, or the route has only a child ID (`projectImageID`), they check the role alone, so the action must check access to the project itself. Program attributes that use `ProgramAuthorizationContext` need the same look.
     - Angular route guards and hidden buttons are not a security control; the API must enforce the rule.
     - Private landowner contacts are restricted: check that new projections, exports and report templates honour the caller's landowner-info permission.
     - Changes to impersonation, API keys, or the Hangfire dashboard filter deserve a close read.
   - **XSS**:
     - Rich text is sanitized on save by `RichTextSanitizer` (`WADNR.Common`). A new or changed rich-text field must call it.
     - It is sanitized again on display by `sanitize-html.ts` (DOMPurify), through the `trustHtml` pipe or `trustSanitizedHtml()`. `bypassSecurityTrust*` anywhere else is a lint error; treat an `eslint-disable` for it as a finding.
     - The two CSS allowlists must stay in step, and a change that loosens either sanitizer must allow only inert markup.
     - The lint rule does not cover markup built as strings: Leaflet `bindPopup`, `bindTooltip` and `setContent`, chart tooltips, AG Grid cell renderers that return HTML, `innerHTML`. Database or user values there must be escaped or sanitized.
     - A plain `[innerHTML]` binding is sanitized by Angular, so it is not a finding on its own. HTML email has no such safety net: user input in it must be encoded or sanitized.
   - **Injection**: input concatenated or `$"…"`-interpolated into `ExecuteSqlRawAsync` or `FromSqlRaw` (`ExecuteSqlInterpolatedAsync` parameterizes, so it is safe); dynamic SQL in stored procedures; user input passed to GDAL without the layer-name validation in `WADNR.GDALAPI`, or as a joined command string instead of an argument list; open redirects.
   - **File handling**: uploads accepted without an extension, content-type or size check; path traversal from a client-supplied file name or from zip entries (GDB and shapefile imports); zip bombs; temp files left behind (use `DisposableTempFile`); download endpoints that return a file without checking access to the record that owns it.
   - **Report templates**: uploaded `.docx` templates run against server-side models, so template upload stays restricted and view models expose only what the caller may see.
   - **SSRF**: server-side fetches (ArcGIS, GDAL, screenshot capture, finance API) whose URL or host a user can influence.
   - **CSRF / CORS**: the API authenticates with bearer tokens, not cookies, so antiforgery tokens do not apply. Flag state-changing GET endpoints, and any move to cookie authentication. CORS already allows any origin without credentials (`Startup.cs`); list that as pre-existing, and flag a change that adds `AllowCredentials`.
   - **Secrets & credentials**: hardcoded passwords, keys or tokens; secrets in logs, URLs, `appsettings.json`, Helm values, Terraform or pipeline files; `appsecrets.json`, `Build/secrets.ini` or `environment.json` added to git.
   - **Cryptography**: weak hashes (MD5/SHA1) for security purposes, ECB mode, hardcoded IVs, `System.Random` for security tokens, custom crypto.
   - **Deserialization & parsing**: `BinaryFormatter`, `TypeNameHandling` other than `None`, XML parsed with DTDs enabled (XXE).
   - **Logging & information disclosure**: tokens, request bodies or PII in logs; query strings are logged on every request, so no sensitive value belongs in one; `ex.Message` or a stack trace returned to the client.
   - **Race conditions / TOCTOU**: check-then-use on files, missing locks on shared state.
   - **GeoServer**: a new or changed `vGeoServer*` view exposes its columns to map clients, so it must not include restricted projects or fields.
   - **Dependency / supply chain**: new packages added — flag for review (do not block).

6. **For each finding** include: file path with `:line` (use the diff hunk header), a one-line description, the attack vector or scenario, severity (Critical/High/Medium/Low/Info), and a concrete remediation. Trace the value from where a user supplies it to where it is used; if you could not, say so in the finding. Number the findings so the user can pick fixes by number.

7. **Output format** — render a structured Markdown report:

```
# Security review

**Scope:** N tracked files, M lines changed (per `git diff <base> --stat`), plus K untracked files
**Repository:** <root from `git rev-parse --show-toplevel`> on <branch>, against <base ref and short SHA>

## Findings

### 1. [Severity] <one-line title> — <file>:<line>
**Vector:** <how the vulnerability is reached>
**Risk:** <what an attacker can do>
**Fix:** <concrete remediation>

(repeat per finding, numbered; omit section entirely if no findings)

## Notes
- Pre-existing issues (not introduced by this change): <list, or "none">
- Out-of-scope (binary files, generated code, vendored deps): <list, or "none">

## Verdict
<Approve / Approve with non-blocking notes / Block until fixes applied>
```

Notes:
- Do not run git commands that touch the network or change state (`git fetch`, `git pull`, `git push`, `git commit`, `git add`, `git restore`, `git checkout`, `git stash`).
- Do not modify any files. This command is read-only.
- If `git diff <base>` is empty, there are no untracked additions, and no commit or range was passed, report that, mention that pushed work can be reviewed by passing a commit or range, and exit. Do not invent a review.
- Keep false positives out of Findings: pre-existing issues go under Notes, and lint noise and stylistic nits are left out.
