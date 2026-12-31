---
name: retro
description: End-of-card retrospective — record what this session taught, in the right place
disable-model-invocation: false
---

Run the end-of-card retrospective. Argument, if given, is the card (e.g. `/retro WADNR-2297`); otherwise infer it from the changes worked on this session (the working tree, or the session's commits).

## 1. Harvest

List what this session taught that is **not yet recorded**. Look for:

- Gotchas hit and worked around: code generation order (database build → `Scaffold.ps1` → API build → `gen-model`), declarative table changes vs release scripts, EF Core translation failures, invalid or mixed geometry, GIS import behavior, AG Grid, Angular change detection, Playwright, git mechanics.
- **Corrections the user made** — these are the highest-value entries, because they mark where the default behavior was wrong.
- Pattern and altitude decisions: what became a shared helper or component vs stayed local, what went in a projection vs was resolved client-side, where a migrated page knowingly departs from the legacy one, and why.
- Dead ends: an approach tried and abandoned, and the evidence that killed it. These prevent a future session repeating the work.

## 2. Route each lesson

Pick the destination by scope, not convenience:

| Lesson type | Destination |
|---|---|
| Convention or trap in one layer (Angular, .NET, database, tests) | the matching `.claude/rules/*.md` file (team-visible — write it for a teammate, not for Claude) |
| Repo-wide convention or trap that no rules file covers | a `CLAUDE.md` section (also team-visible) |
| Procedure specific to one kind of task | amendment to the relevant `.claude/skills/*/SKILL.md` |
| Machine/account/environment fact, or a durable user preference | a memory entry under the project memory dir + one line in `MEMORY.md` |
| A mechanical rule that prose keeps failing to enforce | a hook, not more prose: `.claude/settings.json` if the whole team needs it, `~/.claude/settings.json` if it is personal |

**Skip** anything the repo already records, anything derivable from the code or `git log`, and anything that only mattered to this one conversation. If a lesson contradicts an existing rule, correct that rule instead of adding a second one.

## 3. Propose, then apply

Show the concrete edit for each lesson before making it. Apply small factual updates directly and report what changed. Ask first for anything that restructures a section, moves content between files, adds a hook, or rewrites `CLAUDE.md` or `.claude/rules/` prose that teammates read.

Leave all repo edits in the working tree — do not commit, and do not update Jira.
