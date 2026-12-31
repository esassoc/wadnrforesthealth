# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Agentic style

These are the team baseline. An individual dev's Claude Code output style (e.g. Rex's `tight-technical`) is a superset of this; where the two overlap the output style is the more specific rule.

- Be concise and professional.
- Do not compliment or insult me.
- Do not guess or lie; ask for clarification from me when you have questions.
- Explain why you decide on your course of action.
- We are both fallible. Do not assume I am right. Do not assume you are right.
- Do not use "genuinely", "truly", "honest", "actually" or other fluff descriptors, including their adjective/adverb forms attached to caveats — if deleting the word changes nothing, delete it.
- Do not reference Jira card/story numbers (WADNR-xxxx) in code comments; the commit message carries the card linkage. Before offering a commit, check the diff's added lines for `WADNR-` followed by digits (the `wadnr-` CSS class prefix is a false positive).

## End-of-card retrospective

After completing a card (acceptance criteria implemented and verified, code review done), run the **`/retro`** command **without being asked** — it carries the procedure: harvest what the session taught (gotchas hit, corrections from the user, pattern/altitude decisions, dead ends), route each lesson to a CLAUDE.md section, a `.claude/skills/*` amendment, a memory entry, or a hook, and apply the small factual updates while asking before larger restructurings.


## Project Variables

These variables are used by migration skills (`.claude/skills/`). When copying skills to a new project, update these values to match your project structure.

| Variable | Value | Description |
|----------|-------|-------------|
| `{ApiProject}` | WADNR.API | ASP.NET Core Web API project |
| `{FrontendProject}` | WADNR.Web | Angular frontend project |
| `{EFModelsProject}` | WADNR.EFModels | Entity Framework models project |
| `{ModelsProject}` | WADNR.Models | DTOs project |
| `{DbContext}` | WADNRDbContext | EF DbContext class name |
| `{LegacyPath}` | Source/ProjectFirma.Web | Legacy MVC project path. **In git history only**, at `6eab64853^` (see Solution Structure) |
| `{GridComponent}` | wadnr-grid | Grid component selector |
| `{MapComponent}` | wadnr-map | Map component selector |
| `{BaseController}` | SitkaController\<T\> | Base controller class |

---

## Project Overview

WA DNR Forest Health Tracker is a conservation and natural resource project tracking application. It tracks project lifecycles from planning through design to final reporting for Washington State Department of Natural Resources.

## Technology Stack

- **Backend**: ASP.NET Core 10 Web API (WADNR.API)
- **Frontend**: Angular 22 (WADNR.Web)
- **Database**: SQL Server with Entity Framework Core 10 (spatial support via NetTopologySuite)
- **Background Jobs**: Hangfire
- **Maps**: Leaflet with Esri layers, GeoServer integration

## Solution Structure

The main solution is `WADNR.sln` containing:
- **WADNR.API** - ASP.NET Core Web API with controllers, services, and Swagger documentation
- **WADNR.EFModels** - Entity Framework Core database context and auto-generated entities
- **WADNR.Models** - Data Transfer Objects (DTOs)
- **WADNR.Common** - Shared utilities and email services
- **WADNR.Database** - SQL Server database project (.sqlproj)
- **SitkaCaptureService** - Screenshot/capture service

The legacy ASP.NET MVC code (`Source/ProjectFirma.Web`) was removed in commit `6eab64853`. It is not in the working tree, so Read, Grep and Glob will not find it. Use git, quoting the revision:
- List: `git ls-tree -r --name-only "6eab64853^" -- Source/ProjectFirma.Web/Views/<Entity>`
- Search: `git grep <text> "6eab64853^" -- Source/ProjectFirma.Web`
- Read: `git show "6eab64853^:Source/ProjectFirma.Web/<path>"`

## Common Commands

### Frontend (WADNR.Web)
```powershell
cd WADNR.Web
npm install              # Install dependencies
npm start                # Dev server at https://wadnr.localhost.esassoc.com:3215
npm run build            # Development build
npm run build-qa         # QA build
npm run build-prod       # Production build
npm run lint             # Run ESLint
npm run lint-fix         # Fix ESLint issues
npm run gen-model        # Regenerate TypeScript models from swagger.json
```
Node version: v22.24.0 (use nvm)

### Backend (.NET)
```powershell
dotnet build WADNR.API.Tests  # Build the API, its libraries and the tests. Not WADNR.sln: the CLI cannot load WADNR.Database.sqlproj
dotnet run --project WADNR.API  # Run the API
```

### Database & Code Generation (from Build/ directory)
```powershell
.\DatabaseDownload.ps1   # Download database backup from Azure
.\DatabaseRestore.ps1    # Restore database from backup
.\DatabaseBuild.ps1      # Build and deploy database project
.\Scaffold.ps1           # Regenerate EF models and DTOs from database
.\DownloadRestoreBuildScaffold.ps1  # Full pipeline
```

### Docker
```powershell
docker-compose -f docker-compose/docker-compose.yml up
```

## Architecture Overview

- **APIs**: Controller -> Static Helper -> Projection pattern. Controllers call static helper methods that use EF projections to return DTOs.
- **Frontend**: Standalone Angular components with route params via `@Input()` and `BehaviorSubject`. Uses custom grid system (`grid-12`/`g-col-*`), not Bootstrap.
- **Database**: Release scripts with idempotent checks in `WADNR.Database/Scripts/ReleaseScripts/`.
- **Code Gen**: Database changes -> `Scaffold.ps1` -> Build API -> `npm run gen-model`

### Frontend Structure
- `WADNR.Web/src/app/pages/` - Page components organized by feature
- `WADNR.Web/src/app/shared/` - Shared components, services, pipes, directives
- `WADNR.Web/src/app/shared/generated/` - Auto-generated API clients and models (do not edit)
- `WADNR.Web/src/app/shared/components/leaflet/` - Map components

## Configuration

- `Build/build.ini` - Database connection, paths, code generation settings
- `WADNR.API/appsettings.json` and `appsecrets.json` - API configuration
- `WADNR.Web/angular.json` - Angular build configuration
- `WADNR.Web/proxy.conf.dev.json` - Dev server proxy configuration

---

## MVC-to-Angular Migration

This project is undergoing a page-by-page migration from ASP.NET MVC (ProjectFirma.Web) to Angular 22 + ASP.NET Core 10 API.

### Page Migration Workflow

Follow these steps when migrating any entity/page:

1. **Analyze Legacy MVC Code** (from git history, see Solution Structure)
   - Read controller: `Source/ProjectFirma.Web/Controllers/{Entity}Controller.cs`
   - Review Razor views: `Source/ProjectFirma.Web/Views/{Entity}/`
   - Identify CRUD operations, special endpoints, Bootstrap patterns used

2. **Create API Artifacts**
   - Controller extending `SitkaController<T>`
   - DTOs in `WADNR.Models/DataTransferObjects/{Entity}/`
   - Static helpers in `WADNR.EFModels/Entities/{Entity}.StaticHelpers.cs`
   - Projections in `WADNR.EFModels/Entities/{Entity}.DtoProjections.cs`

3. **Run Code Generation Pipeline**
   - Build API to regenerate `swagger.json`
   - Run `npm run gen-model` in WADNR.Web

4. **Create Angular Page Components**
   - Component files in `WADNR.Web/src/app/pages/{entity}/`
   - Add route to `app.routes.ts`
   - Use `@Input()` with `BehaviorSubject` for route params

5. **Write Unit Tests**
   - MSTest for API controllers
   - Vitest for Angular pipes and helpers, Playwright for pages

6. **Update Links**
   - Point internal links at the new Angular routes (the legacy code is already removed)

7. **Run Tests**
   - `dotnet test` for API
   - `npm run test:ci` for Angular

---

## Rules (Auto-Loaded Conventions)

Rules in `.claude/rules/` are auto-loaded based on context. They define "how we do things."

| Rule | Applies When |
|------|-------------|
| `angular-patterns` | Working in WADNR.Web |
| `dotnet-patterns` | Working in WADNR.API, EFModels, Models, Common |
| `database-patterns` | Working with .sql files or schema changes |
| `write-tests` | Creating unit tests |

---

## Skills (On-Demand Workflows)

Skills in `.claude/skills/` are invoked via `/skill-name`. They define step-by-step procedures.

| Skill | When to Use |
|-------|-------------|
| `/migrate-page` | Full page migration from MVC to Angular |
| `/migrate-grid` | Data grids with `<wadnr-grid>` |
| `/migrate-map` | Maps with Leaflet |
| `/migrate-workflow` | Multi-step wizard workflows |
| `/implement-workflow` | Build create + update workflows from scratch or clone Project workflow to new solution |
| `/crud-modal` | Create/Edit modal dialog forms |
| `/add-scrollspy-toc` | Scrollspy Table of Contents sidebar |
| `/check-migration-status` | MVC to Angular migration audit |
| `/precommit-review` | Check uncommitted changes, build them, and compare with the Jira card before a commit |
| `/review` | Code review of the card's changes against `develop`, or of a given commit or range |
| `/security-review` | Security review of the same changes |
| `/retro` | End-of-card retrospective: record what the session taught |
| `/csharp-test-coverage` | Run C# tests with coverage, report uncovered lines per class |
| `/audit-a11y` | WCAG 2.2 AA accessibility audit (Playwright axe-core + ESLint template rules) |
| `/upgrade-backend` | Refresh NuGet packages across all .NET projects with license/vulnerability checks |
| `/upgrade-frontend` | Refresh WADNR.Web npm packages with license checks and a lint-by-rule gate |
| `/wadnr-story-writing` | Write, refine or review a WADNR Jira card's description and acceptance criteria |

---

## LSP Usage

Prefer the LSP tool over Grep/Glob for code navigation tasks:

| Operation | Use Case |
|-----------|----------|
| `goToDefinition` | Find where a symbol (class, method, variable) is defined |
| `findReferences` | Find all usages of a symbol across the codebase |
| `hover` | Get type information and documentation for a symbol |
| `documentSymbol` | List all symbols (classes, methods, properties) in a file |
| `workspaceSymbol` | Search for symbols by name across the entire workspace |
| `goToImplementation` | Find implementations of interfaces or abstract methods |
| `incomingCalls` | Find all callers of a function/method |
| `outgoingCalls` | Find all functions/methods called by a function |

**When to use LSP vs Grep/Glob:**
- **LSP**: Type-aware lookups, finding definitions, references, implementations, call hierarchies
- **Grep**: Text pattern matching, searching comments/strings, regex searches
- **Glob**: Finding files by name pattern
