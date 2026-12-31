# Pre-Commit Review Skill

When the user invokes `/precommit-review`:

Review all uncommitted changes like a thorough PR reviewer before committing. For a review of the whole card, including commits already made, use `/review`. Optionally pass `--card WADNR-123` to cross-reference a Jira ticket.

## Arguments

- `--card WADNR-123` (optional) — Fetch the Jira ticket and verify changes align with acceptance criteria

---

## Step 1: Gather Changes

Run `git diff` and `git diff --cached` to collect all staged and unstaged changes. Also run `git status` to identify untracked files.

If there are untracked files, read them to include in the review.

---

## Step 2: (Optional) Fetch Jira Context

If `--card` was provided:
1. Call the Atlassian connector's `getAccessibleAtlassianResources` tool to get the cloud ID
2. Call its `getJiraIssue` tool with the card key. Request the Acceptance Criteria field (`customfield_10034`) as well as the description; rework feedback is written there
3. Note the acceptance criteria, description, and scope for cross-referencing

---

## Step 3: Review Checklist

Evaluate every changed file against the following checklist. Report findings grouped by severity: **Blockers**, **Warnings**, **Suggestions**.

### Legacy Parity (Migration Only — check if changes involve MVC-to-Angular migration)

If the changes are part of a migration from legacy MVC to Angular, this is the **most important** section. The goal is absolute parity with the legacy app.

- [ ] Every card/section in the legacy Razor view has a corresponding element in the Angular template
- [ ] Every grid column in legacy matches: same header text, same data, same links
- [ ] Every form field in legacy matches: same label, same input type, same validation rules
- [ ] Every button and link in legacy exists with the same text and equivalent behavior
- [ ] Card titles, field labels, and descriptions match the legacy text **verbatim**
- [ ] Conditional visibility (role-based, data-state-based) matches legacy logic
- [ ] Empty states match legacy behavior (hidden sections, "no records" messages)
- [ ] Authorization attributes on API endpoints match the legacy `*Feature` attributes
- [ ] Sort order of sections, columns, and fields matches legacy

To verify: read the legacy controller + views referenced by the migration (removed from the working tree; use `git show 6eab64853^:Source/ProjectFirma.Web/<path>`), then compare against the new Angular output element by element.

### Code Quality
- [ ] No TODO/FIXME/HACK comments introduced without a tracking ticket
- [ ] No commented-out code left behind
- [ ] No console.log / Debug.WriteLine / print statements left in
- [ ] No hardcoded secrets, connection strings, or API keys
- [ ] Variable and method names are clear and follow existing conventions

### Security
- [ ] No SQL injection vulnerabilities (raw string concatenation in queries)
- [ ] No XSS vulnerabilities (unsanitized user input rendered in templates)
- [ ] No command injection (unsanitized input passed to shell commands)
- [ ] Endpoints check authorization attributes where appropriate
- [ ] Sensitive data is not logged or exposed in error messages

### Backend ({ApiProject})
- [ ] Controllers extend `{BaseController}` (or appropriate base class)
- [ ] New endpoints have appropriate authorization attributes
- [ ] Queries use `.AsNoTracking().Select()` projections (not `.Include().AsDto()`)
- [ ] DTOs are in `{ModelsProject}/DataTransferObjects/` (not in API or EFModels)
- [ ] Static helpers follow the established pattern in `{EFModelsProject}/Entities/`
- [ ] No N+1 query patterns (loading related data in loops)
- [ ] Async methods are properly awaited

### Frontend ({FrontendProject})
- [ ] Components are standalone with explicit imports
- [ ] Route params use `@Input()` + `BehaviorSubject` pattern
- [ ] No Bootstrap classes used (project uses its own styling framework)
- [ ] Services are properly injected; no manual `new` of services
- [ ] Subscriptions are properly cleaned up (takeUntilDestroyed, async pipe, etc.)
- [ ] Generated files in `shared/generated/` are not manually edited

### Database
- [ ] Schema changes edit the table definition in `WADNR.Database/dbo/Tables/`; they need no release script
- [ ] Data scripts follow the `DatabaseMigration` idempotent pattern
- [ ] No destructive changes without rollback consideration
- [ ] Foreign keys and indexes are appropriate

### Project Patterns
- [ ] Review CLAUDE.md for project-specific patterns to check against
- [ ] Changes are consistent with the `.claude/rules/` files for the layers touched
- [ ] File placement follows the project's directory conventions

### Tests
- [ ] New functionality has corresponding tests (or justification for skipping)
- [ ] Existing tests are not broken by the changes
- [ ] Test assertions are meaningful (not just "doesn't throw")

---

## Step 4: Build Verification

Run the following to verify the changes compile:

```powershell
# Backend build (not WADNR.sln: the dotnet CLI cannot load WADNR.Database.sqlproj)
dotnet build WADNR.API.Tests

# Frontend build
cd {FrontendProject}
npm run build
```

Report any build errors as **Blockers**.

---

## Step 5: If Jira Card Provided

Compare the changes against the Jira ticket:
- [ ] All acceptance criteria are addressed
- [ ] No scope creep (changes unrelated to the ticket)
- [ ] Edge cases from the ticket description are handled

---

## Step 6: Output Summary

Format the review as:

```
## Pre-Commit Review Summary

### Files Changed
- list of files with brief description of change

### Blockers (must fix before commit)
- ...

### Warnings (should fix, but not blocking)
- ...

### Suggestions (nice to have)
- ...

### Jira Alignment (if --card provided)
- ...

### Verdict: READY TO COMMIT | NEEDS CHANGES
```

If verdict is **READY TO COMMIT**, suggest a commit message following the repository's commit message conventions (check recent `git log` for style).

If verdict is **NEEDS CHANGES**, list the specific items that need to be addressed before committing.
