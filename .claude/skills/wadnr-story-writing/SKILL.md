---
name: wadnr-story-writing
description: >-
  Write, review, refine or improve WADNR Jira cards (stories, bugs) in the team's card format: a bold user-story description, `[_]` acceptance criteria grouped under location headings linked to QA, "Test setup" expands only where needed, `Regression:` items for must-not-break checks, and :question_mark: open items. Grounds every item in the WADNR code and follows the review → questions → draft → approve → write workflow, with lossless Jira rich-text edits. Use whenever asked to write, draft, review, refine or check a WADNR card or its acceptance criteria. For planning the implementation of a refined card, use /plan-story instead.
---

# WADNR story writing

Adapted from the CBFish team's `cbf-story-writing` skill (`CBFish/Gemini/.claude/skills/cbf-story-writing/SKILL.md`). The rules marked *CBF-only* there (SecRole codes, BPA CCB, CWAT/alert sub-headings, Power BI, AG Grid toolbar options) are left out.

Cards live in Jira project WADNR on `sitkatech.atlassian.net` (cloudId `8ae98cd4-8942-4768-bec3-cdb47c442b9c`).

| Environment | URL |
|---|---|
| QA web app | `https://wadnr.esa-qa.sitkatech.com/` |
| QA API | `https://internalapi-wadnr.esa-qa.sitkatech.com` |
| Production | `https://foresthealthtracker.dnr.wa.gov/` |

## Workflow

1. **Read the card properly.** A default `getJiraIssue` omits custom fields, so the AC looks empty. Pass `fields: ["summary", "description", "customfield_10034", "customfield_10035", "status", "comment", "issuelinks", "parent", "updated"]`. Read linked and sibling cards; scope often belongs to a neighbour.
2. **Ground it in the code before judging it.** Check every page, field, label, role and permission the card names against the repo (see [Grounding](#grounding-in-the-code)). **Find every surface that shows the thing being changed**, not just the ones the requester named: a field on a page often also appears in a map popup (the Angular custom element *and* a server-rendered HTML endpoint), a PDF export, a carousel or a grid. List them and ask which are in scope.
3. **Review, then ask.** Report findings, then list the open questions **with a suggested default for each**, so the user can answer "go with your suggestions". Ask only what the code and existing patterns can't answer. Typical questions: date/number format, position of a new field, what to show when the value is empty (hide the row vs "—"), which of the other surfaces are in scope.
4. **Draft in chat first, already cut.** Apply [Keep it short](#keep-it-short) before showing the draft. Show the description and the full AC in the card format (`▸` stands in for an expand). Call out any choice you made beyond the user's answers.
5. **Write only on explicit go-ahead.** Writing to Jira is outward-facing. Answering the open questions is not a go-ahead; ask once more with the final draft.
6. **Verify.** Re-fetch after writing and confirm the content landed. Expands are flattened in every read-back, so ask the user to check them on the card.

## Keep it short

A card has three readers: the dev needs what's changing, where and the outcome; QA needs how to test and what passes; a future session needs the evidence. Only the first two read the visible card.

- **Visible text is what someone acts on.** One or two sentences per description section.
- **Everything else goes in one collapsed expand titled "Investigation details"** at the end of the description: proof of the diagnosis, where values come from, decisions made in refinement (with the date), out-of-scope observations. One expand per card. Record what the code can't tell you, not a restatement of the code.
- **No visible "related, not fixed here" asides.** Give it its own card or put it in Investigation details.

## Card format

**Summary**: short and meaningful.

**Description (story)**: open with the user story in **bold only**: "**As a {persona}, I need {capability}, so that {outcome}.**" Then the background (who asked, when — a date node — and the request quoted verbatim if it came by email), then the Investigation details expand.

**Description (bug)**: no user story.

1. One plain sentence: what's wrong and why it matters.
2. **Where:** the breadcrumb, itself linked to the page on QA, and who must be logged in (role names, see [Wording](#wording-rules)).
3. `####` **Steps to reproduce**: numbered, ending with the step where the wrong result is seen.
4. `####` **Expected behavior** and `####` **Actual behavior**: a sentence or two each.
5. `####` **Cause**, if known: one or two sentences naming the code at fault.
6. The Investigation details expand.

**Acceptance Criteria** (`customfield_10034`):

- Group items under `####` headings **by where they're tested**. The heading is the location, and the heading text itself is the link to the page on QA (not a separate "(QA)" link): `#### Projects › Map › project popup`. A page not on QA, or an API-only endpoint, keeps a plain heading. Every item under a heading is tested there, so items need no navigation of their own.
- Prefer a list-page link to a record link: data refreshes renumber records. Link a specific record only when that record *is* the test data.
- Every item starts with `[_]`, no numbering. A check that confirms existing behaviour the card must not break starts `[_] Regression: `. An edge case of the new behaviour is not a regression check.
- **Migration cards** (MVC → Angular page moves) label every item `New:`, `Changed:` or `Regression:` and open the AC with an info panel defining them: **New** = the Forest Health Tracker doesn't do it today; **Changed** = existing behaviour that will work differently; **Regression** = existing behaviour, same rules, new look. Classify against the legacy code (`Source/ProjectFirma.Web`, now only in git history; see CLAUDE.md), not against a prototype or the old card text. Something the new page omits is a question for the user (default: keep it), never a silent removal.
- Open each item with the expected result, aiming for under 20 words. No bold lead-ins on items; explanation belongs in Investigation details.
- Name only what the tester sees, never a back-end source (which DTO, view or column supplies the value).
- Add an expand titled **"Test setup"** after an item only when the tester needs something they couldn't guess: data to prepare (e.g. one project with a completion date and one without), an admin page to configure first, a direct URL for an API-rendered endpoint, a quirk (carousel auto-rotation). Use bold **Setup:** / **Note:** / **Compare against:** lead-ins. No expand when the heading says it all.
- One outcome per item; but the same check on several pages is one item with the pages listed under it.
- Give exact user-facing text in quotes ("Completion Date"), and exact formats with an example ("M/d/yyyy (e.g. 6/30/2025)").
- List columns or fields as a bulleted list under the item, one per bullet, not a run-on comma list.
- Mark open items with the Atlassian `:question_mark:` emoji. None may remain when the card is ready for development.

**Implementation Notes**: WADNR cards have no Implementation Notes field. Leave dev guidance out by default; the user dropped it from the first card written with this skill (2026-11-30). If the user asks for it, put it in a section at the end of the description, opening "Suggestions from refinement, not requirements; use your judgment."

**Discussion/Notes** (`customfield_10035`): one paragraph per entry, each starting with an ADF date node then " <author's initials> - " and the note (ask for initials if unknown). Append; keep existing entries verbatim.

**Estimate** (`customfield_10038`): leave blank and don't suggest a value; the team estimates.

**Given/When/Then** is optional; use it only when asked.

## Wording rules

- Roles by their display names in `WADNR.Database/Scripts/LookupTables/dbo.Role.sql`: base roles Normal User, Project Steward, Administrator, ESA Administrator; supplemental roles Can Edit Program, Can Manage Page Content, Can View Landowner Info, Can Manage Fund Sources, Can Add/Edit Users, Contacts, Organizations. Read the file rather than this list if in doubt. Map a page to who can open it through its API controller's authorization attribute (table in `.claude/rules/dotnet-patterns.md`). `[AllowAnonymous]` and `[ProjectViewFeature]` pages are open to anyone; say "logged in or not".
- Call the product "the Forest Health Tracker" on cards. WADNR is the Jira key and repo prefix.
- Use the label text the page shows. Many labels come from `<field-definition>` (the `FieldDefinition` table, editable by admins); quote the label as rendered, and check `labelOverride` in the template.
- Breadcrumbs follow the site navigation: "Projects › Featured Projects", "Home › Featured Projects carousel".
- Microsoft Style Guide: sentence case for prose, "select" not "click".
- Every mention of another card is a smart link: `{"type":"inlineCard","attrs":{"url":"https://sitkatech.atlassian.net/browse/WADNR-xxxx"}}` in ADF, `<a href="…" data-card-appearance="inline"></a>` in description HTML. In chat, `[WADNR-xxxx](https://sitkatech.atlassian.net/browse/WADNR-xxxx)`.

## Grounding in the code

| Card says | Check |
|---|---|
| A page or URL | `WADNR.Web/src/app/app.routes.ts` for the path and guard; the component under `WADNR.Web/src/app/pages/` |
| A field on a page | the template, then the DTO projection in `WADNR.EFModels/Entities/*.DtoProjections.cs` and any in-memory mapping in `*.StaticHelpers.cs` |
| Who can see it | the API controller's authorization attribute (`WADNR.API/Controllers/`) |
| A shared widget | `WADNR.Web/src/app/shared/components/` — find every page that uses it (e.g. the project popup appears on the home, projects map, organization and project type maps) |
| A map popup | two implementations: the Angular `project-detail-popup` custom element and the server-built HTML in `ProjectController.GetAsMapPopupHtml` |
| A PDF / print | the fact sheet's "Print to PDF" renders the Angular page, so page changes carry over; test both |
| A lookup value or status | `WADNR.Database/Scripts/LookupTables/` |
| Current production behaviour on a migrated page | the legacy controller and views, removed from the working tree: search with `git grep <text> 6eab64853^ -- Source/ProjectFirma.Web`, read with `git show 6eab64853^:<path>` |

**Follow existing patterns instead of inventing behaviour.** When the card describes something another page already does, find that page and mirror it.

## Editing a card without losing content

- **Re-fetch immediately before every write** and compare `updated` with the last read. Build the new content from what's there now.
- Send only the fields you're changing with `editJiraIssue`. `contentFormat` takes only `markdown` or `html`; `"adf"` fails validation.
  - **AC and Discussion/Notes** (custom rich-text fields): put the ADF doc straight into `fields` (`{"customfield_10034": {"type":"doc","version":1,"content":[…]}}`) and leave `contentFormat` unset.
  - **Description:** write HTML with `contentFormat: "html"`. Markdown drops media and expands. Shapes that worked (2026-11-30): bold paragraph `<p><strong>…</strong></p>`; date `<time datetime="YYYY-MM-DD"></time>`; quote `<blockquote><ul><li><p>…</p></li></ul></blockquote>`; expand `<details><summary>Investigation details</summary>…</details>`. Keep existing media by copying its attributes (see the CBF skill for the media markup). For anything else, `executeRead(name: "getContentFormatGuide", inputs: {toolName: "editJiraIssue"})`.
- ADF shapes for the AC:
  - Item: `{"type":"paragraph","content":[{"type":"text","text":"[_] …"}]}`
  - Location heading linked to QA: `{"type":"heading","attrs":{"level":4},"content":[{"type":"text","text":"Projects › Map › project popup","marks":[{"type":"link","attrs":{"href":"https://wadnr.esa-qa.sitkatech.com/projects/map"}}]}]}`
  - Test setup: `{"type":"expand","attrs":{"title":"Test setup"},"content":[{"type":"paragraph","content":[{"type":"text","text":"Setup: ","marks":[{"type":"strong"}]},{"type":"text","text":"…"}]}]}`
  - Open item: `{"type":"emoji","attrs":{"shortName":":question_mark:","id":"atlassian-question_mark","text":":question_mark:"}}`
  - Info panel: `{"type":"panel","attrs":{"panelType":"info"},"content":[paragraphs…]}`
  - Date node: `{"type":"date","attrs":{"timestamp":"<UTC midnight ms as a string>"}}`
- The markdown read-back escapes `[_]` as `\[\_\]`; that's display only.

## Creating or splitting a card

- Copy the source card's parent epic, components, labels and Sprint. New cards go to the "WADNR refinement queue" sprint (id `4265`) unless the user says otherwise. Set the epic through `additional_fields: {"parent": {"key": "WADNR-xxxx"}}`.
- Assign the new card to the user you're working for (`assignee_account_id` from `atlassianUserInfo`).
- Create the card before writing cross-references to it; don't invent keys.
- Link a dependency with `createIssueLink` type `Blocks` (`inwardIssue` = the blocker).
