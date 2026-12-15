---
name: "FG-TIDA Terminology"
task: "Terminology data, site and TR generator for FG-TIDA"
slug: 20261201-233233_fgtida-terminology
project: FGTIDA
phase: building
progress: 324/326
started: 2026-12-01T23:32:33Z
updated: 2026-12-15T05:20:00Z
principal_stated_goal: "An open-source Elixir/Phoenix site holding FG-TIDA terms, their definitions and the bibliography, plus a generator that turns the same data into the terminology clause of an ITU Technical Report as .docx and .pdf."
principal_stated_goal_source: prompt
principal_stated_goal_signal: 2
principal_stated_goal_locked: 2026-12-01T23:32:33Z
context_sufficient: true
interview_invoked: false
absence_review: skipped — phase 1 is local data tooling and the principal reviews L3/L2 before any build; rerun before phase 5 (public editing)
source_prompt: ../kvx/prompts/terminology-website.md
---

## Ideal State

### L3 · One sentence

Every candidate definition FG-TIDA considers lives once, in plain git-tracked YAML with its source and contributor attached, and from that one record any WG0 member can search and compare every definition of a term side by side, and the TR editor gets the terminology clause and bibliography in one step.

### L2 · Summary

The terminology work of FG-TIDA rests on one plain-text record that people read on a site, review in a GitHub diff, and turn into the TR without retyping a word.

- A WG0 member types "trust" and sees all of its definitions side by side, each with its source, status and who brought it, and can jump to any defined term used inside a definition.
- Contributors are never lost: every definition keeps its contributor, organization and contribution number through every import, edit and status change, and git holds the history.
- Whoever the group appoints as TR editor runs one command and gets the terms clause and bibliography as RST for the group's own build, plus .docx and .pdf, in ITU TR style with `[b-...]` and `[new]` marks.
- The tool is ready to hand to FG-TIDA, and later to FG-EAI TG1.1: open source, secure by design, and run by the group rather than by any one person.

### L1 · Full articulation

FG-TIDA's terminology Technical Report has to choose among many candidate definitions of words like *trust*, *human* and *AI*, which come from ITU-T Recommendations, ISO/IEC, NIST, dictionaries, law and draft SG17 texts. They arrive as contributions: Duncan's four (WG0-045 to 048) in reStructuredText, and others' (WG0-002, 044, 050, 058, 060, 080) in their own layouts, and the group will keep adding, accepting and rejecting definitions meeting by meeting.

The finished tool holds every definition once, as YAML records in git, in the formats FG-TIDA already uses (YAML for structured data, RST inline markup inside text fields). A term has many definitions. Each definition is verbatim, keeps its source notes, editor's notes and `(sic)` marks, and carries its origin (`[new]` or a bibliography key and clause), its status on the group's ladder (contributed → wg0 → fg, or rejected, withdrawn or superseded), and its attribution: contributor, organization (sFractal Consulting for Duncan), date and contribution number. Each status change records the date and the meeting or document that made it. The data files read as cleanly in a GitHub diff as on the site, and a validator refuses anything malformed before it lands.

A WG0 member opens the site, searches by term, by definition text, source, status, contributor or contribution, and sees every candidate for a term side by side. Any defined term inside a definition is a link, longest match first. Rejected, withdrawn and superseded definitions stay in the record and history but leave the default view and never reach a report.

Whoever the group appoints as TR editor runs one command and gets the terms clause and bibliography as RST chapters that drop into an FG-TIDA spec-template repo, plus .docx and .pdf. Terms defined elsewhere carry `[b-...]`, new terms carry `[new]`, and the bibliography is in ITU order. The output is the TR alone, with no contribution cover page and no editor named.

It is built for several groups from the start (FG-TIDA now, FG-EAI TG1.1 later, each with its own status ladder, key prefix and output path). It is MIT-licensed, has no secrets or private paths in its history, and has a supply chain that is pinned, audited and scanned. It goes public, and later takes web edits from fewer than ten allowlisted editors who sign in with GitHub, only on Duncan's word.

## Problem

Candidate definitions for FG-TIDA are scattered across four RST contributions in two citation styles. WG0-045 and WG0-046 cite `[b-key]` against a keyed bibliography. WG0-047 and WG0-048 cite the full source inline and list the bibliography by publisher, without keys. Meeting by meeting, the group needs to compare definitions, track which are accepted, and keep attribution, and in the end it has to produce a TR clause in ITU style. Doing that by hand loses contributor attribution (it happened on the FG-EAI glossary on 2026-11-28) and invites copy errors.

## Vision

Duncan demos it at a WG0 meeting: he types "trust" and the screen shows fourteen definitions in one column, each with an X.1252, NIST or draft-SG17 badge, its status and "Duncan Sparrell, sFractal Consulting, FG-TIDA-WG0-047". He clicks "trust anchor" inside one definition and lands on that term. Then he runs `mix terms.report` and opens a .docx that looks like clause 3 of a real ITU TR. Euphoric surprise: the room asks whether FG-EAI can use it too, and the answer is yes, because it was built for several groups from day one.

## Out of Scope

- No database in phases 1–3; git-tracked YAML is the source of truth.
- No public deploy, no web editing and no sign-in before phase 5, and phase 5 only on Duncan's word.
- No FG-EAI data in phases 1–3. The multi-group model is built, and FG-EAI's ladder and cover-page wrapper are added when it joins.
- No Python authored anywhere (running CUTEspecs/Sphinx as an existing tool is fine), and no npm.
- No TR editor named anywhere; the field exists and stays empty until the group appoints one.

## Principles

- Verbatim beats tidy: source text, notes and `(sic)` marks are kept exactly; editorial comment lives only in editor's notes.
- Attribution is part of the data, never metadata that a tool may drop.
- The files are the product, and the site is a view of them. A GitHub diff must be as readable as the page.
- Fail loud: an importer or validator that cannot place a line reports it and never guesses silently.

## Constraints

- Elixir 1.20 / OTP 29, Phoenix 1.8 (LiveView for search), bun for any JS tooling. No Python authored, no npm.
- Data: YAML records under `data/<group>/terms/<slug>.yaml` and `data/<group>/bibliography.yaml`, with RST inline markup inside text fields, matching FG-TIDA spec-template conventions.
- YAML parsed without creating atoms from input, with size and depth limits.
- MIT license; README carries the FG-TIDA participation/IPR note from spec-template.
- Local git from the first minute. A private GitHub repo `sparrell/fgtida-terminology` is created only after Duncan says yes to the name. It goes public only on a separate yes. Duncan gave that yes on 2026-12-04 ("go ahead with repo can be public"); public since then, after a clean history scan.
- Organization for Duncan is sFractal Consulting, never CDP.

## Features

### F0 · Cross-cutting
Why: The repo is safe to make public on day one and stays that way, because it will be handed to a UN standards group.

- [x] ISC-1: The project is a git repo on branch `main` whose every phase lands as local commits.
- [x] ISC-2: `LICENSE` is the MIT license text.
- [x] ISC-3: `README.md` carries the FG-TIDA participation/IPR note copied from spec-template.
- [x] ISC-4: `SECURITY.md` says how to report a vulnerability.
- [x] ISC-5: `mix hex.audit` exits 0.
- [x] ISC-6: `mix deps.audit` (mix_audit) exits 0.
- [x] ISC-7: `mix sobelow --exit medium` exits 0, with any skipped finding recorded with a reason in `.sobelow-conf`.
- [x] ISC-8: Anti: no secrets, tokens, `/Users/` paths, email addresses or phone numbers appear in any tracked file or in git history (probe: a scan script over `git log -p`).
- [x] ISC-9: Anti: `git ls-files` lists no file matching `*.py` or `package-lock.json`.
- [x] ISC-10: Each tagged release commits a CycloneDX SBOM generated by `mix sbom.cyclonedx` (through `mix bom`) for that version: `mix release.tag` refuses to tag unless the committed BOM files match a fresh `mix bom` and the ISC-10 and ISC-113 tests pass, and the ISC-10 test fails when the SBOM names another version.
- [x] ISC-11: Anti: the `tr_editor` field is empty in every group config.

### F1 · Data model and validator
Why: One schema serves every group, and nothing malformed ever lands, so the files stay trustworthy as the group edits them.

- [x] ISC-12: Each group config `data/<group>/group.yaml` names its settings (status ladder, bibliography key prefix, output path).
- [x] ISC-48: The `fgtida` ladder runs contributed → maintainer-approved → wg0 → fg, with off-ladder statuses (rejected, withdrawn, superseded) (maintainer-approved added 2026-12-04 with F13).
- [x] ISC-13: A term file holds one term (display form, slug, optional abbreviation) with a list of entries.
- [x] ISC-57: Each entry has a kind (definition, provision, undefined).
- [x] ISC-14: Each definition has a stable id unique across its group.
- [x] ISC-15: Each definition keeps source notes in a field separate from editor's notes.
- [x] ISC-16: Each definition's origin is `new` or a bibliography key, with an optional clause.
- [x] ISC-17: Each definition's status is one of its group's ladder values.
- [x] ISC-18: Each `contributed` definition carries at least one attribution (contributor, organization, date, contribution number).
- [x] ISC-19: Each definition carries a status history whose every entry names its change (date, meeting or document).
- [x] ISC-20: Each bibliography entry has its fields (key, full citation, optional publisher, date, URL, draft flag).
- [x] ISC-21: `mix terms.validate` fails on a definition id used twice.
- [x] ISC-22: `mix terms.validate` fails on an origin key that is not in the bibliography.
- [x] ISC-23: `mix terms.validate` fails on a `see` override whose target does not exist.
- [x] ISC-24: `mix terms.validate` fails on a status that is not on the group's ladder.
- [x] ISC-25: `mix terms.validate` fails on a contributed definition with no attribution.
- [x] ISC-26: Anti: a malformed or oversized YAML file makes the validator exit non-zero with its location (file, line), never a stack trace.
- [x] ISC-27: Anti: loading YAML creates no new atoms (probe: atom count is unchanged after loading a file full of unknown keys).
- [x] ISC-28: `mix terms.validate` exits 0 on the committed data.

### F2 · Importer and initial data
Why: The four submitted contributions become the first record with zero silent drops, so the group starts from exactly what Duncan submitted.

- [x] ISC-29: `mix terms.import --from <dir>` reads the contributions from the directory given (no hard-coded path).
- [x] ISC-30: Imported definition counts equal the RST entry counts: WG0-045 13, WG0-046 6, WG0-047 89, WG0-048 22.
- [x] ISC-31: Every imported definition's text matches its RST entry (notes, `(sic)` marks included) after whitespace normalization.
- [x] ISC-32: Every imported definition has status `contributed`.
- [x] ISC-49: Every imported definition carries an attribution (Duncan Sparrell, sFractal Consulting, its contribution number, its submission date from `SUBMITTED.md`).
- [x] ISC-33: Every `[b-...]` key in WG0-045/046 resolves to a bibliography entry carrying that contribution's citation text.
- [x] ISC-34: Every inline citation in WG0-047/048 resolves to a bibliography key (by rule for ITU-T Recommendations, by the reviewed `import/keymap.yaml` otherwise).
- [x] ISC-50: Every imported WG0-047/048 entry keeps its full inline citation in a `citation` field.
- [x] ISC-35: Every `[DRAFT]` entry keeps its mark in the imported text.
- [x] ISC-51: Every bibliography entry cited by a `[DRAFT]` entry has `draft: true`.
- [x] ISC-36: A term that appears in several contributions becomes one term file holding every definition.
- [x] ISC-52: A definition submitted identically in two contributions is stored once, keeping both attributions.
- [x] ISC-37: The importer exits non-zero listing every unparsed line, unless `--allow-unparsed` is given.
- [x] ISC-38: Anti: no attribution is dropped: the count of (definition, contribution) pairs after import equals the RST entry count of 130.
- [x] ISC-39: Re-running the importer on the same input produces no git diff.
- [x] ISC-58: The 8 entries under WG0-048 "Related provisions" import with kind `provision`.
- [x] ISC-59: Entries whose text is "(no definition)" import with kind `undefined`.
- [x] ISC-86: Contributions by others import through one reviewed manifest each under `import/<group>/manifests/`, and every manifest entry is in the committed data: WG0-002 43, WG0-044 10, WG0-050 20, WG0-058 9, WG0-060 22, WG0-080 81 (Duncan, 2026-12-02: "add the 6 terminology contributions").
- [x] ISC-87: Every manifest entry carries one attribution per author of its own contribution (contributor, organization, date, contribution number) and never the importer's; its status history names that contribution.
- [x] ISC-88: A malformed manifest (missing attribution field, unknown kind) is listed by the importer and adds nothing; a valid one adds entries with stable ids (`<term>-new-wg0-NNN` for new terms).
- [x] ISC-89: Every manifest text, source note and editor's note appears verbatim (whitespace normalized; grid-table cells read as cells) in the contribution its `source_file` names.
- [x] ISC-91: A `provision` entry may have empty text only when it carries a citation; any other non-`undefined` entry still needs text.

### F3 · Local read-only site (phase 2)
Why: A WG0 member finds and compares every definition of a term in seconds.
Reach: http://127.0.0.1:4000/ → searchbox "Search terms" ; /terms/<slug> → heading "<term>" ; /bibliography → heading "Bibliography"

- [x] ISC-40: Searching "trust" lists every non-hidden trust definition with its labels (source, status badge, attribution) (probe: Interceptor at desktop, phone widths).
- [x] ISC-41: A defined term inside a definition links to that term, longest match first, never to itself.
- [x] ISC-42: Anti: a `<script>` inside a definition renders as text (probe: rendering test).
- [x] ISC-43: Anti: the local server binds 127.0.0.1 only.
- [x] ISC-53: Responses carry a strict Content-Security-Policy with no inline script.
- [x] ISC-44: The harness runs end to end: launch, ready, a search driven through the F3 `Reach:` entry, evidence captured, teardown.
- [x] ISC-60: Search filters (status, source, contributor, contribution) combine with the query, and the URL carries them so a search can be shared.
- [x] ISC-61: `/terms/<slug>` lists every non-hidden entry with origin, status badge and attribution, and holds hidden entries (rejected, withdrawn, superseded) in a collapsed section.
- [x] ISC-62: Every `[b-...]` inside a definition and every origin badge links to its entry on `/bibliography`.
- [x] ISC-63: A term mention links to the definition when its term has one visible definition, to the term page when it has several, and to the `see` override's target when one is set.
- [x] ISC-64: Anti: the search input is capped at 200 characters and matched as plain text, never as a regex, path or command.
- [x] ISC-65: Anti: a bibliography URL renders as a link only when it is http or https.
- [x] ISC-66: `mix terms.validate` fails on an inline `[b-...]` key, in a definition or a note, that has no bibliography entry.
- [x] ISC-67: An inline key a contribution cites without listing it imports as a bibliography entry marked `missing: true` and is reported by the importer, and the site labels it "citation missing"; no citation text is invented.
- [x] ISC-68: A note that starts "[Editor's Note]" or "Editor's note" (either apostrophe, any case) imports into `editor_notes`, never `source_notes`, and the site shows it with one "Editor's note:" label, never two.
- [x] ISC-70: Defined terms are cross-linked inside source notes and editor's notes by the same rules as definitions (longest match, no self-link, `see` override); citations stay plain text (Duncan, 2026-12-02: "link terms in notes too").
- [x] ISC-71: Every term link and citation link looks like a link wherever it appears (definition, note, editor's note, citation): primary colour with a dotted underline, at 1440 and 390.
- [x] ISC-72: A term inside `*emphasis*` or `**strong**` is linked like plain text (`<em><a class="termlink">…</a></em>`); ``literal`` text is never linked.
- [x] ISC-73: A hyphen joins words: a term never links from inside a hyphenated word ("EAI" in "FG-EAI", "human" in "human-like"), and a multi-word term also matches its hyphenated form ("real-person" links to real person).
- [x] ISC-69: A plural ending in "ies" is a mention of its "y" term ("entities" links to entity).
- [x] ISC-90: An RST hyperlink (`` `text <url>`__ ``) in a definition, note or citation renders as a link only when the URL is http or https (otherwise as its text), and a `:ref:` role renders as its text.

### F4 · TR generator (phase 3)
Why: The TR editor gets the clause in one step, in the group's own build format.

- [x] ISC-45: `mix terms.report --group fgtida --status fg` writes RST chapters (definitions, references) in the style of WG0-045..048.
- [x] ISC-54: Anti: report output carries no cover block, no editor name.
- [x] ISC-46: The `--format docx` output renders like clause 3 of a real ITU TR (probe: rendered page images judged against a real TR).
- [x] ISC-55: The `--format pdf` output renders like clause 3 of a real ITU TR (probe: rendered page images judged against a real TR).
- [x] ISC-74: A definition with a bibliography origin is listed under "3.1 Terms defined elsewhere" with its `[b-...]` key; a `new` one under "3.2 Terms defined in this Technical Report" marked `[new]`; each is numbered 3.1.n or 3.2.n, sorted by term.
- [x] ISC-75: The bibliography lists exactly the keys the reported entries cite (origins and inline keys in text and notes), in ITU order: ITU-T Recommendations by series and number, then ISO and ISO/IEC by number, then the rest alphabetically.
- [x] ISC-76: Only `definition` entries at the requested statuses reach the report; the default status is the top of the group's ladder; asking for a hidden status (rejected, withdrawn, superseded) is refused.
- [x] ISC-77: Every reported definition's text, source notes and editor's notes appear verbatim, and a `citation missing` source is printed as "citation missing", never filled in.
- [x] ISC-78: Anti: a selection with no definitions exits non-zero with the reason, never writes an empty clause silently.
- [x] ISC-79: pandoc reads the generated RST with `--fail-if-warnings`.
- [x] ISC-80: Chinese text (3.1.22, [b-CAICT-2024]) renders as the source characters in the Word-rendered .docx and in the .pdf (judge miss, 2026-12-02: mojibake in docx).
- [x] ISC-81: No bibliography key collides with its citation in either output: a key wider than the 4 cm key column puts its citation on the next line at the indent, and a key never wraps (judge miss: "[b-UNCITRAL MLIT]UNCITRAL").
- [x] ISC-82: Both outputs carry a centred page number "– N –" at the top of every page, and notes are flush-left 12 pt, as in the ITU template (judge miss).
- [x] ISC-83: A lettered list quoted inside a definition keeps its source labels "(a)", "(b)" in both outputs (judge miss: PDF re-lettered eIDAS as "a.").
- [x] ISC-84: `terms.report` lists on stderr every bibliography key it prints as "citation missing", with the entries that cite it.
- [x] ISC-85: Definitions of the same term are ordered by their origin key in ITU order, the same order as the bibliography.

### F6 · How-to section and site version (phase 4; plan F1 and F4)
Why: Each feature's how-to page is written first and becomes its requirement; anyone can see which version of the site they are reading and what the number means.
Reach: http://127.0.0.1:4000/howto → heading "How-to" ; /howto/versioning → heading "How the site is versioned"

- [x] ISC-92: `/howto` lists every how-to page with a link to `/howto/<slug>`, and states the rule that a feature's how-to page is written before the feature.
- [x] ISC-93: The header on every page links to `/howto`.
- [x] ISC-94: `/howto/versioning` says the version is A.B.C under Semantic Versioning: A only for an incompatible change and 0 for now, B for new terms or features, C for bug fixes; it links to https://semver.org/.
- [x] ISC-95: Every page's footer shows the site version read from `mix.exs` as "v<version>", linked to `/howto/versioning`.
- [x] ISC-96: `mix.exs` carries a version of the form 0.B.C.
- [x] ISC-97: `/howto/proposing-terms` is labelled a proposed method that WG0 has not agreed, gives the states contributed → maintainer-approved → wg0 → fg, says merging a pull request makes it maintainer-approved, and links "authorized user" to the access page.
- [x] ISC-99: `/howto/access` is labelled a proposed method and says reading is open to everyone, proposing to people on the editor list, and approval by maintainers then the WG0 meeting (sign-in method decided 2026-12-04, see ISC-156; was "anyone on the WG0 mailing list" and "sign-in still open").
- [x] ISC-100: At 390 px the header title is not cut off on any page: below the `lg` breakpoint it reads "FG-TIDA" and the full name shows from `lg` up, on one line, so it never runs into the menu (acceptance miss, 2026-12-04: "FG-TIDA Termin…"; 2026-12-06: between 642 and 800 px the full name wrapped and overlapped Search, so the switch moved from `sm` to `lg`).
- [x] ISC-98: Anti: an unknown `/howto/<slug>` returns 404, and a slug is matched only against the fixed page list, never used as a path.

### F7 · About page (phase 4; plan F5)
Why: A visitor learns how the site works, what it is built on and why, and where it sits in the wider standards picture.
Reach: http://127.0.0.1:4000/about → heading "About this site"

- [x] ISC-101: `/about` explains how the site works and links to `/howto`.
- [x] ISC-102: `/about` says the site is built on Erlang, Elixir, OTP and Phoenix, gives OTP's official name (Open Telecom Platform) once, in its history paragraph, calls it One Tough Platform after a conference talk Duncan gave a long time ago (venue not stated, because the dictation was unclear; reference marked still to add), says why the name fits, and outside that paragraph writes "One Tough Platform", never bare "OTP" except as "(OTP)" after the name.
- [x] ISC-103: `/about` says why the stack was chosen, security included, and that nobody needs to know Elixir, Erlang/OTP or Phoenix to change the site because they can ask their AI.
- [x] ISC-104: `/about` links the CITS site and names CAITS (Collaboration on AI Trust Standards; was CAISS until 2026-12-04) as a proposed work item for the Dispatch Committee that does not exist yet.
- [x] ISC-105: Every page's footer links to `/about` and the version, styled like the rest of the footer text; the header does not link About (amended 2026-12-04, Duncan: About and the version belong in the lower text); at 390 px the header title is not clipped and nothing scrolls sideways.
- [x] ISC-181: Every page's header links `/propose` beside Search, Bibliography, How-to under the one word "Contribute", at every width (Duncan, 2026-12-07: a link to the page says "Contribute"; the long form "Contribute term[src]:definition" stays only as the heading of `/propose`, where it shows the form of an entry. Earlier: Duncan, 2026-12-04, reaching the proposal form only through the how-to was a miss).
- [x] ISC-259: The home page card for `/propose` is titled "Contribute", the same word the how-to's link to `/propose` uses.
- [x] ISC-182: Anti: no page calls the site read-only, and no page says that WG0 or the FG decides which definitions FG-TIDA uses; the footer of every page opens with the site's line, "The terminology of trust and identity for humans and agentic AI" (Duncan, 2026-12-08, replacing the 2026-12-04 footer "WG0 decides which ones FG-TIDA uses": use is read from the work products, it is not a verdict).
- [x] ISC-107: `/about/cits` describes CITS from a CAITS point of view, using only facts from the CITS page and the FG-TIDA ToR (full name, purpose, ITU-T hosting, who takes part, the Global ITS Communication Standards Database), quotes the ToR sentence naming CITS, links back to the CITS site, its ToR and its standards database, and is linked from `/about`.
- [x] ISC-108: `/about` links each how-to page by name, not only the index.
- [x] ISC-110: `/about` has a software supply chain section (plan F10) that says the site is built with AI help (LifeOS, Claude Code, and the Claude models Opus, Sonnet and Haiku) and that Duncan Sparrell directs the work (no claim of a review step the record does not show), ties the lists to trust and identity, and links the SBOM and AIBOM files and the supply-chain how-to (ISC-116) (Duncan, 2026-12-04: "add the About paragraph"; links only on About, never the footer).
- [x] ISC-109: Anti: the app compiles with no warnings (`MIX_ENV=test mix compile --force --warnings-as-errors`), so a duplicated route or clause fails the check (acceptance miss, 2026-12-04: `/about/cits` route and `cits/2` each defined twice while all tests passed).
- [x] ISC-106: Anti: the words "Open Telecom Platform" appear on no page except inside `/about`'s OTP history paragraph.

### F8 · Software and AI bills of materials (phase 4; plan F10)
Why: A reader can see what the site is built from, software and AI alike, and check it, which is the group's own question asked of itself.
Reach: http://127.0.0.1:4000/about#supply-chain → links to the four BOM files

- [x] ISC-111: `/howto/supply-chain` exists, is listed on `/howto`, and explains the SBOM and the AIBOM, both formats (CycloneDX 1.6; SPDX 2.3 for the SBOM and SPDX 3.0.1 with its AI profile for the AIBOM), that `mix bom` regenerates them, and how a reader checks them.
- [x] ISC-112: `mix bom` writes `priv/static/bom/sbom.cdx.json`, `sbom.spdx.json`, `aibom.cdx.json` and `aibom.spdx.json`, and each is served at `/bom/<file>` with a JSON content type.
- [x] ISC-113: Both SBOM files list every package in `mix.lock` that the production build uses, each with its locked version, so a stale SBOM fails the test.
- [x] ISC-114: Each of the four files validates against its format's official JSON schema (vendored under `test/fixtures/schemas/`): `bun scripts/validate-boms.ts` exits 0.
- [x] ISC-115: Both AIBOM files come from one source, `data/aibom.yaml`, and name the LifeOS harness, Claude Code, and the models claude-opus-5-5, claude-sonnet-5-5 and claude-haiku-5-5 (supplier Anthropic), each with what it did, taken from the session record (Opus: building and acceptance checks; Sonnet: some build turns; Haiku: reading source web pages).
- [x] ISC-116: `/about#supply-chain` links all four files and `/howto/supply-chain`, says what each file is, and no longer says the lists are unpublished.
- [x] ISC-117: Anti: no BOM link appears outside `/about` and the how-to page (Duncan, 2026-12-04: "just needed in about not on every webpage").
- [x] ISC-118: Anti: "CAISS" appears on no page, in any letter case and in element ids too; the collaboration is CAITS, the Collaboration on AI Trust Standards (Duncan, 2026-12-04, pending Arnaud).
- [x] ISC-120: Anti: the SPDX AIBOM claims no profile it does not meet: `profileConformance` is `core` and `software` only, because the AI profile needs model release times that are not recorded (Duncan, 2026-12-04: does not know them), and each model's `software_primaryPurpose` is `model`. The how-to says this.
- [x] ISC-121: Anti: the supply-chain how-to claims only what the files hold: checksums and declared licenses "where the package publishes them", Erlang and Elixir's own applications listed without checksums, build tools (esbuild, tailwind) named as build-time, and the mix.lock check limited to Hex packages, since mix.lock also lists dev and test tools and the SBOM also lists Erlang and Elixir's own applications.
- [x] ISC-127: Anti: neither SBOM lists a Hex package that only development or testing uses (acceptance miss, 2026-12-04: cc_precompiler, elixir_make and fine came in through test-only lazy_html although `mix bom` asks for prod). Build-only wrappers (esbuild, tailwind) carry CycloneDX scope `excluded`.
- [x] ISC-128: Both SBOMs list the vendored JavaScript the site serves: topbar 3.0.0 (MIT, `assets/vendor/topbar.js`), read from the file's own header (acceptance miss, 2026-12-04).
- [x] ISC-129: `mix bom` checks all four files against their schemas and fails without leaving invalid files claimed as checked, so the how-to's "checked before it is published" is enforced, not remembered.
- [x] ISC-130: All four BOM files name the site at the version in mix.exs (acceptance miss, 2026-12-04: files written before the 0.5.0 bump still said 0.4.0).
- [x] ISC-131: In the SPDX SBOM the build-only wrappers (esbuild, tailwind) are `BUILD_DEPENDENCY_OF` the site, never `DEPENDS_ON`, matching CycloneDX scope `excluded` and the how-to (acceptance miss, 2026-12-04).
- [x] ISC-132: Anti: About and the home page claim no more than the pages and files hold: About does not call the SBOM "every software package the site uses", and the home page's How-to card does not promise a page for each feature (acceptance miss, 2026-12-04).
- [x] ISC-133: Both SBOMs list the tools the asset build runs, at the versions in `config/config.exs`: Tailwind CSS (`tailwindcss`, MIT, required, because its generated CSS ships in every page) and esbuild (MIT, CycloneDX scope `excluded`, SPDX `BUILD_DEPENDENCY_OF`) (acceptance miss, 2026-12-04: served CSS says tailwindcss v4.3.3, SBOM listed only the Elixir wrappers).
- [x] ISC-134: About's "audits its dependencies for known vulnerabilities" is enforced: `mix bom` runs `mix deps.audit` and `mix hex.audit` and fails on any finding, and About says the audit runs whenever the bill of materials is built.
- [x] ISC-119: Every commit from F8 on carries a `Co-Authored-By` trailer naming the model that made it, so git records the AI part (plan F10, use case 051).

### F9 · Home page with the FG-TIDA logo (phase 4; plan F8)
Why: A visitor lands on a page that says what the site is and leads to every feature, under the group's own logo, instead of straight into a search box.
Reach: http://127.0.0.1:4000/ → the FG-TIDA logo and links to every feature

- [x] ISC-122: `/` is a landing page: the FG-TIDA logo (alt text "FG-TIDA logo", shown in the hero from `lg` up, as tida.community shows its shield only on wide screens; narrower screens have the header logo), one or two sentences on what the site is, and a card for each feature: `/search`, `/bibliography`, `/howto`, `/propose` ("Contribute") and `/caits`. About and the version are not cards: they are plain links in the lower text (Duncan, 2026-12-04). It says the TR and TS are generated from this data by commands, links the how-to that explains them, and links no TR or TS file the site does not serve (amended 2026-12-04: "not on the site yet" was stale once F14 shipped).
- [x] ISC-123: Search lives at `/search`; every search test runs there. An old link `/?q=…` redirects to `/search` with the same query parameters, so links already shared keep working.
- [x] ISC-124: Every page's header shows the logo beside the title, the title links to `/`, the header's Search link goes to `/search`, and the browser tab icon is the logo.
- [x] ISC-125: At 1440 and 390 px, `/` and `/search` have no sideways scroll and the header title is not clipped.
- [x] ISC-126: Anti: the logo is FG-TIDA's own, byte for byte as served by the TIDA datatracker (`/static/images/fg-tida-logo.png`, sha256 `39ef3ba3e219d70854bee6164e58d1afa1a02fb73ce6b0f93ae7d24201ab670f`), never redrawn (Duncan, 2026-12-04: "use the tida logo as on datatracker page").

### F10 · Filter by standards body and by where a term is used (phase 4; plan F9)
Why: A reader narrows the record to one body's definitions (only IETF, only ITU-T), or to the terms one FG-TIDA work product actually uses, without reading the documents.
Reach: http://127.0.0.1:4000/search → selects "Standards body" and "Used in" ; /howto/filters → heading "How the search filters work"

- [x] ISC-135: `/search` has a "Standards body" filter whose options are the publishers recorded in the bibliography for sources the entries cite; picking one shows only entries whose origin's bibliography entry has that publisher. It combines with the query and the other filters and is carried in the URL as `body=`.
- [x] ISC-136: Anti: an entry whose origin is `new`, or whose source records no publisher, never passes a body filter; the publisher is matched exactly as recorded, never guessed.
- [x] ISC-137: `data/<group>/work_products.yaml` lists each work product once (id, title, and where its current baseline lives: a GitHub `repo` as owner/name with an optional `path`, or a local `file`). It names only the most recent baseline or current text of each work product, never older versions or contributions (Duncan, 2026-12-04).
- [x] ISC-138: `mix terms.validate` fails on a work product with both or neither of `repo` and `file`, a duplicate id, a `repo` not of the form owner/name, or a `file` that is not .md, .rst or .txt.
- [x] ISC-139: `mix terms.usage` reads each work product's current baseline (the repo's default branch, recording the commit it read, or the file), finds every defined term in it by the site's cross-link rules (whole word, any case, plurals, the hyphen rule, abbreviations), and writes `data/<group>/usage.yaml`: per work product its id, what it read, and the sorted slugs of the terms it uses. Doc level only: no page, clause or line (Duncan, 2026-12-04).
- [x] ISC-140: `/search` has a "Used in" filter listing the work products in `usage.yaml` by title; picking one shows only the terms that work product uses. It combines with the query and the other filters and is carried in the URL as `used_in=`.
- [x] ISC-141: Anti: `mix terms.usage` runs git with an argument list, never a shell string, only against `https://github.com/<owner>/<name>`; a failed fetch or unreadable file exits non-zero naming the work product and leaves the old `usage.yaml` untouched.
- [x] ISC-142: `mix terms.validate` fails when `usage.yaml` names a work product that is not in `work_products.yaml` or a slug that is not a term.
- [x] ISC-143: `/howto/filters` is listed on `/howto` and says where each filter's data comes from (the bibliography's publisher; the latest baseline of each work product, document level), how to add a work product and how to refresh the usage list.
- [x] ISC-144: At 1440 and 390 px `/search` with its eight filters has no sideways scroll and the header title is not clipped.

### F16 · ITU-T A.5 status and licence of each source (issue 6)
Why: A working group sees at a glance which candidate definitions come from a body ITU-T may already reference, so it knows which are simple to adopt and which need more steps.
Reach: http://127.0.0.1:4000/search → selects "ITU-T A.5" ; /terms/trust → badge "A.5: yes" ; /licences → heading "Licences"

- [x] ISC-243: `data/<group>/bodies.yaml` (optional) records each body under the exact publisher name the bibliography uses, with `a5` true or false, which every document of that publisher inherits.
- [x] ISC-244: `mix terms.validate` fails on a body with no name, an `a5` that is not true or false, a name listed twice, a name no bibliography entry has as its publisher, or a `licence` that is not a key in `licences.yaml`.
- [x] ISC-245: Every entry whose source is in the bibliography shows "A.5: yes" or "A.5: no" on its card, wherever the card appears.
- [x] ISC-246: Anti: an entry whose origin is `new` shows no A.5 flag.
- [x] ISC-257: Anti: a source whose publisher is missing, or is not recorded in `bodies.yaml` with `a5: true`, shows "A.5: no" (the flag is read from the record, never guessed).
- [x] ISC-247: `/search` narrows results by an "ITU-T A.5" filter carried in the URL as `a5=yes` or `a5=no`.
- [x] ISC-248: `mix terms.validate` fails on a licence in the optional `data/<group>/licences.yaml` that has no `key`, no `name`, a key listed twice, or a `url` that is not http(s).
- [x] ISC-249: `/licences` lists every licence in `licences.yaml` by name.
- [x] ISC-258: An entry shows a licence name on its card, linked to `/licences`, only when its source's body records a `licence`.
- [x] ISC-250: The committed `data/fgtida/bodies.yaml` records as `a5: true` exactly these publishers: IEEE, IETF, NIST, OMG, W3C (qualified on ITU-T's list on the date read), ISO (A.5 needs no qualification step for ISO or IEC; Duncan, 2026-12-07: treat them as qualified, no special category), ITU-T, FG-TIDA (ITU's own text).
- [x] ISC-251: `/howto/filters` says the A.5 flag comes from ITU-T's published list of A.5 organizations, giving the date it was read.

### F17 · Used and unused terms, and a replaced definition (issue 7)
Why: A reader sees which terms FG-TIDA's work products use and which are unused, and what replaced a definition that was superseded, so the history is kept without any verdict on an unused candidate.
Reach: http://127.0.0.1:4000/terms/trust → line "Used in" or "Unused" ; /search → selects "In use"

- [x] ISC-252: A term page says, under the heading, "Used in" followed by the title of each scanned work product that uses the term, or "Unused" when no scanned work product uses it. Use is recorded per term, from `usage.yaml`, never per definition.
- [x] ISC-253: Each term heading in search results carries "used" or "unused" by the same rule.
- [x] ISC-254: `/search` narrows results by an "In use" filter carried in the URL as `use=used` or `use=unused`.
- [x] ISC-255: `mix terms.validate` fails on a `superseded_by` whose own entry does not have the status `superseded`, or whose id is not another entry of the same term.
- [x] ISC-256: The card of an entry with `superseded_by` links to the replacing entry under the words "Superseded by".

### F18 · Privacy note (issue 10)
Why: Before sign-in opens to WG0, a person can read what the site holds about them, what becomes public, and what cannot be undone, and the note says only what the site really does.
Reach: http://127.0.0.1:4000/privacy → heading "Privacy note" ; /signin → link "privacy note" ; any page → footer link "Privacy"

- [x] ISC-260: `/privacy` is headed "Privacy note" and says who runs the site: Duncan Sparrell (sFractal Consulting), as a working prototype for FG-TIDA WG0, and that the note will be updated when FG-TIDA takes the site over.
- [x] ISC-261: `/privacy` says what a reader meets without signing in: no sign-in is needed; one session cookie, which the forms need, lasting 12 hours; a log line for each request with the IP address, kept by the hosting provider for a short time; the colour theme kept in the browser; no analytics and nothing loaded from another site.
- [x] ISC-262: `/privacy` says what is held about an editor (name, email address, organization and role, on a list kept by hand) and what signing in does: the code is mailed through the mail provider, the session cookie carries the email address in encrypted form, and sign-in events are logged by name.
- [x] ISC-263: `/privacy` says what is public: the name and organization attached to each contribution, on the site, in its pull request and in the public git history; and that the email address is never displayed and is not in the repository.
- [x] ISC-264: `/privacy` says, before anyone contributes, what cannot be undone: a name can be corrected or anonymised in the current record on request, and past versions of a public repository cannot be fully erased.
- [x] ISC-265: `/privacy` names the outside services that process the data: Fly.io (hosting, in the United States), Postmark (the sign-in mail) and GitHub (pull requests and the public repository).
- [x] ISC-266: Anti: `/privacy` does not say the site collects a GitHub account, and does not say names appear in the generated reports; neither is true as built (checked against the code, 2026-12-08).
- [x] ISC-267: The contact line on `/privacy` shows the address in the `PRIVACY_CONTACT` environment variable as a mail link when it is set; when it is not set, it names the maintainer on GitHub. Anti: no contact address is in any tracked file (ISC-8 holds).
- [x] ISC-268: The footer of every page links `/privacy` under the word "Privacy", and `/signin` links it in its opening text.
- [x] ISC-269: At 1440 and 390 px `/privacy` has no sideways scroll and the header title is not clipped.
- [ ] ISC-270: Open until the site moves to FG-TIDA: the operator named on `/privacy` changes from Duncan to FG-TIDA, tracked with ISC-180 in GitHub issue 2.

### F19 · Theme buttons work on the live site (issue 13)
Why: A reader who picks light or dark gets it, on the live site as on a local one, and a static file the pages name can never again be served locally and refused in production.
Reach: https://terms.sfractal.com → header buttons system, light, dark

- [x] ISC-271: A top-level static file listed in `static_paths` is served under its fingerprinted production name as well as its plain name: `/theme-<hash>.js` answers 200 as JavaScript when that file exists.
- [x] ISC-272: Anti: a top-level path that is not a listed file or a fingerprinted name of one is still refused with 404.
- [x] ISC-273: On the live site, clicking the dark button turns the page dark, a reload keeps it dark, and clicking the system button clears the choice.

### F20 · Source hierarchy and the legal-text tag (issues 12 and 11)
Why: A reader can ask for everything from ITU, or only ITU-T, or only one group, and gets it; each body is spelled one way; and a definition that comes from a law says so, with its jurisdiction, as one more fact about its source.
Reach: http://127.0.0.1:4000/search → selects "Standards body" (bodies listed under their parents) and "Legal text" ; /terms/<slug> → badge "legal text" ; /bibliography → each source's place in the hierarchy ; `mix terms.report` → bibliography grouped by top-level body

- [x] ISC-274: A body in `bodies.yaml` may carry an `id`, a dotted lower-case path such as `itu.t.sg17`; its parent is the id without its last part, and a bibliography entry names its body by `body: <id>`. The catalog gives each source its body and the names from the top level down.
- [x] ISC-275: `mix terms.validate` fails on a body id that is not a dotted lower-case path, an id listed twice, an id whose parent is not listed, a top-level body with no `a5`, a bibliography `body` that is no listed id, an entry with both `body` and `publisher`, and a `publisher` in a group whose bodies carry ids.
- [x] ISC-276: The body filter keeps the entries whose source sits at the chosen body or anywhere below it, combines with the other filters and shows in the URL.
- [x] ISC-277: The body filter lists each body under its parent, and only bodies that have a cited source at or below them.
- [x] ISC-278: A source inherits `a5`, `licence` and `jurisdiction` from the nearest body at or above its own that records one.
- [x] ISC-279: In the committed data every bibliography entry has a `body`, none has a `publisher`, and no two bodies share a name.
- [x] ISC-280: A bibliography entry marked `legal: true` puts a "legal text" badge with its jurisdiction on every definition from that source, on the term page and in search results.
- [x] ISC-281: `mix terms.validate` fails on a `legal` that is not true or false, and on a legal source for which no jurisdiction is recorded.
- [x] ISC-282: Search has a "Legal text" filter that keeps only definitions from a legal source, combines with the other filters and shows in the URL.
- [x] ISC-283: Anti: a source not marked `legal` shows no legal badge whatever body it sits under; nothing is inferred from the body or its jurisdiction.
- [x] ISC-284: The Technical Report's bibliography is grouped under one heading per top-level body, in name order, when the group's bodies carry ids; a group without them keeps the flat list.
- [x] ISC-285: `/bibliography` shows each source's place in the hierarchy, top level first, and "legal text" with the jurisdiction on a legal source.
- [x] ISC-286: `/caits` has one row per top-level body, counting every entry at or below it, linked to that body's filter; the rows, new entries and unrecorded ones add up to the default view.
- [x] ISC-287: `/howto/filters` says the body filter works at any level and explains the legal-text tag, in words that pass no judgment on any law or jurisdiction.
- [x] ISC-288: `/search`, `/bibliography` and a term page with a legal source have no sideways scroll at 1440 and 390.
- [x] ISC-289: On `/search` the A.5 and In use filters are each a row of three buttons (any, yes, no) and Legal text is a checkbox; none of the three is a dropdown, and each group has a name a screen reader announces.
- [x] ISC-290: The three controls keep the URL parameters they had (`a5=yes|no`, `use=used|unused`, `legal=yes`); a change patches the URL, and a URL carrying one shows that choice selected.
- [x] ISC-292: In the committed FG-TIDA data ITU-T is a top-level body with its study groups and focus groups directly below it and no ITU level above; IEEE, Academic, Industry and open-source projects, and Dictionaries and reference works have no bodies below them, and every source still names a listed body.
- [x] ISC-291: At 1440 the three controls sit on one line under the dropdowns; at 390 `/search` has no sideways scroll.

### F21 · Links survive mail clients, and a wrong address is not a dead end (Siefollah, 2026-12-10)
Why: A person who clicks the sign-in link in an email reaches the sign-in form, even when their mail app glued the sentence's full stop onto the link, and anyone who lands on a page that does not exist can still find their way to the site.
Reach: https://terms.sfractal.com/signin. → the sign-in form ; any unknown path → a page linking home and sign-in

- [x] ISC-293: A GET or HEAD for a path that ends in punctuation a mail client may take into a link (`.` `,` `;` `:` `!` `?` `)` `]` `'` and the encoded `"` `>` `)` `]`) answers 301 to the same path without it, query string kept; `/signin.` then shows the sign-in form.
- [x] ISC-294: Anti: that redirect never leaves the site: it is sent only when the stripped path is made of plain segments (letters, digits, `-` `_` `~`, and `.` not at a segment's start), so `//host.` or `/\host.` gets no redirect; a POST is never redirected.
- [x] ISC-295: An unknown page answers 404 with a page that says the page was not found and links the home page and `/signin`, never a bare "Not Found".
- [x] ISC-296: On the live site, `https://terms.sfractal.com/signin.` ends on the sign-in form with its email field, in a real browser.

### F22 · Pointers to translations, stage 1: the data model (Siefollah, 2026-12-11)
Why: A reader who works in French, Spanish, Arabic, Chinese or Russian can find the existing translation of a definition's source, while the Technical Report stays English and never grows with translations (Duncan: translating the TR would become recursive). Translations come only from existing ITU translations or from contributions, never from AI.
Reach: a term file's entry carries `translations:`; `mix terms.validate` checks it; no page shows it yet (stage 2).

- [x] ISC-297: An entry may carry an optional `translations` list; each item has `lang` (one of ar, es, fr, ru, zh; English is the entry itself), `link` (where that language's version of the source is), `source` (the bibliography key of the translated source, or the contribution number that brought the translation) and an optional `label` (the term in that language). An entry without the list stays valid.
- [x] ISC-298: `mix terms.validate` fails on a translation whose lang is not one of the five, whose link is not an https URL, whose source is neither a bibliography key nor a contribution number, whose label is longer than one line of 200 characters, or which has any other field (so no translated definition text can be stored); it also fails on the same lang twice on one entry and on `translations` that is not a list.
- [x] ISC-299: A term file with translations round-trips byte for byte through the writer, the list sitting last in each entry with its fields in the order lang, label, link, source.
- [x] ISC-300: Anti: the Technical Report and the Technical Specification output are byte-identical with and without translations on an entry; no label, link or source from a translation reaches either.

- [x] ISC-306: The field is named `multilingual`, not `translations` (Duncan, 2026-12-11: "We probably shouldn't use translation due to implications. multi-lingual is better term"); the validator, the writer, the how-to (`/howto/multilingual`) and What's new use the new name, and the validator refuses an entry that still carries `translations`, saying it is now `multilingual`.
- [x] ISC-307: Stage 2: a term page shows, under each definition that has them, its other-language versions, each as the language's name, the label when there is one, a link to where that version can be read, and its source; a definition without them shows nothing extra.
- [x] ISC-308: A term page with other-language versions has no sideways scroll at 1440 and 390.
- [x] ISC-315: An other-language version may carry an optional `contributor` (who brought it, one line of at most 200 characters), written last after `source`; the validator refuses one that is empty, multi-line or longer (Duncan, 2026-12-11: "add it").
- [x] ISC-316: A term page shows the contributor of an other-language version beside its source when there is one, and nothing extra when there is none.
- [x] ISC-317: `/howto/multilingual` names the `contributor` field and shows it in its example.

### F23 · What's new on the home page, stage 1 (issue 22)
Why: A participant opening the site sees what changed lately, which request it answered, and where to read how to use it, without asking the maintainer.
Reach: http://127.0.0.1:4000/ → section "What's new"

- [x] ISC-301: The home page has a "What's new" section, read from `data/whatsnew.yaml`, newest release first; each line shows the version, the date, the GitHub issue number linked to that issue when there is one, a few-word summary, and a link to the how-to page when there is one.
- [x] ISC-302: Anti: no line on What's new names a person; credit is by issue number only (Duncan, 2026-12-11: "don't credit people just issue #").
- [x] ISC-303: Every how-to named in `data/whatsnew.yaml` is a page in the how-to list, every issue is a positive whole number, and the versions are in strictly descending order (a malformed file fails the build's tests).
- [x] ISC-304: `/howto/translations` explains the translation pointers: each field, that a translation comes from an existing ITU translation or a contribution, that languages beyond the five can be added when one comes in, and no sentence saying where a translation never comes from (Duncan, 2026-12-11: "too strong - delete"), that one is added by pull request for now, and that none appears in the TR or TS.
- [x] ISC-309: What's new has one line per issue, so a release that delivered several issues, or part of one, has several lines under its version; versions never go up down the list.
- [x] ISC-310: What's new goes back to v0.14.2, built from the issue list and not from tags or commits (Duncan, 2026-12-11): the v0.14.3 lines name issues 4, 6, 7, 10, 11, 12 and 13 (each marked "part" where only part shipped), the sign-in link fix and the security fixes.
- [x] ISC-319: Every release has a What's new line (issue 22): the build's tests fail when the version in `mix.exs`, or any `v*` tag from v0.14.2 on that the checkout holds, has no line in `data/whatsnew.yaml`, and `mix release.tag` refuses to tag a version that has none.
- [x] ISC-318: A What's new line that reports approval names the ladder step: "maintainer-approved" (or "WG0-approved", "FG-approved"), never a bare "approved" (Duncan, 2026-12-11); a bare one fails the build's tests.
- [x] ISC-305: `/` and `/howto/translations` have no sideways scroll at 1440 and 390.

### F24 · Abbreviation on the proposal form (issue 28)
- [x] ISC-311: The proposal form has an optional Abbreviation field; a proposal with one writes `abbreviation:` on the term (a new term, or an existing term that has none), and the pull request body names it.
- [x] ISC-312: An abbreviation is refused, with its reason and nothing opened, when it is longer than 40 characters, spans more than one line, or differs from the abbreviation the existing term already has; the same abbreviation as the term already has is accepted and changes nothing.
- [x] ISC-313: The how-to for proposing terms says what the Abbreviation field is for.
- [x] ISC-314: A proposal's pull request body carries the definition text as typed, its source (`new`, or the bibliography key with the clause when there is one) and the note when there is one, after the marker line, so a reviewer reads the definition without opening the file (Duncan, 2026-12-11).

### F25 · One proposal, one pull request (Siefollah, 2026-12-13: one submit of "consent verification" opened #40 to #43)
- [x] ISC-324: The same editor sending the same proposal (term, text, source, clause, abbreviation, note) again within an hour opens no second pull request: a repeat that arrives while the first is still being sent waits for it, and a repeat after it is sent shows the first one's link. Probe: a test sends one proposal twice, including two at once, and the fake `gh` sees one `pr create`.
- [x] ISC-325: A proposal whose sending failed can be sent again at once: the failure releases the guard. A different proposal, or the same one from another editor, is never held back by it.
- [x] ISC-326: The proposal form's button is disabled and reads "Sending…" from the first submit, so a second click sends nothing.

### F11 · CAITS page (phase 4; plan F6)
Why: A reader sees, from the data itself, which standards bodies and which FG-TIDA work products the record already spans, which is the terminology part a Collaboration on AI Trust Standards would need.
Reach: http://127.0.0.1:4000/caits → heading "CAITS: the Collaboration on AI Trust Standards"

- [x] ISC-145: `/caits` says CAITS, the Collaboration on AI Trust Standards, is a proposed work item that does not exist yet and has not been approved, and that this page is published ahead of that approval (Duncan, 2026-12-04: "implement on site and generate the webpage without approval"). It claims nothing about CAITS beyond what About and `/about/cits` already say.
- [x] ISC-146: `/caits` lists every top-level body the entries' sources sit at or below (ISC-286), each with its number of entries in the default view and a link to `/search?body=<body>`, plus the number of `[new]` entries and of entries whose source records no publisher; the counts add up to every entry in the default view, and they are computed from the data on each request.
- [x] ISC-147: `/caits` lists every scanned FG-TIDA work product with the number of terms it uses, each linking to `/search?used_in=<id>`.
- [x] ISC-148: `/caits` is linked from the home page's feature list, from About's "wider picture" section and from `/about/cits`; it links to `/about/cits` and to the CITS site.
- [x] ISC-149: At 1440 and 390 px `/caits` has no sideways scroll and the header title is not clipped.

### F12 · Sign-in for editors by emailed code (phase 4, local; plan F3)
Why: Only people on a hand-kept list can propose or approve changes, and nobody needs a new account to do it.
Reach: http://127.0.0.1:4000/signin → heading "Sign in to propose changes" ; /dev/mailbox → the code email (dev only)

- [x] ISC-150: The editor list is a YAML file outside the repository, at the path in `FGTIDA_EDITORS_FILE` (default `~/.config/fgtida-terminology/editors.yaml`), each entry a name, email, organization and role (`maintainer` or `proposer`), kept by hand (Duncan, 2026-12-04). With no file, nobody can sign in and reading is unaffected. Anti: no editor address is in any tracked file.
- [x] ISC-151: `/signin` takes an email address; for an address on the list (matched without regard to case) it emails a 6-digit code valid for 10 minutes. The page says the same thing whether or not the address is on the list.
- [x] ISC-152: The right code signs the editor in, and the header then shows their name and a Sign out button; a wrong, reused or expired code fails with one message, and after 5 wrong codes that address is locked for 15 minutes.
- [x] ISC-153: Anti: a code is kept only as a hash in memory, is single use, and never appears in a log line or a page other than the email.
- [x] ISC-154: Sign out ends the session; a session carries only the editor's email and its own validity data (sign-in and last-use times, run id, sign-out generation), never their name or role, so a change to the list takes effect at the next request.
- [x] ISC-155: In dev and test, mail goes to the local mailbox (`/dev/mailbox` in dev), so running the site locally sends nothing; production mail settings come from runtime environment variables, never from the repository.
- [x] ISC-156: `/howto/access` says sign-in is by an emailed code to a hand-kept list, who is on it for now (the site's maintainer only), that FG-TIDA management is added once the site is public and the whole list later, and still carries the proposed-method notice.
- [x] ISC-157: At 1440 and 390 px `/signin` has no sideways scroll and the header title is not clipped, signed in or out.

### F13 · Proposing terms on the site, as pull requests (phase 4, local; plan F2)
Why: A signed-in editor proposes a definition in a form, and it arrives where maintainers already review everything, as a pull request, with the contributor recorded in the data.
Reach: http://127.0.0.1:4000/propose → heading "Propose a definition" (signed in)

- [x] ISC-158: The `fgtida` ladder is contributed → maintainer-approved → wg0 → fg (ISC-48 updated with it).
- [x] ISC-159: `/propose` is for signed-in editors only (anyone else goes to `/signin`); its form takes the term (an existing term or a new one), the definition text, the source (`new` or a bibliography key from a list), an optional clause and an optional note.
- [x] ISC-160: A proposal becomes one new entry with status `contributed`, attributed to the signed-in editor's name and organization from the editor list, dated today, with a status history naming the site proposal. Anti: every other line of the term file is unchanged, because the writer re-encodes every committed term file byte for byte.
- [x] ISC-161: A proposal that would not validate (empty text, an unknown source key, text over 5000 characters, a term name with no letters) is refused with the reason and opens nothing.
- [x] ISC-162: A valid proposal opens one pull request against `main` on its own branch, labelled `site-proposal`, whose body names the contributor and organization and lists the new entry ids; the site shows the link. GitHub is called through `gh` with argument lists only.
- [x] ISC-163: `mix terms.approve_merged` moves each entry listed in a merged `site-proposal` pull request from contributed to maintainer-approved, with a status-history entry dated the merge day naming the pull request; it touches no other entry, a second run changes nothing, and closed-unmerged pull requests are left alone.
- [x] ISC-164: `/howto/proposing-terms` describes the process as built (the site and GitHub routes, maintainer-approved on merge, `mix terms.approve_merged`), keeps the proposed-method notice, and says WG0 is asked to agree once it works (Duncan, 2026-12-04).
- [x] ISC-165: At 1440 and 390 px `/propose`, signed in, has no sideways scroll and the header title is not clipped; the probe fails if the page lands anywhere but `/propose`.
- [x] ISC-175: `CONTRIBUTING.md` has three kinds (Duncan, 2026-12-04): 1 FG-TIDA/WG work in general (the participation/IPR text, saying terminology does not go this way), 2 the site and tools (issues and pull requests here), 3 terms, with 3b the website (preferred: sign in to the FG-TIDA Terminology website with your email address and a one-time code, linked to the proposing how-to) and 3a a hand-made pull request on `data/fgtida/terms/` that must be kept consistent with the other YAML files by hand. The README keeps only a short Contributing section linking to it.
- [x] ISC-176: README (the repo's home page) opens with the FG-TIDA logo, a one-line pitch and the status, then two screenshots of the site, a Features list (every term and candidate definition, search and filters, term pages, bibliography, usage, proposing, TR and TS output, SBOM/AIBOM), links to every how-to page (their GitHub source until the site is public), a status and roadmap, and short sections each linking to CONTRIBUTING.md, CODE_OF_CONDUCT.md, BUILDING.md, SECURITY.md and LICENSE; every relative link resolves to a tracked file.
- [x] ISC-177: `CODE_OF_CONDUCT.md` is the Contributor Covenant 2.1 text, unchanged except the contact method: a private report to the maintainer (@sparrell) through the repository's private reporting, which is switched on.
- [x] ISC-178: `BUILDING.md` holds the commands, requirements, data layout and security checks that used to be in the README.
- [x] ISC-179: Issue templates (site or tools; term question pointing to the website route) and a pull-request template exist; repository topics are set; GitHub's community profile reports no missing item it checks.
- [ ] ISC-180: Open until the site moves to FG-TIDA: the conduct contact changes from Duncan to the FG-TIDA chairs, editors and maintainers (Duncan, 2026-12-04), tracked as a GitHub issue labelled `handover`.

### F14 · Technical Specification (TS) output, the glossary (phase 4, local; plan F7)
Why: Beside the TR, which collects every candidate definition, FG-TIDA needs the glossary it adopts for its own use: only what WG0 has approved, in the FG-TIDA spec-template layout with the ITU TS clauses of FGEAI's TS-Term-glossary (018).
Reach: `mix terms.spec` → `output/fgtida/ts/`; http://127.0.0.1:4000/howto/tr-and-ts

- [x] ISC-166: `/howto/tr-and-ts` explains the difference: the TR holds every candidate definition from anywhere; the TS holds only definitions at wg0 or fg ("approved" means wg0, Duncan 2026-12-04), keeps several approved definitions of one term with a flag, and lists the required terms as TBD until one is approved; it names `mix terms.spec`. Its comparison table fits a 390 px screen without sideways scrolling, using short TR/TS column headings there.
- [x] ISC-167: The TS includes only `definition` entries at status wg0 or fg; contributed and maintainer-approved entries never appear.
- [x] ISC-168: The TS is a spec-template `src/doc` set: `index.rst` front matter (title, Abstract, History, Authors without contact column, Keywords, a Note that it is informative, a numbered toctree) and chapters in order Scope, References, Abbreviations and acronyms, Definitions (4.1 terms defined elsewhere, 4.2 terms defined here, entries numbered 4.1.n and 4.2.n), Bibliography.
- [x] ISC-169: Every slug in group.yaml `ts.required_terms` appears in clause 4; one with no approved definition reads "TBD."; a required slug with no term file is an error.
- [x] ISC-170: A term with several approved definitions lists each one, followed by an editor's note saying the FG has not yet chosen between them (Duncan, 2026-12-04).
- [x] ISC-171: Clause 3 lists the abbreviation of each term in the TS and no other.
- [x] ISC-172: The bibliography lists exactly the keys the TS entries cite, in ITU order.
- [x] ISC-173: `mix terms.spec` writes the set to `output/fgtida/ts/` and, with `--format docx,pdf`, `ts.docx` and `ts.pdf`; with no approved definitions it still writes the TS (required terms TBD) and says 0 approved.
- [x] ISC-174: No email address appears in any TS output file.

### F15 · Home page in the FG-TIDA website's look and wording (phase 5)
Why: The terminology site should read as part of FG-TIDA's own web presence, so a visitor coming from the Focus Group's site recognises it at once.
Reach: https://terms.sfractal.com/ → a hero in FG-TIDA's blue-to-yellow, then the feature cards
Reference: https://tida.community (named by Duncan, 2026-12-06), as captured that day at 1440 and 390 px.

- [x] ISC-205: `/` opens with a full-width hero: an upper-case eyebrow line, an `h1` that names trust and identity for humans and agentic AI, one or two sentences on what the site is, and two buttons, the first to `/search` and the second to `/propose`.
- [x] ISC-322: The hero eyebrow reads "Focus Group on Trust and Identity for Humans and Agentic AI (FG-TIDA) WG0 UCTO Terminology", and the Focus Group name with "(FG-TIDA)" links to https://tida.community/ (issue 29, Duncan 2026-12-11; WG0 was renamed UCTO at the Paris meeting). The link is underlined and has a visible focus ring on the hero.
- [x] ISC-323: With the longer eyebrow, `/` has no sideways scroll and no clipped hero text at 1440 and 390.
- [x] ISC-206: The site's colours are the FG-TIDA website's: primary `#0F5082`, secondary `#F7CB15` and ITU blue `#009cd5` are set in `assets/css/app.css`, and the hero background runs from the blue to the yellow.
- [x] ISC-207: Below the feature cards `/` has a dark-blue band with one statement about common words, and a link to `https://tida.community` named as FG-TIDA's own website.
- [x] ISC-208: Anti: the home page does not present itself as the Focus Group's or ITU's official website, and repeats none of tida.community's news, press or supporter content.
- [x] ISC-209: At 1440 and 390 px the new home page has no sideways scroll, the hero text is not clipped, and both hero buttons are fully visible.
- [x] ISC-210: Seen beside tida.community at 1440 and 390 px, the home page reads as the same family: gradient hero with white text, yellow main button, eyebrow lines, a headed section with a short blue rule, and a dark-blue statement band.
- [x] ISC-211: The README opens with the same line as the home page hero, so GitHub and the site say the same thing.
- [x] ISC-222: The home page says who runs the site: a working prototype run by a WG0 participant, and it makes no statement about being official or not (Duncan, 2026-12-06: leave the first sentence, "take out 'It is not an official ITU website.'") (acceptance finding, 2026-12-06: the site looks like FG-TIDA's own and nowhere said whose it is; Duncan: "yes to fix 'who runs'").
- [x] ISC-223: The README's status line says the site is public as a preview and gives its address; it no longer says "not public yet" (Duncan, 2026-12-06).

### F5 · Public site and web editing (phase 5, on Duncan's word)
Why: The group edits its own record, through a door that is safe on the open internet.

- [x] ISC-47: Before phase 5 ships, `docs/threat-model.md` holds a STRIDE model of the editor flow.
- [x] ISC-56: Before phase 5 ships, the OWASP ASVS checks pass (L1 for reading, L2 for editing), each requirement marked in `docs/asvs.md` with its evidence (written by `scripts/asvs-report.ts`, which refuses an unmarked requirement), and no requirement left planned.
- [x] ISC-183: Anti: a proposer cannot get another entry approved: the pull request body puts the entries marker before any text the proposer typed, and `mix terms.approve_merged` approves an entry only from a merged pull request that changed that entry's own term file (threat model T1).
- [x] ISC-184: Each further sign-in lockout within 24 hours of the last one is four times longer (15 min, 1 h, 4 h, capped at 24 h); a day with no lockout starts again at 15 minutes (threat model S1).
- [x] ISC-185: A sign-in lasts at most 12 hours, enforced by the app from the session's sign-in time and by the cookie's max age, and the session cookie is encrypted so the address cannot be read from it (threat model S2, I1).
- [x] ISC-186: Sign-in successes, failures and lockouts are logged by editor name, never by address or code (threat model R2).
- [x] ISC-187: In production the session cookie is `Secure` and named with the `__Host-` prefix (ASVS V3.3.1, V3.3.3).
- [x] ISC-188: A sign-in code works only in the browser that asked for it: a random value in that browser's session is part of the code's hash (ASVS V6.6.2).
- [x] ISC-189: A session ends after 2 hours idle; signing out ends every copy of that editor's session cookie; a restart of the app ends every session (ASVS V7.3.1, V7.4.1).
- [x] ISC-190: Responses to a signed-in editor and the sign-in pages carry `Cache-Control: no-store`; public pages do not (ASVS V14.2.2, V14.3.2).
- [x] ISC-191: A refused request for an editors-only page is logged (ASVS V16.3.2).
- [x] ISC-192: A proposal that fails after its branch was made deletes that branch, so a failure leaves nothing on GitHub (ASVS V2.3.3).
- [x] ISC-193: Every response, static files and the BOM downloads included, carries `nosniff`, a referrer policy and the strict CSP with `frame-ancestors 'none'` (ASVS V3.4.4–3.4.6).
- [x] ISC-194: The production mailer checks the mail server's certificate and host name (ASVS V12.3.2).
- [x] ISC-195: Signing out sends `Clear-Site-Data: "cache", "cookies", "storage"` (ASVS V14.3.1).
- [x] ISC-196: A sign-in code that could not be mailed is logged by editor name, never with the code (ASVS V16.3.4).
- [x] ISC-197: Log times are UTC (ASVS V16.2.2).
- [x] ISC-198: Each client IP may send at most 10 sign-in posts (`POST /signin`, `POST /signin/code`) in 10 minutes; the next gets 429 with `Retry-After` and is logged with the IP, never the address (threat model D1, ASVS V2.4.1, V6.3.1).
- [x] ISC-199: Each signed-in editor may send at most 10 proposals in an hour, and each client IP at most 20; the next gets 429 with `Retry-After`, opens no pull request, and is logged by editor name (threat model D2, ASVS V2.4.1).
- [x] ISC-200: In production the client IP comes only from Fly's `Fly-Client-IP` header (never `X-Forwarded-For`); a header that is not an IP address is ignored; the IP is in every request log line (ASVS V4.1.3, V15.3.4, V16.2.1).
- [x] ISC-201: A request refused for a missing or wrong CSRF token is logged with its path and client IP, and still gets 403 (ASVS V16.3.3).
- [x] ISC-202: The production image is built by `Dockerfile` from the release; `.dockerignore` keeps out `.git`, `deps`, `_build`, `tmp`, `output` and crash dumps, and the built image holds no `.git` directory (ASVS V13.4.1).
- [x] ISC-203: `fly.toml` runs exactly one machine that never stops for idle (threat model E3), serves HTTPS only on `terms.sfractal.com`, and holds no secret; `docs/deploy.md` lists every secret by name with what it does (ASVS V13.3.1, V13.3.2).
- [x] ISC-204: In production the editor list can come from the `FGTIDA_EDITORS_YAML` secret, so no personal data is in the image or the repository; a malformed value is refused at start, not at the first sign-in.
- [x] ISC-212: In production the site reaches GitHub over HTTPS as a GitHub App: it signs a short-lived JWT (RS256) with the app's private key and exchanges it for an installation token. No `gh` command and no personal token is used (threat model E1, ASVS V13.2.2).
- [x] ISC-213: The installation token is asked for the proposal repository only, with contents write and pull-requests write only, by naming both in the token request.
- [x] ISC-214: The app id and private key come only from the `GITHUB_APP_ID` and `GITHUB_APP_PRIVATE_KEY` secrets. With neither set, reading and searching work and a proposal is refused with a plain message; a key that is set but unreadable is refused at start.
- [x] ISC-215: Anti: the private key, the JWT and the installation token never appear in a log line or in any message shown to an editor.
- [x] ISC-216: Every call to GitHub checks its certificate and host name.
- [x] ISC-217: A proposal made through the app opens the same pull request as ISC-162 (own branch, `site-proposal` label, the marker first in the body) and a failure still deletes the branch (ISC-192).
- [x] ISC-218: Development and the tests need no app secret: locally the site still opens pull requests through `gh`.
- [x] ISC-219: A sign-in code that was mailed logs one line naming the editor, never the code or the address (miss, 2026-12-06: only a failed send was logged, so a delivered code could not be confirmed from the logs).
- [x] ISC-220: `docs/deploy.md`, the threat model (E1) and `docs/asvs.md` (V13.2.2, V13.3.2) say what is built, and `/howto/proposing-terms` says the pull request is opened by the site's GitHub App.
- [x] ISC-221: On the live site a signed-in editor's proposal opens a pull request on the repository, authored by the app.
- [x] ISC-224: `.github/workflows/deploy.yml` runs on a push to `main` and on nothing else: no `pull_request`, `pull_request_target`, `workflow_run`, `schedule` or `issue_comment` trigger, so code from a fork never runs beside the deploy token.
- [x] ISC-225: Every action the workflow uses is pinned to a full 40-character commit, never a tag or branch.
- [x] ISC-226: The workflow's token permissions are `contents: read` and nothing else, and `FLY_API_TOKEN` is read from the repository's secrets in the deploy job only; the test job never sees it.
- [x] ISC-227: The deploy job runs only after the test job passed in the same run; the test job runs the history scan and the whole test suite on the Elixir and Erlang versions the image uses, and installs the one outside program the suite calls (pandoc, a named version checked against its SHA-256 before it is installed).
- [x] ISC-228: Deploys never overlap: one concurrency group, and a running deploy is never cancelled part-way.
- [x] ISC-229: `docs/deploy.md` says what the workflow does, how its Fly token is made (one app, deploy only) and that a deploy signs every editor out; the threat model names the deploy token and the workflow.
- [x] ISC-231: The live domain refuses SSL 3.0, TLS 1.0 and TLS 1.1 and accepts TLS 1.2 or 1.3 (ASVS V12.1.1), shown by `scripts/tls-probe.ts`, which sends its own ClientHello so it can offer versions a current OpenSSL cannot.
- [x] ISC-232: Every cipher suite the live domain accepts has forward secrecy and an AEAD cipher (ASVS V12.1.2): no CBC, RC4, 3DES, NULL, EXPORT, anonymous or plain-RSA suite out of the 49 old and new suites the probe offers; and the probe fails on a host known to accept TLS 1.0, so a pass means something.
- [x] ISC-233: The live domain sends HSTS with a one-year max age, redirects plain HTTP with a 301, refuses a WebSocket from another origin with a 403 while accepting its own, and marks the session cookie `__Host-`, `Secure`, `HttpOnly`, `SameSite=Lax` (the live half of ASVS V3.4.1, V4.4.2, V12.2.1).
- [x] ISC-234: `docs/asvs.md` has no requirement left planned, and a test fails if one comes back.
- [x] ISC-230: On the public repository a push to `main` deploys by itself: the workflow run ends green and the live machine runs the new image, with no `fly deploy` typed by anyone.
- [x] ISC-235: `fly.toml` sets the deploy strategy to `bluegreen` (issue 4): a deploy moves traffic to a machine on the new release only after its health check passes.
- [x] ISC-236: `fly.toml` has an HTTP health check, which a blue-green deploy needs.
- [x] ISC-237: `fly.toml` has no volume (`[mounts]`), which a blue-green deploy cannot use.
- [x] ISC-238: `docs/deploy.md` says a deploy runs two machines for a short time.
- [x] ISC-239: `docs/deploy.md` says a sign-in code sent just before the switch has to be asked for again.
- [x] ISC-240: Threat model E3 names the two-machine overlap during a deploy as accepted, with the reason.
- [x] ISC-241: On the live site a deploy fails no request: `scripts/deploy-gap.ts`, asking for `/about` twice a second through a whole deploy, gets 200 every time.
- [x] ISC-242: After a blue-green deploy `fly status` shows one machine.
- [x] ISC-320: A release that fails its health check never takes traffic: Fly deletes the new machine and the old one keeps serving, with no failed request (issue 4).
- [x] ISC-321: An open LiveView page survives a deploy: its socket reconnects to the new machine without a page reload, and a search already typed and its results stay (issue 4).

## Test Strategy

| isc | type | check | threshold | tool | anchors_to | severity | tier |
|-----|------|-------|-----------|------|------------|----------|------|
| ISC-1 | bash | repo on main with commits | exit 0 | `test "$(git branch --show-current)" = main && git log --oneline \| head -1` | literal |  | liveness |
| ISC-2 | bash | MIT license present | match | `rg -q 'MIT License' LICENSE` | literal |  | liveness |
| ISC-3 | bash | IPR note in README | match | `rg -q 'participation, conduct, and IPR rules' README.md` | literal |  | liveness |
| ISC-4 | bash | security policy present | file exists | `test -s SECURITY.md` | literal |  | liveness |
| ISC-5 | bash | hex audit clean | exit 0 | `mix hex.audit` | literal |  | integrity |
| ISC-6 | bash | mix_audit clean | exit 0 | `mix deps.audit` | literal |  | integrity |
| ISC-7 | bash | sobelow clean at medium | exit 0 | `mix sobelow --exit medium` | literal |  | integrity |
| ISC-8 | bash | no secrets or private data in history | 0 hits | `bun scripts/scan-history.ts` | derived: public-safe |  | integrity |
| ISC-9 | bash | no python or npm lockfile tracked | 0 files | `test -z "$(git ls-files '*.py' 'package-lock.json')"` | literal |  | liveness |
| ISC-10 | bash | SBOM generated | file exists | `mix test --only isc:10` | literal |  | build |
| ISC-11 | bash | tr_editor empty in group configs | pass | `mix test --only isc:11` | literal |  | liveness |
| ISC-12 | bash | group config names its settings | pass | `mix test --only isc:12` | literal |  | liveness |
| ISC-48 | bash | fgtida ladder values | pass | `mix test --only isc:48` | literal |  | liveness |
| ISC-13 | bash | term file shape | pass | `mix test --only isc:13` | literal |  | liveness |
| ISC-57 | bash | entry kind field | pass | `mix test --only isc:57` | literal |  | liveness |
| ISC-14 | bash | definition ids unique | pass | `mix test --only isc:14` | literal |  | liveness |
| ISC-15 | bash | text and note fields separate | pass | `mix test --only isc:15` | literal |  | liveness |
| ISC-16 | bash | origin new or bib key | pass | `mix test --only isc:16` | literal |  | liveness |
| ISC-17 | bash | status on ladder | pass | `mix test --only isc:17` | literal |  | liveness |
| ISC-18 | bash | contributed has attribution | pass | `mix test --only isc:18` | literal |  | liveness |
| ISC-19 | bash | status history entries complete | pass | `mix test --only isc:19` | literal |  | liveness |
| ISC-20 | bash | bibliography entry shape | pass | `mix test --only isc:20` | literal |  | liveness |
| ISC-21 | bash | validator rejects duplicate id | non-zero exit | `mix test --only isc:21` | literal |  | liveness |
| ISC-22 | bash | validator rejects unknown bib key | non-zero exit | `mix test --only isc:22` | literal |  | liveness |
| ISC-23 | bash | validator rejects dangling see | non-zero exit | `mix test --only isc:23` | literal |  | liveness |
| ISC-24 | bash | validator rejects off-ladder status | non-zero exit | `mix test --only isc:24` | literal |  | liveness |
| ISC-25 | bash | validator rejects missing attribution | non-zero exit | `mix test --only isc:25` | literal |  | liveness |
| ISC-26 | bash | malformed YAML reported not crashed | file and line, no stacktrace | `mix test --only isc:26` | derived: fail-loud |  | liveness |
| ISC-27 | bash | no atoms created from input | atom count unchanged | `mix test --only isc:27` | literal |  | liveness |
| ISC-28 | bash | committed data validates | exit 0 | `mix terms.validate` | literal |  | liveness |
| ISC-29 | bash | importer takes source path argument | pass | `mix test --only isc:29` | literal |  | liveness |
| ISC-30 | bash | per-contribution counts match RST | 13/6/89/22 | `mix test --only isc:30` | literal |  | integrity |
| ISC-31 | bash | verbatim text matches RST | 0 mismatches | `mix test --only isc:31` | derived: verbatim |  | integrity |
| ISC-32 | bash | status contributed on every import | 130 of 130 | `mix test --only isc:32` | literal |  | integrity |
| ISC-49 | bash | attribution on every import | 130 of 130 | `mix test --only isc:49` | derived: attribution |  | integrity |
| ISC-33 | bash | b-keys carry their citations | all keys resolved | `mix test --only isc:33` | literal |  | integrity |
| ISC-34 | bash | inline citations keyed | all keyed | `mix test --only isc:34` | literal |  | integrity |
| ISC-50 | bash | inline citation text kept | all kept | `mix test --only isc:50` | literal |  | integrity |
| ISC-35 | bash | DRAFT marks kept | all drafts | `mix test --only isc:35` | literal |  | integrity |
| ISC-51 | bash | draft sources flagged | all drafts | `mix test --only isc:51` | literal |  | integrity |
| ISC-36 | bash | repeated terms merged | pass | `mix test --only isc:36` | literal |  | integrity |
| ISC-52 | bash | identical definitions keep both attributions | pass | `mix test --only isc:52` | derived: attribution |  | integrity |
| ISC-37 | bash | unparsed lines reported and fail | non-zero with list | `mix test --only isc:37` | derived: fail-loud |  | liveness |
| ISC-38 | bash | attribution pair count | 130 | `mix test --only isc:38` | derived: attribution |  | integrity |
| ISC-39 | bash | import idempotent | empty diff | `bash scripts/import-idempotent.sh` | literal |  | integrity |
| ISC-58 | bash | related provisions kind | 8 provisions | `mix test --only isc:58` | literal |  | integrity |
| ISC-59 | bash | no-definition entries kind | all undefined | `mix test --only isc:59` | literal |  | integrity |
| ISC-86 | bash | manifest entries all imported, per-contribution counts | 43/10/20/9/22/81 | `mix test --only isc:86` | literal |  | integrity |
| ISC-87 | bash | manifest entries keep their own authors | pass | `mix test --only isc:87` | derived: attribution |  | integrity |
| ISC-88 | bash | malformed manifest fails loud; valid one gets stable ids | pass | `mix test --only isc:88` | derived: fail-loud |  | liveness |
| ISC-89 | bash | manifest text verbatim in source contribution | 0 misses | `TERMS_MANIFEST_SOURCE=../datatracker/wg0 mix test --only isc:89` | derived: verbatim |  | integrity |
| ISC-90 | bash | RST hyperlinks http(s) only; :ref: as text | pass | `mix test --only isc:90` | derived: input-safety |  | liveness |
| ISC-91 | bash | link-only provision needs a citation | pass | `mix test --only isc:91` | literal |  | liveness |
| ISC-40 | screenshot | trust search shows all definitions | all visible at both widths | Interceptor at 127.0.0.1:4000 (VerifyViewport 1440, 390) | literal |  | build |
| ISC-40 | bash | every visible trust entry rendered with labels | pass | `mix test --only isc:40` | literal |  | liveness |
| ISC-41 | bash | cross-link longest match no self-link | pass | `mix test --only isc:41` | literal |  | liveness |
| ISC-42 | bash | script tag escaped | rendered as text | `mix test --only isc:42` | literal |  | liveness |
| ISC-43 | bash | localhost bind | 127.0.0.1 only | `mix test --only isc:43` | literal |  | liveness |
| ISC-53 | bash | CSP header strict | no unsafe-inline | `mix test --only isc:53` | literal |  | liveness |
| ISC-44 | bash | harness full pass | exit 0 | `bun scripts/harness-pass.ts` | derived: harness |  | build |
| ISC-60 | bash | filters combine and live in the URL | pass | `mix test --only isc:60` | literal |  | liveness |
| ISC-61 | bash | term page labels and collapsed hidden entries | pass | `mix test --only isc:61` | literal |  | liveness |
| ISC-62 | bash | b-refs and origin badges reach bibliography anchors | pass | `mix test --only isc:62` | literal |  | liveness |
| ISC-63 | bash | one definition, several, see override targets | pass | `mix test --only isc:63` | literal |  | liveness |
| ISC-64 | bash | query capped and literal | 200 chars, no regex | `mix test --only isc:64` | derived: input-safety |  | liveness |
| ISC-65 | bash | only http(s) URLs are links | no javascript: href | `mix test --only isc:65` | derived: input-safety |  | liveness |
| ISC-45 | bash | RST report chapters shape | pass | `mix test --only isc:45` | literal |  | integrity |
| ISC-54 | bash | no cover block or editor in report | 0 hits | `mix test --only isc:54` | literal |  | integrity |
| ISC-46 | eval | docx renders like ITU TR clause 3 | judge pass | rendered docx page images vs reference TR | derived: tr-style |  | build |
| ISC-55 | eval | pdf renders like ITU TR clause 3 | judge pass | rendered pdf page images vs reference TR | derived: tr-style |  | build |
| ISC-74 | bash | 3.1 elsewhere, 3.2 new, numbered and sorted | pass | `mix test --only isc:74` | literal |  | integrity |
| ISC-75 | bash | bibliography exact and in ITU order | pass | `mix test --only isc:75` | literal |  | integrity |
| ISC-76 | bash | status and kind selection | pass | `mix test --only isc:76` | literal |  | integrity |
| ISC-77 | bash | verbatim text and notes, missing citations flagged | pass | `mix test --only isc:77` | derived: verbatim |  | integrity |
| ISC-78 | bash | empty selection fails loud | non-zero exit | `mix test --only isc:78` | derived: fail-loud |  | liveness |
| ISC-79 | bash | generated RST parses cleanly | exit 0 | `mix test --only isc:79` | literal |  | build |
| ISC-80 | eval | CJK renders in docx and pdf | judge pass | Word-exported docx p3 and pdf p3 page images | derived: tr-style |  | build |
| ISC-81 | eval | bibliography keys never collide | judge pass | Word-exported docx and pdf bibliography pages | derived: tr-style |  | build |
| ISC-82 | eval | page numbers and note style | judge pass | page images of both outputs | derived: tr-style |  | build |
| ISC-83 | eval | quoted list labels kept | judge pass | 3.1.87 eIDAS page in both outputs | derived: verbatim |  | build |
| ISC-84 | bash | missing citations reported | pass | `mix test --only isc:84` | derived: fail-loud |  | liveness |
| ISC-85 | bash | same-term order matches bibliography order | pass | `mix test --only isc:85` | literal |  | integrity |
| ISC-47 | manual | STRIDE threat model written before phase 5 | file reviewed | review docs/threat-model.md before any public deploy | literal |  | build |
| ISC-183 | bash | no approval by hidden marker | pass | `mix test --only isc:183` | literal |  | integrity |
| ISC-184 | bash | lockout escalates | pass | `mix test --only isc:184` | literal |  | integrity |
| ISC-185 | bash | 12 h session, encrypted cookie | pass | `mix test --only isc:185` | literal |  | integrity |
| ISC-186 | bash | auth events logged without address or code | pass | `mix test --only isc:186` | literal |  | integrity |
| ISC-187 | bash | prod cookie Secure and __Host- | pass | `mix test --only isc:187` | literal |  | integrity |
| ISC-188 | bash | code bound to the asking browser | pass | `mix test --only isc:188` | literal |  | integrity |
| ISC-189 | bash | idle limit, sign-out and restart end sessions | pass | `mix test --only isc:189` | literal |  | integrity |
| ISC-190 | bash | no-store on signed-in and sign-in pages | pass | `mix test --only isc:190` | literal |  | integrity |
| ISC-191 | bash | refused access logged | pass | `mix test --only isc:191` | literal |  | integrity |
| ISC-192 | bash | failed proposal leaves no branch | pass | `mix test --only isc:192` | literal |  | integrity |
| ISC-193 | bash | security headers on every response | pass | `mix test --only isc:193` | literal |  | integrity |
| ISC-194 | bash | mailer verifies TLS | pass | `mix test --only isc:194` | literal |  | integrity |
| ISC-195 | bash | sign-out clears site data | pass | `mix test --only isc:195` | literal |  | integrity |
| ISC-196 | bash | failed code mail logged | pass | `mix test --only isc:196` | literal |  | integrity |
| ISC-197 | bash | UTC logs | pass | `mix test --only isc:197` | literal |  | integrity |
| ISC-198 | bash | per-IP sign-in limit | pass | `mix test --only isc:198` | literal |  | integrity |
| ISC-199 | bash | per-editor and per-IP proposal limit | pass | `mix test --only isc:199` | literal |  | integrity |
| ISC-200 | bash | client IP from Fly-Client-IP only, in logs | pass | `mix test --only isc:200` | literal |  | integrity |
| ISC-201 | bash | CSRF refusals logged | pass | `mix test --only isc:201` | literal |  | integrity |
| ISC-202 | bash | image builds and holds no .git | pass | `docker build -t fgtida-terms . && docker run --rm --entrypoint sh fgtida-terms -c "test ! -e /app/.git"` | literal |  | build |
| ISC-203 | bash | one machine, no secrets in fly.toml, secrets documented | pass | `mix test --only isc:203` | literal |  | integrity |
| ISC-204 | bash | editor list from secret, malformed refused at start | pass | `mix test --only isc:204` | literal |  | integrity |
| ISC-212 | bash | GitHub App JWT and installation token, no gh in production | pass | `mix test --only isc:212` | literal |  | integrity |
| ISC-213 | bash | token scoped to one repository and two permissions | pass | `mix test --only isc:213` | literal |  | integrity |
| ISC-214 | bash | app secrets optional for reading, malformed key refused at start | pass | `mix test --only isc:214` | literal |  | integrity |
| ISC-215 | bash | no key, JWT or token in logs or messages | pass | `mix test --only isc:215` | literal |  | integrity |
| ISC-216 | bash | GitHub calls verify certificate and host | pass | `mix test --only isc:216` | literal |  | integrity |
| ISC-217 | bash | app path opens the same pull request, cleans up on failure | pass | `mix test --only isc:217` | literal |  | integrity |
| ISC-218 | bash | dev and test work with no app secret | pass | `mix test --only isc:218` | literal |  | liveness |
| ISC-219 | bash | mailed sign-in code logged by editor name | pass | `mix test --only isc:219` | literal |  | integrity |
| ISC-220 | bash | docs and how-to describe the app | pass | `mix test --only isc:220` | literal |  | integrity |
| ISC-221 | manual | live proposal opens a pull request authored by the app | pull request seen | sign in on the live site, propose a test definition, read the pull request with `gh pr view`, then close it | literal |  | build |
| ISC-205 | bash | hero with eyebrow, h1, lede and two buttons | pass | `mix test --only isc:205` | literal |  | liveness |
| ISC-206 | bash | FG-TIDA colours in app.css, gradient hero | pass | `mix test --only isc:206` | literal |  | integrity |
| ISC-207 | bash | statement band and link to tida.community | pass | `mix test --only isc:207` | literal |  | liveness |
| ISC-208 | bash | no official-site claim, no copied news | pass | `mix test --only isc:208` | literal |  | integrity |
| ISC-322 | bash | eyebrow text and tida.community link | pass | `mix test --only isc:322` | literal |  | liveness |
| ISC-323 | bash | longer eyebrow fits at 1440 and 390 | exit 0 | `bun scripts/probe-layout.ts /` | literal |  | build |
| ISC-209 | bash | home page fits at 1440 and 390 | pass | `bun scripts/probe-layout.ts /` | literal |  | build |
| ISC-210 | manual | home page reads as the same family as tida.community | acceptance pass | fresh agent compares both sites in a real browser at 1440 and 390 | literal |  | build |
| ISC-211 | bash | README opens with the hero line | pass | `mix test --only isc:211` | literal |  | integrity |
| ISC-222 | bash | home page says who runs the site | pass | `mix test --only isc:222` | literal |  | liveness |
| ISC-223 | bash | README status says public preview | pass | `mix test --only isc:223` | literal |  | liveness |
| ISC-224 | bash | deploy workflow runs on push to main only | pass | `mix test --only isc:224` | literal |  | integrity |
| ISC-225 | bash | every action pinned to a full commit | pass | `mix test --only isc:225` | literal |  | integrity |
| ISC-226 | bash | contents read only; Fly token in the deploy job only | pass | `mix test --only isc:226` | literal |  | integrity |
| ISC-227 | bash | deploy needs the test job; test job scans and tests on the image's versions | pass | `mix test --only isc:227` | literal |  | integrity |
| ISC-228 | bash | one deploy at a time, never cancelled | pass | `mix test --only isc:228` | literal |  | integrity |
| ISC-229 | bash | deploy guide and threat model describe the workflow and its token | pass | `mix test --only isc:229` | literal |  | integrity |
| ISC-230 | manual | a push to main deploys by itself | run green, new image live | `gh run list --workflow deploy.yml`, then `fly status` shows a newer machine version and the site answers 200 | literal |  | build |
| ISC-231 | bash | live domain accepts TLS 1.2 and 1.3 only | exit 0, old versions refused | `bun scripts/tls-probe.ts terms.sfractal.com` | literal |  | build |
| ISC-232 | bash | every accepted suite is forward-secret AEAD; probe fails a weak host | exit 0 live, exit 1 on the control | `bun scripts/tls-probe.ts terms.sfractal.com`, then `bun scripts/tls-probe.ts tls-v1-1.badssl.com` | literal |  | build |
| ISC-233 | bash | HSTS, 301, WebSocket origin check and cookie flags on the live domain | all seen | `bun scripts/live-check.ts` | literal |  | build |
| ISC-234 | bash | no ASVS requirement left planned | pass | `mix test --only isc:234` | literal |  | integrity |
| ISC-235 | bash | fly.toml deploy strategy is bluegreen | pass | `mix test --only isc:235` | literal |  | integrity |
| ISC-236 | bash | fly.toml has an HTTP health check | pass | `mix test --only isc:236` | literal |  | integrity |
| ISC-237 | bash | fly.toml has no volume | pass | `mix test --only isc:237` | literal |  | integrity |
| ISC-238 | bash | deploy guide says two machines run for a short time | pass | `mix test --only isc:238` | literal |  | integrity |
| ISC-239 | bash | deploy guide says the code has to be asked for again | pass | `mix test --only isc:239` | literal |  | integrity |
| ISC-320 | bash | failed health check rolls back, old machine serves | pass | manual: throwaway Fly app, check path set to a 404, `/about` polled each second; see Verification 2026-12-11 | literal |  | build |
| ISC-321 | bash | open LiveView page reconnects through a deploy | pass | manual: headless VerifyViewport page on a throwaway app, socket open/close hooks polled every 2 s; see Verification 2026-12-11 | literal |  | build |
| ISC-240 | bash | threat model E3 names the deploy overlap | pass | `mix test --only isc:240` | literal |  | integrity |
| ISC-241 | bash | no failed request through a live deploy | exit 0 | `bun scripts/deploy-gap.ts`, running while a push to `main` deploys | literal |  | build |
| ISC-242 | bash | one machine after a deploy | one machine listed | `fly status -a fgtida-terms` | literal |  | build |
| ISC-56 | manual | ASVS checks before phase 5 | L1 read L2 edit pass | ASVS checklist run before any public deploy | literal |  | build |
| ISC-92 | bash | howto index lists pages and the how-to-first rule | pass | `mix test --only isc:92` | literal |  | liveness |
| ISC-93 | bash | header links to howto on every page | pass | `mix test --only isc:93` | literal |  | liveness |
| ISC-94 | bash | versioning page states SemVer rules and links semver.org | pass | `mix test --only isc:94` | literal |  | liveness |
| ISC-95 | bash | footer shows mix.exs version linked to versioning | pass | `mix test --only isc:95` | literal |  | liveness |
| ISC-96 | bash | version is 0.B.C | match | `rg -q 'version: "0\.[0-9]+\.[0-9]+"' mix.exs` | literal |  | liveness |
| ISC-97 | bash | proposing page labelled proposed, lists the four states | pass | `mix test --only isc:97` | literal |  | liveness |
| ISC-99 | bash | access page proposed, lists read/propose/approve and open sign-in | pass | `mix test --only isc:99` | literal |  | liveness |
| ISC-100 | bash | short header title below lg | pass | `mix test --only isc:100` | literal |  | liveness |
| ISC-101 | bash | about explains the site and links howto | pass | `mix test --only isc:101` | literal |  | liveness |
| ISC-102 | bash | stack named, OTP history and One Tough Platform | pass | `mix test --only isc:102` | literal |  | liveness |
| ISC-103 | bash | why the stack, security, ask your AI | pass | `mix test --only isc:103` | literal |  | liveness |
| ISC-104 | bash | CITS link and CAISS named as proposed | pass | `mix test --only isc:104` | literal |  | liveness |
| ISC-105 | bash | about linked from footer and sm header | pass | `mix test --only isc:105` | literal |  | liveness |
| ISC-107 | bash | CITS page sourced facts and links | pass | `mix test --only isc:107` | literal |  | liveness |
| ISC-108 | bash | about links each how-to page | pass | `mix test --only isc:108` | literal |  | liveness |
| ISC-110 | bash | about supply chain section, SBOM and AIBOM | pass | `mix test --only isc:110` | literal |  | liveness |
| ISC-111 | bash | supply-chain how-to | pass | `mix test --only isc:111` | literal |  | liveness |
| ISC-112 | bash | mix bom writes and serves four files | pass | `mix test --only isc:112` | literal |  | liveness |
| ISC-113 | bash | SBOMs match mix.lock prod deps | pass | `mix test --only isc:113` | literal |  | integrity |
| ISC-114 | bash | four BOMs schema-valid | exit 0 | `bun scripts/validate-boms.ts` | literal |  | integrity |
| ISC-115 | bash | AIBOM names harness, tool, three models | pass | `mix test --only isc:115` | literal |  | liveness |
| ISC-116 | bash | about links four files and how-to | pass | `mix test --only isc:116` | literal |  | liveness |
| ISC-117 | bash | no BOM links outside about and how-to | pass | `mix test --only isc:117` | literal |  | integrity |
| ISC-118 | bash | no CAISS on any page | pass | `mix test --only isc:118` | literal |  | integrity |
| ISC-120 | bash | SPDX AIBOM claims no AI profile; models purpose model | pass | `mix test --only isc:120` | literal |  | integrity |
| ISC-121 | bash | how-to claims match the files | pass | `mix test --only isc:121` | literal |  | integrity |
| ISC-122 | bash | landing page with logo and feature links | pass | `mix test --only isc:122` | literal |  | liveness |
| ISC-123 | bash | search at /search, old /?q= redirects | pass | `mix test --only isc:123` | literal |  | liveness |
| ISC-124 | bash | header logo, title home, Search to /search, favicon | pass | `mix test --only isc:124` | literal |  | liveness |
| ISC-125 | bash | no sideways scroll, title not clipped at 1440/390 | exit 0 | `bun scripts/probe-layout.ts / /search` | literal |  | liveness |
| ISC-126 | bash | logo bytes match the datatracker logo | pass | `mix test --only isc:126` | literal |  | integrity |
| ISC-127 | bash | no dev/test-only Hex package in SBOMs | pass | `mix test --only isc:127` | literal |  | integrity |
| ISC-128 | bash | vendored topbar listed | pass | `mix test --only isc:128` | literal |  | integrity |
| ISC-129 | bash | mix bom runs the schema check | exit 1 on a broken file | `mix bom` | literal |  | integrity |
| ISC-130 | bash | BOM version equals mix.exs | pass | `mix test --only isc:130` | literal |  | integrity |
| ISC-131 | bash | SPDX build tools are BUILD_DEPENDENCY_OF | pass | `mix test --only isc:131` | literal |  | integrity |
| ISC-132 | bash | About and home claims not overstated | pass | `mix test --only isc:132` | literal |  | integrity |
| ISC-133 | bash | asset build tools listed at config versions | pass | `mix test --only isc:133` | literal |  | integrity |
| ISC-134 | bash | mix bom runs the dependency audits | pass | `mix test --only isc:134` | literal |  | integrity |
| ISC-119 | bash | F8 commits carry Co-Authored-By | 0 missing | `bun scripts/check-trailers.ts` | literal |  | integrity |
| ISC-109 | bash | compiles with no warnings | exit 0 | `MIX_ENV=test mix compile --force --warnings-as-errors` | literal |  | integrity |
| ISC-106 | bash | Open Telecom Platform only in OTP history | pass | `mix test --only isc:106` | literal |  | integrity |
| ISC-98 | bash | unknown howto slug is 404 | pass | `mix test --only isc:98` | literal |  | integrity |
| ISC-135 | bash | body filter by recorded publisher, combined, in URL | pass | `mix test --only isc:135` | literal |  | liveness |
| ISC-136 | bash | new and publisher-less entries never pass a body filter | pass | `mix test --only isc:136` | literal |  | integrity |
| ISC-137 | bash | work products list loads with repo or file | pass | `mix test --only isc:137` | literal |  | liveness |
| ISC-138 | bash | validator refuses malformed work products | non-zero exit | `mix test --only isc:138` | derived: fail-loud |  | liveness |
| ISC-139 | bash | usage scan by cross-link rules, doc level | pass | `mix test --only isc:139` | literal |  | integrity |
| ISC-140 | bash | used-in filter, combined, in URL | pass | `mix test --only isc:140` | literal |  | liveness |
| ISC-141 | bash | git by argument list; failure keeps old usage | pass | `mix test --only isc:141` | derived: input-safety |  | integrity |
| ISC-142 | bash | validator refuses dangling usage | non-zero exit | `mix test --only isc:142` | derived: fail-loud |  | liveness |
| ISC-143 | bash | filters how-to listed and complete | pass | `mix test --only isc:143` | literal |  | liveness |
| ISC-144 | bash | search fits at 1440 and 390 | exit 0 | `bun scripts/probe-layout.ts /search` | literal |  | liveness |
| ISC-145 | bash | CAITS labelled proposed, published ahead of approval, no new claims | pass | `mix test --only isc:145` | literal |  | integrity |
| ISC-146 | bash | bodies with counts and body-filter links, counts add up | pass | `mix test --only isc:146` | literal |  | integrity |
| ISC-147 | bash | work products with term counts and used-in links | pass | `mix test --only isc:147` | literal |  | liveness |
| ISC-148 | bash | CAITS linked from home, About, CITS; links CITS | pass | `mix test --only isc:148` | literal |  | liveness |
| ISC-149 | bash | CAITS fits at 1440 and 390 | exit 0 | `bun scripts/probe-layout.ts /caits` | literal |  | liveness |
| ISC-150 | bash | editor list outside the repo, absent file means no sign-in | pass | `mix test --only isc:150` | derived: public-safe |  | integrity |
| ISC-151 | bash | code emailed to listed address; same page either way | pass | `mix test --only isc:151` | derived: input-safety |  | integrity |
| ISC-152 | bash | right code signs in; wrong, reused, expired fail; lockout | pass | `mix test --only isc:152` | literal |  | integrity |
| ISC-153 | bash | code hashed, single use, not logged | pass | `mix test --only isc:153` | derived: public-safe |  | integrity |
| ISC-154 | bash | sign out; session holds email only | pass | `mix test --only isc:154` | literal |  | integrity |
| ISC-155 | bash | local mailbox in dev/test; prod mail from env | pass | `mix test --only isc:155` | literal |  | integrity |
| ISC-156 | bash | access how-to states the method and the list | pass | `mix test --only isc:156` | literal |  | liveness |
| ISC-157 | bash | signin fits at 1440 and 390 | exit 0 | `bun scripts/probe-layout.ts /signin` | literal |  | liveness |
| ISC-158 | bash | ladder includes maintainer-approved | pass | `mix test --only isc:158` | literal |  | liveness |
| ISC-159 | bash | propose page signed-in only, form fields | pass | `mix test --only isc:159` | literal |  | integrity |
| ISC-160 | bash | proposal entry attributed; other lines unchanged; round-trip | pass | `mix test --only isc:160` | derived: attribution |  | integrity |
| ISC-161 | bash | invalid proposal refused, nothing opened | pass | `mix test --only isc:161` | derived: fail-loud |  | integrity |
| ISC-162 | bash | one PR, own branch, label, contributor in body, arg lists | pass | `mix test --only isc:162` | derived: input-safety |  | integrity |
| ISC-319 | bash | every release version has a What's new line | pass | `mix test --only isc:319` | literal |  | integrity |
| ISC-318 | bash | What's new never says bare approved | pass | `mix test --only isc:318` | literal |  | integrity |
| ISC-314 | bash | PR body carries definition text, source, clause, note | pass | `mix test --only isc:314` | literal |  | liveness |
| ISC-315 | bash | multilingual contributor accepted, bad one refused, last | pass | `mix test --only isc:315` | literal |  | integrity |
| ISC-316 | bash | term page shows multilingual contributor | pass | `mix test --only isc:316` | literal |  | liveness |
| ISC-317 | bash | multilingual how-to names contributor | pass | `mix test --only isc:317` | literal |  | liveness |
| ISC-163 | bash | approve_merged flips only listed merged entries, idempotent | pass | `mix test --only isc:163` | literal |  | integrity |
| ISC-164 | bash | proposing how-to describes the built process | pass | `mix test --only isc:164` | literal |  | liveness |
| ISC-165 | bash | propose fits at 1440 and 390 | exit 0 | `bun scripts/probe-layout.ts --signin /propose` | literal |  | liveness |
| ISC-166 | bash | how-to explains TR vs TS | pass | `mix test --only isc:166` | literal |  | liveness |
| ISC-167 | bash | only wg0/fg definitions | pass | `mix test --only isc:167` | literal |  | integrity |
| ISC-168 | bash | spec-template layout, ITU TS clauses, numbering | pass | `mix test --only isc:168` | literal |  | integrity |
| ISC-169 | bash | required terms present, TBD when unapproved | pass | `mix test --only isc:169` | literal |  | integrity |
| ISC-170 | bash | several approved definitions flagged | pass | `mix test --only isc:170` | literal |  | integrity |
| ISC-171 | bash | abbreviations only of TS terms | pass | `mix test --only isc:171` | literal |  | integrity |
| ISC-172 | bash | bibliography = cited keys | pass | `mix test --only isc:172` | literal |  | integrity |
| ISC-173 | bash | mix terms.spec writes rst/docx/pdf; empty still writes | pass | `mix test --only isc:173` | literal |  | liveness |
| ISC-174 | bash | no email address in TS output | pass | `mix test --only isc:174` | literal |  | integrity |
| ISC-175 | bash | CONTRIBUTING has 3 kinds, 3a/3b; README section short | pass | `mix test --only isc:175` | literal |  | liveness |
| ISC-176 | bash | README sections, logo, screenshots, how-tos, links resolve | pass | `mix test --only isc:176` | literal |  | liveness |
| ISC-177 | bash | CoC is Covenant 2.1, private contact | pass | `mix test --only isc:177` + `gh api repos/sparrell/fgtida-terminology/private-vulnerability-reporting` | literal |  | liveness |
| ISC-178 | bash | BUILDING holds what left the README | pass | `mix test --only isc:178` | literal |  | liveness |
| ISC-179 | bash | templates; community profile complete | pass | `mix test --only isc:179` + `gh api repos/sparrell/fgtida-terminology/community/profile` | literal |  | liveness |
| ISC-180 | bash | handover issue open | open | `gh issue view 2 --repo sparrell/fgtida-terminology` | literal |  | liveness |
| ISC-243 | bash | bodies.yaml loads: a5_list, bodies with a5, note, licence | pass | `mix test --only isc:243` | literal |  | liveness |
| ISC-244 | bash | validator refuses malformed bodies | non-zero exit | `mix test --only isc:244` | derived: fail-loud |  | liveness |
| ISC-245 | bash | A.5 yes or no on each sourced entry card | pass | `mix test --only isc:245` | literal |  | liveness |
| ISC-246 | bash | no A.5 flag on a new entry | pass | `mix test --only isc:246` | literal |  | integrity |
| ISC-247 | bash | A.5 filter, combined, in URL | pass | `mix test --only isc:247` | literal |  | liveness |
| ISC-248 | bash | validator refuses malformed licences | non-zero exit | `mix test --only isc:248` | derived: fail-loud |  | liveness |
| ISC-249 | bash | /licences lists every licence | pass | `mix test --only isc:249` | literal |  | liveness |
| ISC-250 | bash | committed bodies.yaml matches the ITU-T list; data validates | pass | `mix test --only isc:250` | literal |  | liveness |
| ISC-251 | bash | filters how-to explains the A.5 flag | pass | `mix test --only isc:251` | literal |  | liveness |
| ISC-252 | bash | term page says Used in or Unused | pass | `mix test --only isc:252` | literal |  | liveness |
| ISC-253 | bash | search headings carry used or unused | pass | `mix test --only isc:253` | literal |  | liveness |
| ISC-254 | bash | In use filter, combined, in URL | pass | `mix test --only isc:254` | literal |  | liveness |
| ISC-255 | bash | validator checks superseded_by | non-zero exit | `mix test --only isc:255` | derived: fail-loud |  | liveness |
| ISC-256 | bash | card links to the replacing entry | pass | `mix test --only isc:256` | literal |  | liveness |
| ISC-257 | bash | unlisted or missing publisher shows A.5 no | pass | `mix test --only isc:257` | literal |  | integrity |
| ISC-258 | bash | licence on the card, linked; none when unrecorded | pass | `mix test --only isc:258` | literal |  | liveness |
| ISC-259 | bash | home card and how-to link say Contribute | pass | `mix test --only isc:259` | literal |  | liveness |
| ISC-260 | bash | privacy page heading and operator | pass | `mix test --only isc:260` | literal |  | liveness |
| ISC-261 | bash | privacy page says what a reader meets | pass | `mix test --only isc:261` | literal |  | liveness |
| ISC-262 | bash | privacy page says what is held about an editor | pass | `mix test --only isc:262` | literal |  | liveness |
| ISC-263 | bash | privacy page says what is public | pass | `mix test --only isc:263` | literal |  | liveness |
| ISC-264 | bash | privacy page says what cannot be undone | pass | `mix test --only isc:264` | literal |  | liveness |
| ISC-265 | bash | privacy page names the outside services | pass | `mix test --only isc:265` | literal |  | liveness |
| ISC-266 | bash | no GitHub-account or reports claim | pass | `mix test --only isc:266` | literal |  | integrity |
| ISC-267 | bash | contact from PRIVACY_CONTACT, fallback without it | pass | `mix test --only isc:267` | literal |  | liveness |
| ISC-268 | bash | footer and sign-in link the privacy note | pass | `mix test --only isc:268` | literal |  | liveness |
| ISC-269 | bash | privacy fits at 1440 and 390 | exit 0 | `bun scripts/probe-layout.ts /privacy` | literal |  | liveness |
| ISC-270 | bash | handover issue open | open | `gh issue view 2 --repo sparrell/fgtida-terminology` | literal |  | liveness |
| ISC-271 | bash | fingerprinted top-level static file is served | pass | `mix test --only isc:271` | literal |  | liveness |
| ISC-272 | bash | unlisted top-level path still refused | pass | `mix test --only isc:272` | literal |  | integrity |
| ISC-273 | bash | theme buttons change and keep the theme on the live site | exit 0 | `SITE=https://terms.sfractal.com bun scripts/probe-theme.ts` | literal |  | build |
| ISC-293 | bash | trailing punctuation redirects to the clean path | pass | `mix test --only isc:293` | literal |  | liveness |
| ISC-294 | bash | punctuation redirect never leaves the site | pass | `mix test --only isc:294` | literal |  | integrity |
| ISC-295 | bash | 404 page links home and sign-in | pass | `mix test --only isc:295` | literal |  | liveness |
| ISC-301 | bash | What's new lines, issue and how-to links | pass | `mix test --only isc:301` | literal |  | liveness |
| ISC-302 | bash | no person named on What's new | pass | `mix test --only isc:302` | literal |  | integrity |
| ISC-303 | bash | whatsnew.yaml well formed, newest first | pass | `mix test --only isc:303` | literal |  | integrity |
| ISC-304 | bash | translations how-to says what it must | pass | `mix test --only isc:304` | literal |  | liveness |
| ISC-305 | bash | no sideways scroll at 1440 and 390 | exit 0 | `bun scripts/probe-layout.ts / /howto/translations` | literal |  | build |
| ISC-297 | bash | translations accepted, optional | pass | `mix test --only isc:297` | literal |  | integrity |
| ISC-298 | bash | validator refuses bad translations | pass | `mix test --only isc:298` | literal |  | integrity |
| ISC-299 | bash | translations round-trip, last in entry | pass | `mix test --only isc:299` | literal |  | integrity |
| ISC-300 | bash | TR and TS unchanged by translations | pass | `mix test --only isc:300` | literal |  | integrity |
| ISC-296 | bash | live `/signin.` ends on the sign-in form | match | Interceptor `read` of `https://terms.sfractal.com/signin.` shows textbox "Email address" | literal |  | build |
| ISC-274 | bash | body ids, parents and `body:` on a source load into the catalog | pass | `mix test --only isc:274` | literal |  | liveness |
| ISC-275 | bash | validator refuses a malformed hierarchy | pass | `mix test --only isc:275` | derived: fail-loud |  | integrity |
| ISC-276 | bash | body filter matches at any level | pass | `mix test --only isc:276` | literal |  | liveness |
| ISC-277 | bash | filter lists bodies under parents, cited ones only | pass | `mix test --only isc:277` | literal |  | liveness |
| ISC-278 | bash | a5, licence, jurisdiction inherited | pass | `mix test --only isc:278` | literal |  | liveness |
| ISC-279 | bash | committed data: body on every source, one name per body | pass | `mix test --only isc:279` | literal |  | integrity |
| ISC-280 | bash | legal badge with jurisdiction on term page and search | pass | `mix test --only isc:280` | literal |  | liveness |
| ISC-281 | bash | validator refuses bad legal values | pass | `mix test --only isc:281` | derived: fail-loud |  | integrity |
| ISC-282 | bash | legal filter | pass | `mix test --only isc:282` | literal |  | liveness |
| ISC-283 | bash | no legal badge without the mark | pass | `mix test --only isc:283` | literal |  | integrity |
| ISC-284 | bash | TR bibliography grouped by top-level body | pass | `mix test --only isc:284` | literal |  | liveness |
| ISC-285 | bash | /bibliography shows the path and the legal tag | pass | `mix test --only isc:285` | literal |  | liveness |
| ISC-286 | bash | /caits rows per top-level body add up | pass | `mix test --only isc:286` | literal |  | liveness |
| ISC-287 | bash | how-to explains levels and the legal tag | pass | `mix test --only isc:287` | literal |  | liveness |
| ISC-288 | bash | no sideways scroll on the changed pages | exit 0 | `bun scripts/probe-layout.ts /search /bibliography /terms/<slug with a legal source>` | literal |  | build |
| ISC-289 | bash | three-button rows and a checkbox, no dropdown | pass | `mix test --only isc:289` | literal |  | liveness |
| ISC-290 | bash | URL parameters unchanged and reflected | pass | `mix test --only isc:290` | literal |  | integrity |
| ISC-291 | bash | one line at 1440, no sideways scroll at 390 | exit 0 | `bun scripts/probe-filters.ts` | literal |  | build |
| ISC-292 | bash | ITU-T top level; four levels flat | pass | `mix test --only isc:292` | literal |  | integrity |
| ISC-181 | bash | header link says Contribute on every page | pass | `mix test --only isc:181` | literal |  | liveness |

## Status

- v0.18.1 2026-12-15, on Duncan's word ("yes" to the LiveView patch release): security update (ISC-5, 6, 10, 113, 134). `mix hex.audit` flagged phoenix_live_view 1.2.16 (EEF-CVE-2026-147458, MEDIUM, swapped tokens skip `live_session` `on_mount` hooks); `lib/` has no `live_session` or `on_mount`, and the only production LiveView is the public `/search`. Only that package moves, to 1.2.17; its formatter rewraps six templates, whitespace only. Phoenix 1.8.19, bandit 1.16.0, plug 1.20.6 and websock 0.5.4 are out, not flagged, and left for a later release. Gates: `mix test` 310 pass; warnings-as-errors and format clean; hex.audit and deps.audit clean; sobelow exit 0; `mix bom` four BOMs valid; tagged with `mix release.tag`.
- v0.18.0 2026-12-14, on Duncan's word ("merge Siefollah's consent verification PR #40"; minor because it adds a term, per the project semver rule): pull request #40 merged on GitHub, its entry maintainer-approved with `mix terms.approve_merged`; #39, a fifth copy of the same proposal, closed as a duplicate. Gates: `mix test` 310 pass; warnings-as-errors and format clean; validate clean; `mix bom` four BOMs valid; tagged with `mix release.tag`.
- v0.17.2 2026-12-14, on Duncan's word ("yes deploy"): F25, one proposal opens one pull request (ISC-324 to 326). Gates: `mix test` 310 pass; warnings-as-errors and format clean; `mix bom` four BOMs valid; tagged with `mix release.tag`.
- v0.17.1 2026-12-11, on Duncan's word ("yes to 0.17.1"): the 0.17.0 What's new line gives counts only (8 definitions, 2 sources), no term or source names. Gates: `mix test` 307 pass; warnings-as-errors and format clean; `mix bom` four BOMs valid; tagged with `mix release.tag`.

- v0.17.0 2026-12-11, on Duncan's word ("cut 0.16.2"; numbered 0.17.0 because it adds new terms, per the project semver rule): 8 site proposals maintainer-approved, pull requests #30-35, #37 and #38 merged locally into `main` (the four that create identifier.yaml, #32-34 and #38, combined into one file, and #30 with #37 in identity.yaml, every entry kept), bibliography sources `b-FIPS 201-3` and `b-NIST SP 800-56B Rev. 2` added in the same push so the form accepted #37 and #38 against the local catalog, fix-ups (X.1252 NOTEs moved to source_notes, bibliography reminders dropped from editor notes), and approval by `Proposals.approve_merged` fed the open PR list marked merged today. Gates: `mix test` 307 pass; warnings-as-errors clean; `terms.validate` valid; format clean; sobelow, hex.audit, deps.audit clean; history scan clean; `mix bom` four BOMs valid; tagged with `mix release.tag`.

- v0.16.1 2026-12-11, on Duncan's word ("release 16.1"): issue 29 hero eyebrow (ISC-322, 323), issue 22 release check (ISC-319), What's new says maintainer-approved (ISC-318), issue 4 checks recorded (ISC-320, 321), and hpax 1.1.0 → 1.1.1 for EEF-CVE-2026-144493 (published 2026-12-11 19:20 UTC; `mix bom` refused to run until it was fixed). The ISC-301 test now compares the newest What's new version with mix.exs instead of a pinned number. Gates: `mix test` 307 pass, warnings-as-errors, validate, format, sobelow, hex.audit and deps.audit clean, history scan 0 hits, four BOMs valid; tagged with `mix release.tag`.

- v0.16.0 2026-12-11, on Duncan's word ("release 16", one batched point release, one push): What's new (F23, issue 22), multilingual on term pages with an optional contributor (F22, issue 9 part, ISC-306..308, 315..317), the abbreviation field (F24, issue 28), definition text in proposal PR bodies (ISC-314, the 13 open bodies backfilled with `gh pr edit`), and the data: pull requests #14-21 and #23-27 merged locally into `main` (provenance #23 and #25 combined into one file, both entries kept), fix-ups (Eshaan's organization to Independent Researcher, relying-party NOTE moved to source_notes, pedigree clause Glossary, SBOM abbreviation), three maintainer reference entries (NTIA pedigree and provenance, EU CRA SBOM), `b-EU GDPR` added, and the 13 entries maintainer-approved by `Proposals.approve_merged` fed the open PR list marked merged today, so approval and merge go out in one push. The ISC-15 test now applies its Editor's-note marker rule to imported contributions only, since a form note carries no marker. Gates: `mix test` 303 pass; warnings-as-errors clean; `terms.validate` valid; format clean; sobelow, hex.audit, deps.audit clean; history scan 0 hits; `mix bom` four BOMs valid; tagged with `mix release.tag`.

- v0.15.0 2026-12-11, on Duncan's word ("bump to 0.15.0 and tag the translation release"): the translation release (F22, ISC-297..300, issue 9 stage 1). `mix bom` regenerated the four BOMs for 0.15.0, all valid; `mix test` 285 pass; tagged with `mix release.tag` (ISC-10).

- issues 12 and 11 (F20, ISC-274..288): built 2026-12-08, committed locally, **not pushed**: the hierarchy's form, its top levels and which sources are marked legal are Duncan's to read first. ISC-274..287 pass (`mix test test/site/hierarchy_test.exs`, 15 tests); `mix precommit` 270 passed; `mix terms.validate` valid with all 123 sources placed. The new tests were written before the code but first run after it; four then failed on the tests' own expectations (URL parameter order, markup inside the tag, key order in the report) and were corrected. ISC-288: `bun scripts/probe-layout.ts /search /bibliography /terms/provider /howto/filters /caits` passes at 1440 and 390. Seen in a real browser by the builder, captures in the session scratchpad under `h12/`: `search-1440.png` (body filter set to ITU-T), `provider-390.png` (the legal tag), `bib-1440.png`, `caits-1440.png`; a gap inside the legal tag was found there and fixed. The report written to the scratchpad groups 108 cited sources under 16 headings. Existing tests changed with their criteria: ISC-146 (CAITS rows are top-level bodies), ISC-143 (the how-to names `bodies.yaml`), ISC-250 (the bodies that record a yes are now ids).
- filter row (ISC-289..291): built 2026-12-08 on Duncan's word ("build the checkbox and three-button row"), committed locally, not pushed. The two tests were seen failing before the code and pass after; `bun scripts/probe-filters.ts` passes at 1440 (the three controls on one line) and 390 (no sideways scroll). Seen by the builder in a real browser, captures in the session scratchpad under `h12/`: `toggles-1440.png`, `toggles-390.png`. Same turn, on his word: `b-ITU-T D.1140/X.1261`, `b-ITU-T X.arch-design` and `b-ITU-T XSTR.id-AA-dis` moved to Study Group 17; only the FG-TIDA terms of reference stay at ITU-T itself.
- issues 12 and 11, the filter row and the flat levels (ISC-274..292): **live** 2026-12-09. Duncan pushed `96dc830` after reading the local site; the deploy run succeeded. On https://terms.sfractal.com: `probe-filters` passes at 1440 and 390, `probe-layout` passes on `/search`, `/bibliography`, `/terms/provider`, `/howto/filters` and `/caits` at both widths, `probe-theme` passes; the Study Group 17 filter returns 64 entries in 48 terms and Legal texts only returns 16 entries in 12 terms. Captures viewed by the builder, in the session scratchpad under `h12/`: `live-search-1440.png`, `live-provider-390.png`. All boxes on issues 12 and 11 ticked; the issues stay open for Duncan to close.
- acceptance: pending 2026-12-08 (issues 12 and 11): no fresh-agent pass has run; only the builder has looked at the pages. Owed before the push, or waived by Duncan.
- issue 13 live 2026-12-08: Duncan pushed `8a9cf24` himself; run 48181385344, test job green 22:54:59 to 22:56:06 UTC, deploy job green 22:56:08 to 22:57:55; Fly version 15, one machine, check passing. ISC-273 closed: `SITE=https://terms.sfractal.com bun scripts/probe-theme.ts` exits 0 with all five checks passing (light sets light, dark sets dark, the page colour changes, a reload keeps dark, system clears the stored choice); the same probe failed all five before the fix. The live `/theme-9299fc4123285c9cbc7240e3627326b1.js` answers 200 as `text/javascript`, and an unlisted fingerprinted name answers 404.
- acceptance: pass 2026-12-08 (issue 13, against Duncan's words "clicking on them doesn't seem to do anything"): the builder's recorded run of the live click probe above in a real Chrome, and captures of the live `/about` after choosing light, viewed at both widths, in the session scratchpad under `accept10/`: `live-theme-light-1440.png`, `live-theme-light-390.png`. No fresh-agent pass was run for this fix. Seen in the 390 capture and left as it is: the three theme buttons are not shown in the header at phone width.
- issue 13 (theme buttons, F19, ISC-271..273), the record before the push: fixed 2026-12-08 in commit `8d833c2`, not pushed at first: the session's permission layer refused the push, so the live site still has the bug and ISC-273 stays open. ISC-271 and ISC-272 pass (`mix test test/site/static_test.exs`, 3 tests; the two ISC-271 tests were seen failing first, one with 404 for the fingerprinted name); `mix precommit` 255 passed; `Review.ts` on `8d833c2` PASS, standard tier, one minor note left as it is (`scripts/probe-theme.ts` names the Interceptor tool by its path under the home folder, as `probe-layout.ts` does). `SITE=https://terms.sfractal.com bun scripts/probe-theme.ts` run before the fix fails all five checks (`data-theme` stays unset after each click), which is the bug as Duncan reported it. Owed after the push: that probe passing against the live site, then the acceptance record.
- ISC-241 closed 2026-12-08: `bun scripts/deploy-gap.ts terms.sfractal.com 540`, started at 22:43:50 UTC before the push of `9423097` and run through the whole of deploy run 48179486608, made 1079 requests for `/about` with 0 failed and a longest gap of 0.0 s. Issue 4's "measure that the HTTP gap is gone" box is met.
- issue 10 live 2026-12-08 on Duncan's word ("1 yes", after reading the note on the local site and the acceptance pass): the push of `9423097` started run 48179486608; test job green 22:43:56 to 22:45:13 UTC, deploy job green 22:45:16 to 22:46:34; Fly version 14, one machine, check passing. Live: `/privacy`, `/signin`, `/` and `/about` answer 200; `SITE=https://terms.sfractal.com bun scripts/probe-layout.ts /privacy /signin /` passes at 1440 and 390; the footer and the "will be updated" sentence read off the live pages; captures `accept10/live-privacy-390.png` and `accept10/live-signin-1440.png` viewed. Issue 10's first two boxes ticked; the contact boxes and the handover box stay open. Found the same day and filed as issue 13: the theme buttons do nothing on the live site, because the fingerprinted `theme-<hash>.js` is not on the server's static list.
- issue 10 (privacy note, F18, ISC-260..270): built 2026-12-08, committed locally, not pushed until Duncan had read the wording (pushed the same day, see the line above). `mix test test/site/privacy_test.exs`: 9 tests, all seen failing before the page existed and passing after. `mix precommit`: 252 tests pass. `bun scripts/probe-layout.ts /privacy /signin /`: pass at 1440 and 390 (ISC-269). Captures viewed by the builder, in the session scratchpad under `privacy/`: `privacy_1440.png`, `privacy_390.png`, `signin_1440.png`, `signin_390.png`. ISC-270 stays open until handover (issue 2). `PRIVACY_CONTACT` is not set on Fly, so the live page will name the maintainer on GitHub until Duncan gives an address. The version stays 0.14.2 (a bump still waits on `sbom`). Commit `02e2829`; independent code review on that commit (`Review.ts`, high tier, 10 files): pass, no defects found. Evidence per criterion: ISC-260..268 by `mix test --only isc:<n>` in `test/site/privacy_test.exs`, ISC-269 by the layout probe, ISC-270 open by design.
- acceptance: pass 2026-12-08 (issue 10 and the three wording changes, against the issue text, Duncan's words and https://terms.sfractal.com; fresh Sol in audit mode, VerifyViewport at 1440 and 390; captures in the session scratchpad under `accept10/`: `privacy-1440.png`, `privacy-390.png`, `signin-1440.png`, `signin-390.png`, `home-1440.png`, `home-390.png`). No clipping, overlap or sideways scroll; the footer, the "will be updated" sentence and the home page sentence read as Duncan asked; "WG0 decides" is on none of the pages. Its shots covered only the top screen of `/privacy`, so the builder took and viewed whole-page captures at both widths (`privacy-full-1440.png`, `privacy-full-390.png`): the callout, the services list and the contact line render cleanly. Its two notes, both left as they are: the contact line names the maintainer and carries no address (Duncan: "leave tbd for now", issue 10 keeps the open box), and the home page still says "run by a WG0 participant" (ISC-222, not the claim he removed).

- acceptance: pass 2026-12-07 (issues 6 and 7 against the issue texts and https://terms.sfractal.com; fresh Sol in audit mode, VerifyViewport at 1440 and 390 px; captures in the session scratchpad under `accept/`: `p3_1440.png`, `p3_390.png`, `p4_1440.png`, `p5_1440.png`, `p6_1440.png`, `p6_390.png`, `p7_1440.png`, `p8_1440.png`, `p8_390.png`, `p9_1440.png`, `p9_390.png`). No overlap, clipping or sideways scroll; no long Contribute label on any link; used, unused and the A.5 flag read as plain labels. One wording fault fixed before the deploy: the `/licences` intro said a definition shows its licence while none is recorded. Raised, not built: a note beside "unused" saying how many work products were read (one today, so 209 of 235 terms read unused).
- issues 6 and 7 (A.5 status and licence of a source, ISC-243..251, 257, 258; used and unused terms and a replaced definition, ISC-252..256; the shorter Contribute label, ISC-181, 259): built 2026-12-07, committed locally, **not pushed**: a push to `main` deploys, and that waits for Duncan. `mix test test/site/a5_usage_test.exs test/site/nav_test.exs test/site/home_test.exs`: 30 tests, 18 of them seen failing before the code and all passing after. `mix precommit`: exit 0, 243 tests pass. `mix terms.validate`: valid. ISC-144 re-checked with eight filters: VerifyViewport at 1440 and 390 px on `/search`, `/terms/trust`, `/terms/authority`, `/licences`, `/howto/filters` and a filtered search reports no sideways scroll, eight filter selects, the header title unclipped; screenshots of `/search` at both widths and `/terms/authority` at 390 px were read. Not built, left open on the issues: the A.5 flag and licence in the TR and README, any licence entry (none has been researched), the licence of the data as a whole, a record of a contributor withdrawing an entry. Acceptance ran before the deploy (below). Code review of `419f389` (Review.ts, pass, standard tier, one minor finding adopted: ISC-122 still named the long Contribute label on the home page card).
- issue 4 (blue-green deploys, ISC-235..242): built 2026-12-07, live the same day. ISC-235..240 pass (`mix test test/site/workflow_test.exs`, 12 tests; the strategy, guide and threat-model tests were seen failing before the change, the health-check and no-volume tests already held; `mix precommit`: all pass). `scripts/deploy-gap.ts` exits 0 against the live site and 1 against a host that does not answer. First live deploy: the push of `d76dbab` started run 47879426948; test job green, deploy job green from 17:30:54 to 17:33:23 UTC; Fly machine `894d55f6057398` (version 11) took over from `8572712f499678` (version 10), one machine, check passing (ISC-242). The probe saw no failed request between the start and end of the deploy job. It did log five timeouts between 17:29:13 and 17:29:50, before the deploy job began and with the old machine untouched and no control probe running, so their cause is unknown and ISC-241 stays open for a clean run.

- phase 5 step 8 (final live check, ISC-231..234 and ISC-56): done 2026-12-07, v0.14.2. Phase 5's eight steps are all done. Still open outside the steps: Postmark approval for mail to addresses outside sfractal.com, and ISC-180 (conduct contact handover).
- acceptance: pass 2026-12-07 (step 8, by the builder's run of the real commands against the live domain, plus a real-browser pass: Interceptor VerifyViewport on `/`, `/search`, a term page, `/signin` and `/about` at 1440 and 390; captures in the session scratchpad `step8/`; no sideways scroll, no error shown). No page changed in this step.

- phase 5 step 7 (automatic deploy, ISC-224..230): built 2026-12-07, v0.14.0. ISC-224..229 pass (`mix test test/site/workflow_test.exs`, 6 tests; whole suite 219 pass; independent review on the commit: pass). Accepted by the builder's run of the real commands, as an internal tool: no page changed. ISC-230 closed 2026-12-07 on v0.14.1: the push of `bc99994` to `main` started run 47745522788 by itself; test job green in 1m8s, deploy job green in 2m23s; Fly release v9 replaced v8, one machine, check passing; the live footer reads v0.14.1; `/`, `/search`, `/signin`, `/about` and `/howto/proposing-terms` answer 200; layout probe passes at 1440 and 390. Nobody typed `fly deploy`. The run before it (47745262720) failed its tests and deployed nothing.

- phase 4 (plan F5 → ISA F7, About): built 2026-12-04, v0.3.0 (commit 561c0e3).
- acceptance: pass 2026-12-06 (F15 home page against https://tida.community; fresh Opus, Interceptor VerifyViewport at 1440, 768 and 390, light and dark; captures `scratchpad/acceptance/`). Findings and disposition: header name ran into Search between 642 and 800 px (fixed: ISC-100 moved to `lg`, the long Contribute label too; probe clear and unclipped at 1440, 1024, 900, 768, 700, 642, 390, 360); gradient dropped below 1024 px (kept: white text would sit on the yellow end with no logo column beside it); logo on a white tile (kept: ISC-126 bars altering the file, and the blue mark needs a light ground); header is a solid bar where the reference lays it over the gradient, phone menu is links where the reference has a hamburger, no Inter font file shipped, inner pages keep their plain body (noted, Duncan's call); the site nowhere says who runs it, only that FG-TIDA's own website is tida.community (noted for Duncan).
- acceptance: fail 2026-12-04 (first pass, fresh Opus, VerifyViewport 1440/390; captures `scratchpad/f5acc/`). Fixed: CITS page added (ISC-107), how-to pages linked by name (ISC-108), One Tough Platform used everywhere with why the name fits (ISC-102), "ITU-T hosts" (ISC-104), memory-safety claim scoped to Erlang and Elixir code. Probe: /about and /about/cits not clipped, no sideways scroll at 1440 and 390; captures `scratchpad/about2/`.

- phase 4 (plan F1, F4 → ISA F6): built 2026-12-04, v0.2.0 (commit a00c584).
- acceptance: pass 2026-12-04 (second pass, fresh Opus, Interceptor VerifyViewport at 1440 and 390, 26 clicks; captures `scratchpad/caps/`). No sideways scroll on 12 page-widths; header How-to and footer v0.2.0 on all 6 pages. Follow-ups applied after the pass: the proposed-method banner was 3.09:1 contrast (now dark text on base-200 with a warning border); the proposing page now says maintainer-approved is added when F2 is built. Not done, noted: the repository is not named on the proposing page (no public repo yet). Phase 4 slice F1+F4 accepted.
- acceptance: fail 2026-12-04 (first pass, fresh Opus, Interceptor VerifyViewport at 1440 and 390; captures `scratchpad/shots/`). Differences and disposition: F3 access how-to missing (fixed: ISC-99, /howto/access as a proposed page with sign-in marked undecided); header title cut to "FG-TIDA Termin…" at 390 by the new How-to link (fixed: ISC-100, "FG-TIDA" below sm; probe: title not clipped, no sideways scroll on 6 pages at 1440 and 390); proposing page dropped merge→maintainer-approved, the wg0 record, the authorized-user definition and the GitHub-App reason (fixed, ISC-97 tightened); /howto intro implied pages for Search and Bibliography (now "for every feature built from now on"); versioning page named mix.exs (removed).

- phase 2: built 2026-12-02 (commit d8d1c8b); acceptance pending a fresh-agent browser pass (Opus, audit mode, brief = Duncan's words, the prompt file, the URL, the return shape).
- acceptance: fail 2026-12-02 (first pass; captures in the session scratchpad `acceptance/`). Differences and disposition: 4 inline `[b-...]` keys with no bibliography entry, and the validator did not check inline keys (fixed: ISC-66, 67; the citations are missing from WG0-047 itself, so they are flagged, not invented); NOTE text not cross-linked (Duncan: link them, ISC-70); "entities" not linked (ISC-69); `[Editor's Note]` filed as source notes (ISC-68); raw RST in the badge tooltip and a cut-off clause badge (fixed: plain-text tooltip, full clause in the title); committed dev/test `secret_key_base` values (kept: Phoenix's generated dev/test values, prod reads `runtime.exs`; noted for the public-repo scan). The harness rerun failed on a wedged reused Interceptor tab; it now opens a fresh tab and reports Interceptor's error (harness run 2026-12-02T07-46-14, all steps ok). Commits 3828d67, e549ff9 and the ISC-70 commit.
- acceptance: fail 2026-12-02 (second pass; captures in the session scratchpad `acceptance2/`). Differences: note links were in the HTML but unstyled (fixed: ISC-71, links styled in every context; VerifyViewport probe shows note and definition links both primary colour, dotted, at 1440 and 390; `.harness/evidence/notes-robot-390.png`); terms inside `*emphasis*` not linked (fixed: ISC-72, mutation-checked). `literal` text stays unlinked by decision.
- acceptance: fail 2026-12-02 (third pass; captures in the session scratchpad `acceptance3/`; its link checker found 0 faults over 530 blocks and 538 links). Differences: "EAI" linked inside "FG-EAI", and "real-person" linked "person" (fixed: ISC-73, a hyphen joins words, mutation-checked; live: "FG-EAI" plain, "real-person" links to real person). Its checker rerun now reports 19 mentions, every one inside a hyphenated compound ("human-like", "robot-human"), which ISC-73 leaves unlinked on purpose.
- acceptance: pass 2026-12-02 (fourth pass, fresh Opus agent, brief = Duncan's words + the prompt file + the URL + the return shape) — captures in the session scratchpad `acceptance4/` (robot, trust, search, search-note, bib at 1440 and 390). Independent checker: 199 text blocks on 87 term pages, 200 term links, 0 faults; note links styled and clickable; search, filters and bibliography anchors hold. Unverifiable on today's data (covered by tests only): `see` override, hidden-status section. Noted, not required: bibliography "Cited by" counts origins and definition text, not notes. Phase 2 accepted.
- phase 3: built 2026-12-02 (commits 2cb21b0, 74739ab). `mix terms.report` writes RST, docx (pandoc + `priv/report/reference.docx`, built by `scripts/make-reference-docx.ts`) and pdf (pandoc HTML + headless Chrome). Render judge 1 (fresh Opus): docx FAIL (CJK mojibake, bibliography tab collisions, no page numbers, notes indented), pdf FAIL (eIDAS re-lettered, key wraps, URL breaks); misses became ISC-80..85. Judge 2: CJK, page numbers, notes and the `[new]` path PASS in both; Word still had over-indented long-key citations, [b-UNCITRAL MLIT] touching, "(m)" collision, left-aligned Bibliography; fixed (width-measured long keys, enumlev1, Heading 1 Centered, 9 pt header). Judge 3 (fresh Opus, 2026-12-02): pdf PASS, all 8 checks in both variants (CJK, bibliography columns and long keys, centred Bibliography on a new page, page numbers, flush notes, eIDAS (a)..(n), 3.2.1 [new], numbering); remaining cosmetic: "p. 4" and URL wrap in [b-CAICT-2024], synthetic italic on the Chinese title. ISC-55 closed. Word judge (fresh Opus, 2026-12-02, Word-exported PDF of the full .docx): PASS on all 7 checks (CJK, bibliography 4 cm column and long keys at the indent, centred Bibliography on a new page, 9 pt page number, flush notes, eIDAS (a)..(n), numbering 3.1.1..3.1.119). ISC-46, 80..83 closed; the [new] path passed in Word in judge 2. Cosmetic leftovers: "p. 4" and URL wrap and italic Chinese title in [b-CAICT-2024]. Phase 3 accepted.
- acceptance: pass 2026-12-02 .harness/evidence/phase1-acceptance.txt — phase 1 (F1, F2, F0 repo checks) accepted by the builder's run of the real commands (`mix terms.import --from ../contributions`, `mix terms.validate`, `mix test`, audits, history scan); CLI work, so no browser acceptance owed. Phases 2–4 not started.

- import of others' contributions: built 2026-12-02. Six WG0 terminology contributions by other authors (002, 044, 050, 058, 060, 080; 185 entries, 152 new terms, 6 existing terms extended, no existing line changed) imported through reviewed manifests. Browser pass (VerifyViewport, 1440 and 390): principal (5 entries, 3 contributions, Thales's four authors listed), assertion (two sources, editor's notes, linked citations), mandate (link-only provisions show "Text not quoted; see the linked source."), Represented uncertainty (058 notes, [R4] link); captures in the session scratchpad `shots/`.

## Harness

```yaml
surface: web
targets:
  local: http://127.0.0.1:4000
launch: mix phx.server
ready: curl -sf http://127.0.0.1:4000/
ready_timeout: 60s
doctor: mix terms.validate
drive: interceptor
identity: none (read-only site)
seed: data/ is the seed
isolation: serial
evidence: ./.harness/evidence
teardown: kill the mix phx.server it launched
```

## Decisions

- 2026-12-11 14:05: Translations, stage 1 only, on Duncan's word ("do stage 1 with flag + link + label"), from Siefollah's suggestion (email of 2026-12-11) to design multilingual labels in from the start. Duncan set the bounds: translations come from existing ITU translations or from contributions, never from AI, and never enter the TR. Pointers sit on the entry, not the term, because a translation is of one source. No page shows them yet (stage 2), there is no way to propose one on the site (stage 3), and no data carries any. Choices by KVX: the field is named `translations`; `source` is required so every translation says where it came from; English is not allowed as a lang. Seen, not changed: `mix terms.import --force` rewrites a term file from its contribution and would drop any translations on it, as it already drops any status change; re-import is only for the initial data.

- 2026-12-10 13:20: Sign-in link fix on Duncan's word ("fix the sign-in bug"), from Siefollah's report that the invitation's sign-in link did not show the email field. Evidence: his copy of the invitation shows the link as plain text `https://terms.sfractal.com/signin.`, so his mail app linked it with the full stop, and `/signin.` answered a bare "Not Found" with no way on. His exact words ("redirects me to the homepage") were not reproduced: no code path sends `/signin` to `/`, and the live `/signin` serves the form to curl, an iPhone user agent and a real browser. Fixed for the class: trailing punctuation on any plain path redirects to the clean path (F21, ISC-293/294), and the 404 page links home and sign-in (ISC-295). Tests seen failing first (3 of 4); `mix precommit` 278 passed; local `/signin.` in the real browser ends on the form. ISC-296 owed after the push. Live 2026-12-10 13:45 UTC: run 48559072288 test and deploy green on bc61593; in the real browser `https://terms.sfractal.com/signin.` ends on the form (textbox "Email address", button "Email me a code") and `/no-such-page` shows the new 404 with its three links (screenshots read). ISC-296 closed.

- 2026-12-09 03:15: Duncan: "yes Move Parecki to Industry." `b-OAuth 2.0 Simplified` now sits under Industry and open-source projects; Dictionaries and reference works keeps Merriam-Webster and Cornell LII's Wex. He also noted WG0 is now UCTO (Use Cases, Terminology, Taxonomy and Ontology), confirmed on the datatracker's charter page; the site names the group only as WG0, so nothing on it changed.
- 2026-12-09 02:05: Duncan: make ITU-T a top level (ITU-R and ITU-D, should a source appear, become top levels too, not levels under ITU); "make academic flat under academic"; "IEEE does not need layer underneath - flatten. Similarly industry and open source projects - flatten." Done as ISC-292: the `itu` level is gone and `itu-t` is a top level with the groups directly below; the 13 bodies under IEEE, Academic, Industry and Dictionaries and reference works are gone and their sources sit directly under those four (68 bibliography entries re-pointed). Dictionaries and reference works was flattened by the same rule though he only asked why Aaron Parecki and Cornell LII sat in it; whether Parecki's *OAuth 2.0 Simplified* belongs there or under Industry is his to say. The levels under United Nations, United Kingdom and United States stay; he did not name them. This supersedes choice (3) of the 23:25 entry. The mechanism still takes any depth (the fixtures keep three levels). The test was written after the data change, so it was not seen failing. Commit `e612c74` went in with two tests red (ISC-277 and ISC-279 still named the old ids; the check's exit code was lost in a pipe); the next commit points them at the new ids and the full run is 274 passed.
- 2026-12-09 01:36: Duncan: "FG-TIDA terms of reference are also from SG17." `b-FG-TIDA ToR` moved to Study Group 17. No source now sits at ITU-T itself; ITU-T stays in the list as the level above its groups.
- 2026-12-09 01:05: Duncan: "yes issuing body. build the checkbox and three-button row. X.1261, X.arch-design, XSTR.id-AA-dis are all SG17." The title "Issuing body" is settled. A.5 and In use became rows of three buttons (radio inputs, so they work without scripts) and Legal text a checkbox, on one line under the six dropdowns; the URL parameters did not change, so saved links still work. The three sources sit under Study Group 17 on his word; ITU's lookup does not carry them.
- 2026-12-08 23:40: Duncan, after reading the local site: "standards body is wrong title in filter as they aren't all standards bodies"; "data for ITU needs work. Many of standards came from other SG's ... and some came from SG17 but appear as ITU." (1) The filter and its how-to section are now titled "Issuing body" (KVX's word, open to his redirect); the CAITS table's column is "Body". (2) Each numbered ITU-T Recommendation now sits under the study group that ITU-T's own lookup (`https://www.itu.int/ITU-T/recommendations/rec.aspx?rec=<number>`, read 2026-12-08, 38 lookups, all answered) names under "Maintenance responsibility": Study Groups 2, 11, 13, 17, 20 and 21. That is the group holding it today, which may differ from the group that first approved it (the F.748 and H.705 texts show Study Group 21); the how-to and `bodies.yaml` say so. Left at ITU-T: `b-ITU-T D.1140/X.1261` (numbered in two series; the lookup of D.1140 says Study Group 3), `b-ITU-T X.arch-design` and `b-ITU-T XSTR.id-AA-dis` (drafts whose citations name no group), and `b-FG-TIDA ToR`. (3) Sibling bodies are listed in name order with numbers counted as numbers; the test for it was seen failing first. (4) Asked and not built: whether the A.5, Legal text and In use filters should be checkboxes.

- 2026-12-08 23:20: Duncan: "treaties and model laws mark as legal yes". Marked: the ICCPR (a treaty) and the two UNCITRAL model laws, so ten sources carry the tag. Their jurisdiction, KVX's wording and open to his redirect: "International" on United Nations and "International (model law)" on UNCITRAL. Still not marked: the UDHR (a declaration, not a treaty), the OECD and UNESCO recommendations, and the UK FCA and OfDIA guidance. `mix terms.validate` valid; `mix precommit` 270 passed.

- 2026-12-08 23:25: Issues 12 and 11 built together on Duncan's word ("do #12 and #11 together"), as F20. Choices made by KVX, all open to his redirect, none pushed. (1) Form: a body has a dotted lower-case `id` (`itu.t.sg17`); the parent is the id without its last part; a source names its body by `body: <id>` and the free-text `publisher` is gone from this group's data. The older flat form (a body with a name and no id, a source with `publisher`) still loads, so a group without a hierarchy keeps working. (2) Top levels: each standards body and intergovernmental organization on its own (ITU, ISO, IEEE, IETF, W3C, OMG, OECD, UNESCO, United Nations, CAICT); each jurisdiction (European Union, United Kingdom, United States) with its laws and its public bodies under it (NIST and CNSS under United States, the FCA under United Kingdom, Louisiana and Virginia under United States); and three shared levels for sources with no body of their own: Academic, Industry and open-source projects, Dictionaries and reference works. (3) ITU: ITU, then ITU-T, then the group. A source sits at Study Group 17, FG-TIDA or FG-EAI only where its own citation names that group; every Recommendation sits at ITU-T, because which study group owns each has not been read from ITU's pages. (4) The legal-text tag is a mark on the source (`legal: true`), never inferred from the body, and the jurisdiction is recorded on the body and inherited. Marked: the seven enacted statutes and regulations (1 U.S.C. § 8, eIDAS, Regulation 260/2012, the AI Act, PSD2, the Louisiana Civil Code, the Code of Virginia). Not marked, for Duncan to decide: the ICCPR and the UDHR, the two UNCITRAL model laws, the OECD and UNESCO recommendations, and the UK FCA and OfDIA guidance. (5) `a5`, `licence` and `jurisdiction` are inherited from the nearest body above that records one. Side effect to know: nine sources that had no publisher now have a body, and those under ITU, ISO, IEEE, IETF and NIST (among them `b-IEEE-SMC`, `b-IEEE-USA`, `b-ISO 8373:2021`, `b-IETF RFC 3198`, the four FG-EAI documents) now show A.5 yes where they showed no. (6) The Technical Report's bibliography gets one heading per top-level body; the Technical Specification's stays flat. (7) CAITS counts at the top level, so its rows still add up. Licences: still none recorded. What was read on 2026-12-07 is ITU-T's rules for referencing and quoting other bodies (A.5, A.25, A.7) and its list of qualified bodies, which gave the A.5 flags; no body's licence terms have been read, and A.1's copyright text was not confirmed.

- 2026-12-08 22:52: Issue 13 (theme buttons) fixed on Duncan's word ("fix theme bug #13"). Reproduced before the code was read: on the live site clicking dark then light left `data-theme` unset, and `/theme-<hash>.js` answered 404; locally the same clicks worked. Cause: in production `~p"/theme.js"` is written as its fingerprinted name, and `Plug.Static`'s `only:` list matches top-level names exactly, so the fingerprinted name was refused. Fixed for the class, not the one file: every top-level file in `static_paths` is also allowed under its `name-` prefix (`only_matching`), so a file added to that list later cannot fail the same way. Class sweep: the live home page names one top-level static file, `theme.js`; the favicon is under `/images/` and `robots.txt` is asked for by its plain name. The check that was missing is ISC-273, a click probe against the live domain: every earlier browser pass ran against a local site, where the plain name is used.

- 2026-12-08 22:30: Duncan: the privacy contact address stays undecided for now. First find out how ITU as a whole and FG-TIDA handle privacy questions and removal requests; he would rather do the same, or use the same contact. Added as a task on GitHub issue 10. Until then `PRIVACY_CONTACT` stays unset and the page names the maintainer on GitHub (ISC-267 unchanged).

- 2026-12-08 22:25: Duncan, after reading the privacy note on the local site: (1) "This note will be updated when FG-TIDA takes the site over" (was "is updated"); (2) the footer sentence "Candidate definitions, kept in git; WG0 decides which ones FG-TIDA uses" goes, because it says use is a verdict WG0 hands down, when use is read from the work products and WG0 approves only the definitions of terms that are used (issue 7); the footer now carries the home page headline, "The terminology of trust and identity for humans and agentic AI" (his wording); (3) the same claim on the home page goes too ("yes change all three"). Choice made by KVX, open to his redirect: the home page sentence is cut back to "Every candidate definition is here with its source", with nothing put in the clause's place. ISC-182 was rewritten to hold the new rule on every page.

- 2026-12-08 21:50: Issue 10 (privacy note) started on Duncan's word ("do privacy note #10"). The proposer's wording was checked against the code first, as the issue's first box asks, and three of its claims are not true as built, so the note says what the site does: (1) no GitHub account is collected (the editor list holds name, email, organization and role; pull requests are opened by the site's GitHub App); (2) reading is not free of personal data: every visitor gets the session cookie the forms need, and every request is logged with its IP address; (3) names are not in the generated reports (`lib/fgtida_terminology/report*` never reads an attribution). Added, because a reader abroad would want it: the outside services and that hosting is in the United States. Choices made by KVX, open to his redirect: the page is `/privacy`; the contact address comes from `PRIVACY_CONTACT` at run time, because ISC-8 keeps email addresses out of tracked files and FG-TIDA can change it at handover without a code change; with none set the page names the maintainer on GitHub. The note names Duncan as operator, where the home page says only "a WG0 participant" (ISC-222): a privacy note has to say who holds the data. It makes no legal claim (no GDPR wording); it has had no legal review.

- 2026-12-07 23:50: Issues 6 and 7 built on Duncan's word ("build the flags fields etc (and don't forget contribute fix)"). Choices made by KVX, open to his redirect. (1) Bodies live in their own file, `bodies.yaml`, keyed by the publisher name the bibliography already uses, so the A.5 flag and the licence are set once per body and inherited by every document; the bibliography hierarchy (a later issue) can take this file over. (2) The flag is yes or no (Duncan: no special category for ISO and IEC, and "not qualified" and "not listed" lead to the same route). ITU-T and FG-TIDA are recorded as yes with a note: they are ITU's own text and need no A.5 step. (3) No licence is recorded yet: nobody has read each body's terms, so `licences.yaml` is not created and no card shows a licence. The fields, the check and the page are built. The licence of the data as a whole is Duncan's to choose. (4) Use is shown per term, not per definition: the scan finds a term's words in a work product and cannot tell which candidate definition the authors meant. Duncan, 2026-12-07: no work product is at an approved draft yet, so nothing is settled as used; what the site shows is what the scan of the listed work products found. (5) `superseded` was already an off-ladder status; issue 7 adds only the link to the replacing entry. Not built: the A.5 flag and licence in the TR and the README, and a record of a contributor's withdrawal.
- 2026-12-07 17:25: Issue 4 (blue-green deploys) started on Duncan's word ("implement blue green issue 4"). Choice made by KVX, open to his redirect: the short two-machine overlap is accepted against E3. Fly sends traffic to the old machine until the new one is healthy and then to the new one, so the two never share traffic for long; the worst case is a sign-in code asked for seconds before the switch, which the editor asks for again. A deploy already cleared codes, sessions and rate-limit counts before this change, so the overlap gives an attacker nothing a deploy did not already give. Editors are still signed out by a deploy; that is issue 5. The version stays 0.14.2: a bump needs `mix bom`, which refused on 2026-12-07 because `hex_core` 0.21.1 (pulled in by `sbom`, development only, not in the image) got two advisories that day (CVE-2026-141137, CVE-2026-141265) and `sbom` 0.12.1 does not yet allow the fixed 0.22.0. The check was left as it is; the bump waits for `sbom`.

- 2026-12-06 19:55: Code review of v0.12.0 (Review.ts, pass, two minor findings, both adopted as ISA edits): ISC-181 still said the long Contribute label shows from `sm`, and ISC-122 did not say the hero logo is hidden below `lg`. Both now say what is built.

- 2026-12-06 19:40: Step 6 (GitHub App) started on Duncan's word. Choices made by KVX, open to his redirect: no new dependency, so the SBOM does not change (Erlang's own `:httpc` and `:public_key` make the calls and sign the JWT); the installation id is looked up from the repository with the app's JWT, so it is not a secret to keep; the app is registered under Duncan's account, installed on this one repository, with Contents and Pull requests read and write and nothing else, webhook off; labels are made and applied under the pull-requests permission, so the app needs no Issues permission; `gh` stays for local development. Code waits until F15 has shipped, because `fly deploy` builds from the working folder.

- 2026-12-06 19:30: Duncan, before step 6: "Update homepage of server (and maybe readme of GitHub) to have look/feel/wording of https://tida.community". This is ISA F15. Choices made by KVX, open to his redirect: the colours change for the whole site (one palette), while the hero, section headings and statement band are on the home page only; the font stack names Inter first but ships no font file, because a vendored font would need an SBOM entry and a licence line (Duncan's call); the logo stays FG-TIDA's own file, unaltered (ISC-126), shown on a white tile; the wording echoes the Focus Group's tagline but says only what this site holds (ISC-132, ISC-208); the README takes the wording only, since GitHub renders no custom styling.

- 2026-12-06 18:26: Duncan: keep logs on Fly only for now; logging to whatever ITU uses is a future feature once ITU takes the site over (ASVS V16.4.3 accepted, V16.4.2 met). ASVS now 146 met, 100 not applicable, 4 planned (steps 6 and 8), 3 accepted.

- 2026-12-06 03:00: Duncan: Fly.io account made and `flyctl` signed in on his Mac (checked: `fly auth whoami` succeeds); GoDaddy hosts DNS for `sfractal.com`, so the certificate record for `terms.sfractal.com` is added there. Step 4 committed as v0.11.0 on his yes; push, tag and the first deploy each wait for their own yes.

- 2026-12-06 02:45: Phase 5 step 4 (production release) started on Duncan's word ("continue with step 4"). Choices made by KVX, open to his redirect: rate limits are kept in memory (one machine, like the sign-in state), with no new dependency; limits are 10 sign-in posts per IP per 10 minutes, and 10 proposals per editor and 20 per IP per hour (fewer than ten editors, so a real one never meets them); the editor list goes to Fly as a secret (`FGTIDA_EDITORS_YAML`) instead of a volume, so it never sits in the image; logs stay on Fly's own log store until Duncan says where else to ship them (ASVS V16.4.3). The first real deploy waits for his Fly account and the DNS host for `sfractal.com`. `gh` is not in the image: proposals on the live site wait for step 6's GitHub App.

- 2026-12-05 18:25: Duncan: no MFA (ASVS V6.3.3) and no list of active sessions (V7.5.2) for this site; editors can only propose, and nothing changes the record until a maintainer merges. Sign-in mail goes through Postmark (step 5; account and DNS records still to set up).

- 2026-12-05 17:35: Duncan: host on Fly.io (one machine, so the in-memory sign-in state holds) at `terms.sfractal.com`, moved to an FG-TIDA domain at handover. Step 1 of the phase 5 plan (threat model, ASVS, scan hits) started on his word; going public still waits for steps 2 to 8. Loosening scan-history for the vendored schema examples is held for his yes (a gate change).

- 2026-12-04 21:40: Plan F7 is ISA F14. Duncan: approved means wg0 (so wg0 and fg); several approved definitions of one term are all listed, flagged; terms required by the ToR stay as TBD. Format: the FG-TIDA spec-template (RST/Sphinx, web and PDF) carrying the ITU TS clauses of FGEAI TS-Term-glossary 018. Required terms seeded with the FG's name terms (trust, identity, human, agentic AI), as FG-EAI kept its name terms AI and EAI; Duncan can edit `ts.required_terms`. Authors table has no contact column, so no address lands in the output.

- 2026-12-04 21:25: Plan F2 is ISA F13. A site proposal is one new entry written with `TermYaml`, which re-encodes all 235 committed term files byte for byte, so nothing else in the file moves. The pull request is opened with the `gh` CLI under whoever runs the site (locally, Duncan); the GitHub App named in the plan replaces it when the site goes public. Merging is the maintainer approval: `mix terms.approve_merged` records it in the data from the merged pull requests, because the merge date is not known when the pull request is opened.

- 2026-12-04 20:10: Duncan said yes to the private repo `sparrell/fgtida-terminology` (created and `main` pushed, visibility PRIVATE) and to sign-in by emailed code. Plan F3 is ISA F12, built first; plan F2 (proposals as pull requests) follows as ISA F13. Mail goes through Swoosh: the Local adapter in dev and test, so nothing is sent while the site runs locally; production SMTP settings are runtime environment variables, set only when the site goes public. Codes are kept in an ETS table as SHA-256 hashes; the editor list is re-read on each request, so editing it needs no restart.

- 2026-12-04 20:05: Plan F6 is ISA F11 (Duncan: "f6 you can implement on site and generate the webpage without approval"; build order F6, then F2+F3). The page is `/caits`, generated from the catalog on each request: standards bodies from the bibliography's publishers (linked to the F10 body filter) and FG-TIDA work products from `usage.yaml` (linked to Used in). It repeats only what About and `/about/cits` already say about CAITS, adds no ToR claims, and explains itself, so it gets no how-to page (as with About). Version 0.6.0 → 0.7.0. Also decided: F2 is built and documented first and taken to WG0 for agreement afterwards; F3's editor list is hand-kept names and emails (Duncan now, FG-TIDA management once public, eventually everyone) and lives outside git, because ISC-8 bars email addresses from tracked files.

- 2026-12-04 19:45: Plan F9 is ISA F10 (Duncan: "build F9 with source and usage filters"). Body comes from the bibliography's `publisher`, matched as recorded; publishers spelled two ways (EU / European Union, US / United States) stay two options until the data is fixed. Usage is FG-TIDA work products only, document level only, and only the most recent baseline or current text of each (Duncan, 2026-12-04). Most work products have no repo yet, so `work_products.yaml` is a short hand-kept list naming a repo or a file per work product, and `usage.yaml` is generated by `mix terms.usage` and committed, so the site never fetches at request time. First entry: the WG2 charter repo `fg-tida-wg2/wg2-ibea-charter`, read from its default branch (no tags yet). Version 0.5.0 → 0.6.0.

- 2026-12-04 15:10: Plan F8 (home page) is ISA F9. Logo: FG-TIDA's own, from the TIDA datatracker (Duncan). The landing page takes `/`; search moves to `/search`, and `/?q=…` redirects there so shared links survive. The TR and TS are not served by the site yet, so the home page says so rather than linking them. A home page explains itself, so it gets no how-to page (as with About). Version 0.4.0 → 0.5.0.

- 2026-12-04 09:40: Plan F10 is ISA F8. Duncan: CAISS becomes CAITS, the Collaboration on AI Trust Standards, for now (Arnaud has not replied; issue #42 stays open). Both formats for each list: CycloneDX 1.6 for both; SPDX 2.3 for the SBOM (widest tool support) and SPDX 3.0.1 for the AIBOM, because only SPDX 3 has an AI profile. BOM links live on About and its how-to only, not the footer. The SBOM covers the production Hex packages from the `sbom` package's CycloneDX output; the SPDX SBOM is converted from it by `mix bom`. Schemas are vendored so the check runs offline. Version 0.3.0 → 0.4.0.

- 2026-12-01 23:32: Inline citations in WG0-047/048 get derived keys from the primary source (e.g. `ITU-T X.1252 (04/2021), 6.9` → key `b-ITU-T X.1252`, edition `04/2021`, clause `6.9`), and the full inline citation is kept on the definition so nothing is lost. Citations the rule cannot key (NIST chains, dictionaries, law) go through a reviewed key map `import/keymap.yaml`, never a guess.
- 2026-12-01 23:32: An identical definition (same source, clause and text) submitted in two contributions is stored once with both attributions, which is why attribution is a list (ISC-18, ISC-36).
- 2026-12-01 23:32: Phoenix is generated in phase 1 with `--no-ecto --no-mailer` so the repo shape is fixed early; there is no database.
- 2026-12-01 23:32: Absence review skipped for phase 1 (local data tooling only; the principal checks direction at Restate). It runs before phase 4.
- 2026-12-04 07:00: Phases renumbered (Duncan): phase 4 is now the new features of the feature plan (`../terminology-plan.html`), built locally; the public site and web editing move to phase 5. Every "phase 4" above that meant public now reads phase 5; the 2026-12-01 line keeps its original wording.
- 2026-12-04 07:40: Acceptance failed on F5: the CITS pages were missing (ISC-107), how-to pages were not linked one by one (ISC-108), the One Tough Platform name was not used everywhere and its fit not explained (ISC-102), and "ITU runs CITS" overstated the source (ISC-104: hosts). CITS facts come only from the CITS page and the FG-TIDA ToR, read 2026-12-04. The ToR names CITS as the model for "a Collaboration platform on Trust Management"; the site quotes it verbatim and keeps CAISS as Duncan named it.
- 2026-12-04 07:30: Plan F5 (About) is ISA F7. The About page explains itself, so it gets no separate how-to page. The header shows About only from `sm` up so the 390 px header still fits (ISC-100); the footer carries it on every width. Version 0.2.0 → 0.3.0 (new feature). Claims about Erlang are kept to well-known history (Ericsson, telephone switches, open source since 1998) and design traits; the talk reference stays marked "to add" until Duncan supplies it.
- 2026-12-04 07:00: Phase 4 starts with plan F1 (how-to section) and F4 (versioning), as ISA F6. How-to pages are HEEx templates matched against a fixed slug list, so no Markdown dependency is added. The version comes from `mix.exs`; this release moves it 0.1.0 → 0.2.0, because new features bump B (Duncan, 2026-12-04: B for new terms or features, C for bug fixes, A stays 0). The F3 (access) how-to waits for the sign-in decision; F2's page ships as the proposal WG0 would agree to.
- 2026-12-01 23:32: The GitHub private repo, its settings (secret scanning, push protection, Dependabot, branch protection, SHA-pinned Actions) and the Scorecard run wait for Duncan's yes on the repo name, so they are fog until then.
- 2026-12-02 00:10: The inline citation keys rule covers ITU-T Recommendations and ISO standards; 30 key-map rows cover the 39 other citations (NIST, CNSS, SG17 drafts, EU, UN, IEEE, OMG, US law, dictionary). Key-map citation text is taken only from the contributions' own bibliography chapters. Duncan to review `import/fgtida/keymap.yaml` before the data goes to WG0.
- 2026-12-02 00:10: No definition is submitted identically in two contributions in the current data, so ISC-52 is proven on a fixture, not on real data.
- 2026-12-02 00:20: The strict CSP (ISC-53) landed in phase 1 because sobelow flags its absence at high confidence (ISC-7); the Phoenix theme script moved from inline to `priv/static/theme.js`. Whether LiveView's topbar and theme toggle work under it is checked in the phase 2 browser pass.
- 2026-12-02 00:30: Sobelow's remaining findings are low-confidence directory-traversal notes on the import task's file reads; the paths come from the operator's command line, so they stay unsuppressed and are noted in the README.
- 2026-12-02 00:35: Commits are authored as Duncan Sparrell with a GitHub no-reply style address so no personal email lands in history; Duncan can change it before the first push.
- 2026-12-02 00:12: Duncan approved: keep the no-reply author, in GitHub's ID form, set in the repo's git config; the 4 unpushed commits were re-authored. He reviewed the key map and confirmed that "UNCITRAL Model Law (2022)" is the identity-management and trust-services Model Law (one key, `b-UNCITRAL MLIT`).
- 2026-12-02 00:12: Duncan chose ITU-style keys, with publisher and document separated by a space (`b-EU AI Act`, `b-OMG Commons`). Keys copied from WG0-045/046 as submitted (`b-IEEE-USA`, `b-Stanford-HAI`) stay as submitted, and `b-Merriam-Webster` keeps the hyphen that is part of the name.
- 2026-12-02 07:00: Phase 2 criteria ISC-60..65 added before the code, from the prompt's website section (combined filters, term page, b-ref links, link targets with see overrides) plus two input-safety anti-criteria.
- 2026-12-02 07:00: A term mention's plural ("trust anchors") is a mention of that term, so it never falls back to a shorter term or links to itself; found in the browser pass, where "trust anchors" linked its first word to "trust".
- 2026-12-02 07:00: The browser pass found three layout defects the tests could not see: daisyUI's own `.status` class shrank the status badge (renamed `entry-status`), daisyUI card paragraphs stretched to fill the card (`[&_p]:grow-0`), and the header overlapped at 390 px (theme toggle hidden below `sm`). Term links had no visible style until `.termlink` was styled.
- 2026-12-02 07:00: The catalog is cached in `:persistent_term` keyed by the data files' mtimes and the module's code version, so edited YAML or recompiled code never serves a stale index.
- 2026-12-02 07:00: Sobelow adds one low-confidence DOS.Regex note on the catalog's phrase regex; its alternatives are `Regex.escape`d term names from the committed data, never user input (the query is matched with `String.contains?`), so it stays unsuppressed.
- 2026-12-02 07:00: The harness drives the browser through the public `interceptor` CLI with a context name from `INTERCEPTOR_CONTEXT`, so the script names no private path.
- 2026-12-02 00:35: The ISC-27 atom check runs in its own synchronous test module after a warm-up load; the first parse loads parser modules and creates their atoms, which are not from input.

- 2026-12-02 18:30: Others' contributions do not share the RST layout, so each is extracted once into a reviewed manifest (`import/fgtida/manifests/<doc>.yaml`) by a one-off script, and the importer reads manifests after the RST packages so existing ids never move. A plain `terms.import --force` rebuilds everything, manifests included. The sources are kept in `../datatracker/wg0` (080 from the datatracker's text view, since its download returned 502).
- 2026-12-02 18:30: What each manifest takes: proposed definitions with their contributor's own notes verbatim (044 Boundary/Alignment; 058 Scope, Example, Source basis, Usage note, without figures and code listings; 050 NOTE cells, "TBD" kept; 060 NOTEs and "also:" names; 002 the evidence-status column for the 28 paste-ready entries, and all labelled fields for the 15 second-tranche headings, B3–B7 as one undefined entry since it gives no definition; 080 terms, related provisions one per listed term, its two editor's notes on the entries they name, and the six "no candidate definition found" as undefined). "See …" pointers and "To be defined." import as `undefined`.
- 2026-12-02 18:30: A sense qualifier in parentheses ("(standalone term)", "(trust sense)") moves from the term name to a verbatim source note, so the entry sits on the base term; label-like parentheses without a space ("Registry (LGD-I)") stay. 002 names no organization, so its attribution says "not stated in the contribution". Authors' email addresses are never copied.
- 2026-12-02 18:30: 080's sources get ITU-style keys (`b-IETF RFC 8693`, `b-NIST SP 800-63C-4`, `b-SBJ Architecture V1.0`); 050's and 060's keys are taken as submitted. Where a key already existed (X.1252, XSTR.trust, EU AI Act, NIST SP 800-160v1r1) the first citation text is kept and the other wording reported.

## Verification

- ISC-324, 325, 326 2026-12-14 (Siefollah: one submit opened #40 to #43; #41 to #43 closed as duplicates), local, not pushed: with the controller reverted to HEAD the new ISC-324 test fails (2 `pr create` for one proposal) and with the guard it passes; four concurrent posts of one proposal open one pull request; a failed send is retried at once; `mix test` 310 pass, warnings-as-errors, format, sobelow, validate clean. ISC-326 in the probe's real Chrome, signed in through the email code on the local dev server: on a filled /propose form four clicks let one submit through (the real send blocked in the page, so no pull request was made), and the button was disabled and read "Sending…"; `probe-layout --signin /propose` passes at 1440 and 390.
- ISC-322, 323 2026-12-11 (issue 29), local, not pushed: the ISC-322 test failed before the markup and passes after; ISC-205's button check now selects the two hero buttons, since the eyebrow carries a link too; `mix test` 307 pass; `bun scripts/probe-layout.ts /` passes at 1440 and 390; captures viewed (scratchpad `i29/home-1440.png`, `i29/home-390.png`): two lines at 1440, three at 390, the Focus Group name underlined in yellow, nothing clipped.

- ISC-320, 321 2026-12-11 (issue 4), on a throwaway Fly app `fgtida-terms-bgtest` built from local main with the production fly.toml under another name and dummy mail secrets, destroyed afterwards. ISC-320: deploy with the check path set to `/no-such-health-check`; Fly created green machine 822717a73ed0e8, it stayed 0/1 passing, Fly logged "Rolling back failed deployment" and deleted it; blue machine 8407d0a2d77568 stayed on its old image; `/about` polled once a second through the deploy, 198 of 198 answered 200. ISC-321: first tried in the test profile, where the tab was `visibilityState: hidden` and the throttled reconnect timer had not fired 30 s after the close, so that run was discarded as hidden-tab; rerun in the headless VerifyViewport Chrome (visible, lifecycle live): `/search` with "trust" typed (`?q=trust`, 150 results), socket open/close hooked; a good blue-green deploy (784e233df10768 replaced 8d97936ce69e78) logged `20:32:41 close` and `20:32:41 open`, no page reload (marker kept), search box and 150 results unchanged; 61 readings every 2 s, all connected.

- ISC-314..317 2026-12-11: the four tests were written first and seen failing (4 of 4), then pass with ISC-162, 304 and 307.

- ISC-311..313 2026-12-11, local, not pushed (batch release): the three tests were written first and seen failing (7 of 10 in `propose_test.exs`), then pass. A layout bug turned up along the way: the first PR-body version left four spaces before "- Contributor" when there was no abbreviation, which turns the markdown list into a code block. It was fixed with a helper, and an assertion now pins the list lines to column 0. Full `mix test` 299 pass; warnings-as-errors clean; sobelow 0; format clean. Real browser, signed in on the local site (code from the dev mailbox): `/propose` lists the labels "Clause (optional) | Abbreviation (optional) | Note for the maintainers (optional)", and capture `wn/propose-1440.png` shows the field with placeholder "e.g. SBOM", with no sideways scroll. Not seen at 390: resizing the test window did not change the page width (innerWidth stayed 1437), and the layout probe cannot sign in. Also, `sm:w-1/3` did not take effect (the field is full width), which is harmless.

- ISC-306..310 2026-12-11, local, not pushed (to ship with the batch of maintainer approvals as one release, Duncan's word): `translations` renamed `multilingual` throughout, `/howto/multilingual` replaces `/howto/translations` (now 404), and the validator refuses the old name with its new one. That refusal was written before its test, so its test was not seen failing. The term-page test (ISC-307) and the What's new tests (ISC-301, 303, 309, 310, run against the new data) were seen failing first (1 of 9, then 6 of 9), then pass. The link is shown only when it is https, even if a bad file got past the validator. Full `mix test` 296 pass; warnings-as-errors clean; `terms.validate` valid; sobelow 0; format clean. Real browser: with a temporary French and Spanish version on trust's X.1252 entry (removed afterwards; `trust.yaml` back to the committed file), captures `wn/trust-1440.png` and `wn/trust-390.png` read: "French: confiance (b-ITU-T X.1252)" and "Spanish: confianza" under the definition, above the attribution. `bun scripts/probe-layout.ts /terms/trust /howto/multilingual /` passes at 1440 and 390. What's new now has 13 lines back to v0.14.2; v0.14.3 has 9 of them.

- ISC-304 revised 2026-12-11 on Duncan's word: the translations how-to's first paragraph now says other languages can be added when a translation in one comes in (the `lang` field stays at the five), and the "never comes from AI" sentence is gone. Test changed first and seen failing (0/1), then the page; `mix test` 291 pass; probe-layout passes `/howto/translations` at 1440 and 390; the running local page reads the new sentence. Issue 9 updated (box 1 and the TR decision ticked, a proposal-form box added); issue 22 rewritten (no names, history from issues back to v0.14.2). The unpushed local tag v0.16.0 was moved to this commit.

- F23 What's new stage 1 (ISC-301..305, v0.16.0) 2026-12-11, on Duncan's word ("do stage 1 of what new. don't credit people just issue #"): `test/site/whatsnew_test.exs` written after the criteria and run before the code (module missing, all failed), then 6 pass. `data/whatsnew.yaml` holds v0.16.0 (#22), v0.15.0 (#9, how-to `translations`) and v0.14.3 (security fixes, no issue); older releases are stage 2. The file is read at compile time, so the Dockerfile's builder now copies it before `mix compile`; `docker build` of the image exits 0. ISC-176 (README links every how-to) failed on the new page until the README listed it and git tracked it. Full `mix test` 291 pass; warnings-as-errors compile clean; sobelow 0; format clean. `bun scripts/probe-layout.ts / /howto/translations /howto` passes at 1440 and 390. Captures read by the builder, session scratchpad `wn/`: `home-1440.png` (three lines, links #22 and #9, "How to use it" on 0.15.0), `home-390.png` (lines wrap cleanly), `howto-390.png` (whole page). No fresh-agent acceptance pass.

- F22 translations stage 1 (ISC-297..300) 2026-12-11, commit `5fd3981`, local, not pushed: `test/terms/translations_test.exs` written first and run before the code (3 of 7 passed; the validator and round-trip tests failed), then 7 pass. Mutation: dropping the `check_translations` call from `validator.ex` failed 2 tests; restored, 7 pass. Full `mix test` 285 pass; `mix compile --force --warnings-as-errors` clean; `mix terms.validate` valid; `mix sobelow --exit medium` clean; `mix format --check-formatted` clean; `bun scripts/scan-history.ts` 932 versions, 0 hits. The round-trip fixture is built through the writer first, because the shared fixture quotes one note the writer leaves plain. No page or browser check: stage 1 changes no page.

- Security patch 2026-12-10 (ISC-5, 6, 10, 113, 134): `mix hex.audit` had flagged phoenix 1.8.17 (EEF-CVE-2026-121807, HIGH, socket message memory), phoenix_live_view 1.2.15 (EEF-CVE-2026-144442, MEDIUM, dynamic_tag XSS) and hex_core 0.21.1 (EEF-CVE-2026-141137 and 141265, HIGH). Updated to phoenix 1.8.18, phoenix_live_view 1.2.16 and plug 1.20.5. hex_core comes only from the dev-only `sbom` tool, whose latest release (0.12.1) caps it below 0.22, so `mix.exs` overrides it to 0.22.0 in dev only; `mix bom` ran with it, so the override does not break the SBOM tool. ISC-113 failed on the stale SBOM (phoenix 1.8.17 against lock 1.8.18) until `mix bom` regenerated it; the gate in `mix bom` (ISC-134) refused to build while hex_core was flagged, and was left as it is. After: hex.audit and deps.audit clean, sobelow exit 0, four BOMs valid, `mix test` 278 pass.
- Step 6 GitHub App (v0.13.0) 2026-12-06: `lib/fgtida_terminology/github_app.ex` (no new dependency: Erlang `:httpc` and `:public_key`), `Proposals` picks `gh` or the app by the `:github_backend` setting, which only `config/runtime.exs` sets, in production. `test/site/github_app_test.exs` covers ISC-212 to 218 against a fake GitHub with a throwaway key; 213 pass. Not test-first this time: the client was written before its tests, so the tests were not seen failing, except ISC-219, ISC-203 (secret names in the deploy guide), ISC-222 and ISC-223, which failed before their code. Real client run once locally: api.github.com answers 401 to a made-up credential (TLS and the request shape work), and the same TLS options refuse wrong.host, expired and self-signed certificates at badssl.com (ISC-216). ASVS V13.2.2 and V13.3.2 now met: 148 met, 100 n/a, 2 planned, 3 accepted. ISC-221 (a live proposal) stays open until the app's secrets are set on Fly and Duncan proposes a term.
- Step 7 automatic deploy (v0.14.0) 2026-12-07: criteria ISC-224..230 written first, then `test/site/workflow_test.exs`, all six seen failing (five on the missing workflow file, ISC-229 on the deploy guide), then `.github/workflows/deploy.yml`, the deploy guide's new section and threat model row E4; 219 pass. Before writing the workflow the suite was run in a fresh clone of the public repository, as the runner will see it: 200 passed, 13 excluded (the `:source` and `:manifest_source` tests, which read contributions kept outside the repository), so the test job needs nothing that is not in the repository. Choices by KVX, open to Duncan's redirect: deploy on every push to `main` (a merged proposal needs its data in the image, so a tag-only trigger would not serve); no dependency cache (one less thing a public repository can have poisoned); actions pinned to the commits of their latest releases on this date (checkout v7.0.1, setup-beam v1.24.1, setup-bun v2.2.0, flyctl-actions 1.5); the Fly token is a one-year deploy token for this one app. Consequence to know: from the first push with this file, a push to `main` is a production deploy. Seen and not changed: `main` has no branch protection, and the repository allows any action (the pinning is by this file and its test, not by a repository rule). ISC-230 stays open until `FLY_API_TOKEN` is set and a push is seen deploying.
- Step 8 final live check (v0.14.2) 2026-12-07, on Duncan's word ("start step 8"). The local OpenSSL (4.1.0) cannot offer TLS 1.0 or 1.1 at all, so its "no protocols available" says nothing about the server; an unavailable verifier is not a pass. `scripts/tls-probe.ts` was written to send its own ClientHello. Against `terms.sfractal.com`: SSL 3.0, TLS 1.0 and TLS 1.1 refused; TLS 1.2 accepts ECDHE-ECDSA with AES128-GCM, AES256-GCM and ChaCha20-Poly1305; TLS 1.3 accepts its three AEAD suites; none of the 43 other suites offered (CBC, RC4, 3DES, NULL, EXPORT, anonymous, plain RSA) is taken; exit 0. Control: the same probe on `tls-v1-1.badssl.com` exits 1, naming TLS 1.0, TLS 1.1 and its CBC suites, so the probe can see a failure. `scripts/live-check.ts` on the live domain, 13 checks pass: HSTS `max-age=31536000`, plain HTTP 301 to HTTPS, CSP `'self'` with no inline or eval, the session cookie `__Host-` with Secure, HttpOnly and SameSite=Lax, sign-in page `no-store`, WebSocket 101 from its own origin and 403 from another; control on an unrelated host fails 11 of 13. Certificate: Let's Encrypt, `terms.sfractal.com`, valid to 2027-03-06. ASVS V12.1.1 and V12.1.2 moved from planned to met: 150 met, 100 n/a, 0 planned, 3 accepted, so ISC-56 closes; ISC-234's test was seen failing on the 2 planned rows first. The threat model's D1, D2 and E3 still said "step 4" though step 4 built them; now marked in place with their criteria. 220 pass.
- Step 7 first run (v0.14.1) 2026-12-07: Duncan said yes to the token and the push. `FLY_API_TOKEN` made by `fly tokens create deploy` piped straight into `gh secret set`, never shown. The first run (47745262720) failed in the test job, 204 of 206: ISC-79 and ISC-173 call pandoc, which the runner does not have. The deploy job did not start, so the gate held on its first use and the live site stayed on v0.13.0. My fresh-clone check missed this because that clone ran on a machine that has pandoc: a clone proves the files are enough, not the programs. Fix: ISC-227 now also requires the test job to install pandoc, a named version (3.14, the one used locally) checked against its SHA-256; test seen failing, then 219 pass.
- ISC-221 closed 2026-12-07: Duncan set the app's two secrets on Fly (machine restarted, check passing). The first token request was refused with 422 because the app had pull-requests write but not contents write; he added Contents read and write and accepted it on the installation. The live site then minted a token that reaches only this repository. He signed in on the live site and proposed a test term: pull request #3, author `app/fgtida-terms`, one commit by `fgtida-terms[bot]`, one new file `data/fgtida/terms/testing-system.yaml`, label `site-proposal`, contributor named in the body and the entry. Read with `gh pr view 3`, then closed unmerged (the branch is left in place).

- ISC-222 and ISC-223 (Duncan, 2026-12-06: "yes to fix 'who runs' and 'public'"): the home page band says the site is a working prototype run by a WG0 participant (my added sentence "It is not an official ITU website." was removed on Duncan's word before release); the README status says the site is public as a preview, with its address.

- F15 live 2026-12-06 19:48 (Duncan: "yes ship it", after acceptance passed): v0.12.0 tagged by `mix release.tag`, pushed (main 3ee04dc and the tag), `fly deploy`, one machine started, health check passing. https://terms.sfractal.com: footer v0.12.0, the hero headline in the page, /, /search, /about, /bibliography and /signin 200, HSTS and CSP present; `SITE=https://terms.sfractal.com bun scripts/probe-layout.ts / /search` passes at 1440 and 390; live captures of `/` viewed at 1440 and 390. Review.ts: pass, two minor findings adopted as ISA edits.

- F15 home page (v0.12.0) 2026-12-06: ISC-205, 206, 207, 211 tests written first and seen failing (no hero, no palette, no band, no README line); ISC-208 is an absence test and passed from the start. 202 pass. `scripts/probe-layout.ts / /search /about`: no sideways scroll at 1440 and 390; both hero buttons inside the viewport and the h1 unclipped at both widths (VerifyViewport probe). Viewed captures: light 1440, 390 and 768, dark 1440. Headline changed from "The terms of…" to "The terminology of…" on Duncan's word before shipping.

- Phase 5 step 5 (sign-in mail) 2026-12-06 19:24: Postmark account and server made by Duncan, approval for outside recipients requested; sfractal.com verified at Postmark (DKIM green there; Return-Path CNAME `pm-bounces` to `pm.mtasv.net` seen on GoDaddy, Google and Cloudflare resolvers; the Microsoft 365 SPF and MX records unchanged). Fly secrets: SMTP host, port, token as username and password, the sender (the `terms` mailbox at sfractal.com) and `FGTIDA_EDITORS_YAML` (one editor, Duncan). Two faults found and fixed on the way: the password secret still held the first-deploy placeholder (Postmark answered `auth_failed`; its shape was checked on the machine without printing it), then the sender secret did too (Postmark queued the mail but could not send from an unverified sender; seen in the raw message Duncan pasted). After both fixes a mail sent from the live machine (`Mailer.deliver` by rpc) was queued by Postmark and arrived in Duncan's inbox (his word, 19:24). Full sign-in proven 19:25: Duncan asked for a code on the live site, got it by mail and signed in; Fly logs show `POST /signin`, `POST /signin/code` and `sign-in ok: Duncan Sparrell`. Not yet proven: mail to an address outside sfractal.com, which waits on Postmark approval. Gap noticed: a sent code logs nothing, only a failed one does, so success cannot be confirmed from the logs.

- ASVS after the first deploy 2026-12-06 12:45: 8 step 4 rows moved from planned to met (V2.4.1, V4.1.3, V12.2.2, V13.3.1, V13.4.1, V15.3.4, V16.2.1, V16.3.3); `docs/asvs.md` regenerated: 145 met, 100 not applicable, 6 planned, 2 accepted. Live probe: POST /signin with no CSRF token on terms.sfractal.com gave 403 and a `refused:` warning with the client IP in Fly logs. `fly secrets list` shows only SECRET_KEY_BASE, SMTP_* and MAIL_FROM. Still planned: V12.1.1 and V12.1.2 (step 8; the local openssl here cannot offer TLS 1.1, so the earlier "TLS 1.1 refused" reading is not proof and step 8 re-checks it), V13.2.2 and V13.3.2 (step 6), V16.4.2 and V16.4.3 (log retention and shipping, waiting on Duncan).

- First deploy 2026-12-06 03:05 (Duncan's yes): v0.11.0 pushed (origin/main 5f7fbe3, tag v0.11.0 via `mix release.tag`). Fly app `fgtida-terms` (personal org, iad), one machine (`fly machines list`: 1 started), `--ha=false`. Placeholder mail secrets until step 5; no editor list secret yet, so nobody can sign in. Live on https://fgtida-terms.fly.dev: /, /about, a term page, /bibliography and the SBOM 200; plain HTTP 301 to HTTPS; HSTS one year, nosniff, CSP present; footer v0.11.0; Fly logs show `remote_ip` as the real client address. GoDaddy A and AAAA records added by Duncan, live on GoDaddy's and Google's resolvers at once; Let's Encrypt certificate issued in 40 s (expires 2027-03-06). https://terms.sfractal.com: /, /about, /search and a term page 200; HSTS one year; TLS 1.1 refused, 1.2 and 1.3 accepted. Browser (VerifyViewport, 1440 and 390): LiveView connects, typing in search updates the URL to ?q=trust+anchor and the results, no sideways scroll; screenshots of search at both widths and home at 390 read and laid out cleanly. Console errors were not captured by this probe.

- Phase 5 step 4 (v0.11.0) 2026-12-06: ISC-198..204 tests written first, all 7 seen failing on their own assertions (no 429, remote_ip unchanged, no CSRF log line, no fly.toml, editor list not read from the secret), then built; 197 pass. Docker image built (hexpm/elixir 1.20.5 / OTP 29.1.3, debian trixie-20261123-slim): no `/app/.git`, runs as `nobody`; with dummy secrets it served `/about` and a term page 200, redirected plain HTTP 301, logged `remote_ip=203.0.113.9` from `Fly-Client-IP`, and refused to start on a malformed `FGTIDA_EDITORS_YAML` without printing it. `PHX_HOST` is now required in production (it defaulted to example.com). Still owed: `docs/asvs.md` rows for step 4 move to met after the first real deploy, which waits on Duncan's Fly account and the DNS host.

- ASVS 5.0 pass, part 2 (v0.10.4) 2026-12-05: ISC-192..197 tests written first and all six seen failing on their own assertions (no DELETE of the branch, no headers on /bom and the logo, `verify` missing from tls_options, no Clear-Site-Data, no log line, utc_log unset), then fixed; 190 pass. Live dev server: nosniff, referrer policy and CSP on /, /bom/sbom.cdx.json and the logo (3/3 each). `scripts/asvs-report.ts` writes `docs/asvs.md` from the official 5.0.0 list and refuses to write if any Level 1 or 2 requirement is unmarked: 253 marked, 137 met, 100 not applicable, 14 planned for steps 4, 6 and 8, 2 accepted by Duncan. Two claims were checked before marking: TRACE and a missing CSRF token gave 500 on the dev server only because of `debug_errors`; in production they raise NoRouteError (404) and InvalidCSRFTokenError (403), per their `plug_status` in deps. Whether a 403 is logged in production was not proven, so CSRF-failure logging is marked planned (step 4), not met. `/howto/proposing-terms` gained "What the site checks" and `SECURITY.md` gained fix times, which the doc cites. ISC-56 stays open until the 14 planned rows are done and step 8 checks the live site.
- ASVS 5.0 pass, part 1 (v0.10.3) 2026-12-05: the official 5.0.0 requirement list (OWASP release asset, flat JSON) has 253 Level 1 and 2 requirements; OAuth/OIDC, self-contained tokens and WebRTC (43) do not apply. Gaps found and fixed with tests seen failing first: ISC-187 (prod cookie not Secure, no __Host- prefix), ISC-188 (a code typed in another browser signed in), ISC-189 (no idle limit; a copied cookie still worked after sign-out), ISC-190 (no no-store), ISC-191 (refusals not logged). ISC-189/190 first failed on the missing `session_for/2`. Older sign-in tests that asked for a code in one test browser and typed it in another were changed to use one browser, as ISC-188 now requires. `mix bom` succeeded on the background retry once hex.pm sped up; 184 pass. ISC-56 stays open: more gaps are being fixed and `docs/asvs.md` still needs every requirement marked. Released: commit 14155e2, tag v0.10.3 cut by `mix release.tag` (BOM matched), both pushed on Duncan's yes; origin/main matches HEAD. Still to fix from the pass: security headers (nosniff, CSP, referrer policy) are missing on static files and `/bom/*` (V3.4.4–3.4.6); SMTP TLS does not verify the server certificate (gen_smtp's default; V12.3.2); a failed proposal can leave an orphan branch on GitHub (V2.3.3); sign-out sends no Clear-Site-Data (V14.3.1); mail delivery failures are not logged (V16.3.4); logs are not in UTC (V16.2.2). For Duncan to decide: MFA at Level 2 (V6.3.3) and listing active sessions (V7.5.2).
- Phase 5 step 1 (v0.10.3) 2026-12-05: STRIDE model written (`docs/threat-model.md`, ISC-47). It found one real hole: a term name could carry its own `site-proposal-entries` marker ahead of the real one, hidden as an HTML comment, and get another contributed entry approved on merge. ISC-183..186 tests written first and seen failing for the right reasons (183 returned `["trust-anchor-victim"]`; 184 issued a code inside what should be the 1 h lock; 185 no sign-in time; 186 no auth log lines), then the fixes, then 179 pass. Three older propose tests needed their fake session to carry the sign-in time, as a real sign-in now does; the ISC-163 fixture now lists the pull request's files. ASVS: chapter-level status in `docs/asvs.md`; the requirement-level pass is still owed, so ISC-56 stays open. scan-history: 3 hits, all upstream example values in vendored CycloneDX/JSF schemas (an example.com address, a fictional 555 phone number, the JSF author's published address). Duncan said yes (2026-12-05): `scan-history.ts` now accepts exactly those three values, by SHA-256, and only under `test/fixtures/schemas/`; scan 0 hits, and a different address staged in that folder was still caught (mutation, file removed). After the bump to 0.10.3, `mix bom` failed all 5 retries: hex.pm answered in 4.5–5.1 s (TLS 1.9 s, first byte 5.06 s; repo.hex.pm timed out at 15 s) against the `sbom` package's fixed 5 s limit, so ISC-10 and ISC-113 are red (2 failing, 177 passing) until the BOM regenerates. A background retry every 5 minutes for up to 2 hours runs `mix bom` and the suite; the commit waits for green. Signed-in `/propose` probe passes at 1440 and 390 on the running server with the new session cookie.
- ISC-10 and ISC-165 (v0.10.2) 2026-12-05: ISC-165's real gap was the probe, not the page: signed out, `/propose` redirects to `/signin` and the old probe passed that page (shown again today: `path: /signin`, pass). `probe-layout.ts --signin` now signs its own Chrome in through the real email-code flow (code read from /dev/mailbox) and fails any page that lands off the asked path; signed in, `/propose` passes at 1440 and 390 with `path: /propose`, and a full-page 390 capture read back clean (signed-in bar, title, form, no sideways scroll). No CSS change needed. ISC-10: test first, it failed on the bump to 0.10.2 ("sbom.cdx.json is for another version"), passed after `mix bom`; the BOM diff is version fields only. `mix release.tag` added (local annotated tag, never pushes). `mix bom` hit the `sbom` package's fixed 5 s Hex-metadata timeout on 3 of 5 runs; the CycloneDX step now retries up to 5 times (run 1 needed 2 retries, run 2 none).
- F14 (plan F7, v0.10.0) 2026-12-04: tests first (module missing), then ISC-166..174 pass twice; mutation: letting maintainer-approved into the TS fails ISC-167, restored passes. The first fixture picked an `undefined` trust entry; fixture corrected to real definitions, code unchanged. Full suite 167 pass, warnings-as-errors clean, terms.validate valid, sobelow 0. Real run `mix terms.spec --format docx,pdf`: 0 approved at wg0, fg; TBD trust, identity, human, agentic AI; wrote index.rst, 5 chapters, ts.docx, ts.pdf. Sample with 4 entries moved up: PDF page 1 read back with clauses 1-4 numbered, AI in clause 3 on one line (print CSS padded), 4.1.1 agentic AI TBD, both trust definitions then the editor's note. /howto/tr-and-ts: probe-layout passes 1440 and 390; captures read at both (on a phone the table first overflowed, then its headers overlapped; fixed with a fixed-width table and short TR/TS headers).

- F13 (plan F2, v0.9.0) 2026-12-04: tests ran first (7 failed, module missing), then 158..164 pass twice; mutation: dropping the still-contributed guard in approve_merged fails ISC-163, restored passes. All 235 term files round-trip byte for byte through TermYaml. Full suite 158 pass, warnings-as-errors clean, terms.validate valid, sobelow 0, deps.audit clean. Real flow in the Interceptor test profile: signed in by emailed code, submitted a labelled test term on /propose, page showed "Proposal sent" with https://github.com/sparrell/fgtida-terminology/pull/1; gh shows base main, head site-proposal/kvx-verification-term-site-20261204-73254352, label site-proposal, one new file with a contributed entry attributed Duncan Sparrell / sFractal Consulting, body carries the contributor and the entries marker. PR #1 closed unmerged; its branch is left on GitHub. Real `mix terms.approve_merged` against GitHub: "nothing to approve" (no merged proposals). ISC-165 open: /propose at 1440 signed in captured clean (capture interceptor-capture-20261204-212121-95406.png); the 390 px signed-in view was not captured (probe-layout and VerifyViewport run signed out and hit /signin; window resize did not apply).

- F12 (plan F3, v0.8.0) 2026-12-04: the tests could not compile before the code (modules missing), then ISC-150..156 pass; the lockout test found a real bug (after a lock ended the wrong-code count stayed at 5, so the next mistake re-locked at once), fixed by clearing the count when the lock expires; run 3 times, stable. Swoosh 1.30 and gen_smtp 1.3 added; `mix bom` regenerated (ISC-113 failed until it was); `mix test` 151 pass; warnings-as-errors compile clean; hex.audit and deps.audit clean; sobelow exit 0. Test addresses are built at runtime so no literal address is tracked (ISC-8). Real flow in the Interceptor test profile on v0.8.0: typed the editor address on /signin, the page said the code is on its way, the code email was in /dev/mailbox (to the editor, right subject), typed the code, landed signed in with "Signed in as Duncan Sparrell" and Sign out on every page (capture `scratchpad/Interceptor/interceptor-capture-20261204-211419-91701.png`), clicked Sign out and the bar was gone. The server log holds no 6-digit number. probe-layout passes /signin and /howto/access at 1440 and 390 (ISC-157). The editor file `~/.config/fgtida-terminology/editors.yaml` (mode 600, outside the repo) holds Duncan with a placeholder address until he supplies the real one.

- F11 (plan F6, v0.7.0) 2026-12-04: ISC-145..148 seen failing (0 of 4), then passing; mutation: dropping the `- new` from the no-publisher count failed ISC-146, restored passes. `mix test` 144 pass after `mix bom`; warnings-as-errors compile clean; sobelow exit 0; `mix terms.validate` valid. Live on v0.7.0: VerifyViewport at 1440 and 390 shows the proposed-work-item notice, the body table and the work products; rows read from the live page: [new] 90, no publisher 35, all entries 315 (matches the search page's default view), WG2 charter uses 26 terms. Following the IETF link from `/caits` gives `/search?body=IETF` 200 with 16 entries, the same as the IETF row. probe-layout passes /caits, /, /about and /about/cits at both widths (ISC-149). Wording fixed after the capture: "table and list below", not "tables".

- F10 (plan F9, v0.6.0) 2026-12-04: how-to written first (ISC-143 passed before code); ISC-135..142 seen failing (8 of 9), then all 9 pass; `mix test` 140 pass after `mix bom` (ISC-130 failed on the version bump until the BOMs were rebuilt); warnings-as-errors compile clean; sobelow exit 0; four BOMs valid; `mix terms.validate` valid. Real scan: `mix terms.usage` read `fg-tida-wg2/wg2-ibea-charter@7a5738f` `src/doc` (one file, index.rst, the charter text) and found 26 terms. Browser: VerifyViewport at 1440 and 390 on `/search?used_in=wg2-charter&body=ITU-T` shows both selects set and 3 entries in 3 terms; probe-layout passes /search, the filtered search and /howto/filters at both widths (ISC-144). History scan reports 3 hits, all in the CycloneDX schemas vendored by F8 (a3b2df8): two example placeholders and the JSF schema author's public address; ISC-8 has been red since F8, not from this change.

- acceptance: fail 2026-12-04 (F8; fresh Opus; captures `~/Downloads/opus-audit-about-1440-500.png`, `~/Downloads/opus-audit-howto-390-500.png`). Site returned 500 because mix.lock changed (yaml_elixir update) after the server restart; server restarted, /about and /howto/supply-chain 200 again. Still to fix before re-check: (1) SPDX AIBOM claims profileConformance "ai" but ai_AIPackage lacks releaseTime and software_downloadLocation, and primaryPurpose should be "model"; drop the "ai" claim unless release dates are sourced; (2) how-to overstates the SBOM (no checksums for OTP/Elixir apps, no license for daisyui/heroicons; esbuild/tailwind are build-time); (3) how-to's mix.lock check sentence must allow dev/test-only lock entries and OTP apps; (4) `id="from-caiss"` in cits.html.heex → `from-caits`. Gotcha: restart `mix phx.server` after any mix.lock change, not only after a version bump.
- Fixes for that fail (2026-12-04 15:05): ISC-118 (any case, ids too), ISC-120 (SPDX AIBOM claims core and software only; models purpose `model`; Duncan does not know model release dates) and ISC-121 (how-to claims match the files) each seen failing (3 failed), then `mix test` 120 pass, four BOMs valid, warnings-as-errors compile exit 0; live pages carry the new text.
- acceptance: fail 2026-12-04 (F8 second pass, fresh Opus; captures `~/Downloads/Interceptor/opus-f10-audit/`): SBOM held three test-only packages (cc_precompiler, elixir_make, fine via lazy_html) and missed the served vendored topbar.js. Fixed: ISC-127 (mix bom walks mix.lock from non-dev/test deps and drops the rest; esbuild/tailwind wrappers scope `excluded`), ISC-128 (vendored JS read from its own license header), ISC-129 (mix bom runs the schema check and fails; mutation: a bad timestamp in data/aibom.yaml made it exit 1, restored, exit 0). Both tests seen failing first. Plan and moduledoc no longer say "AI profile". Re-check runs together with F9.
- F9 (plan F8, v0.5.0) 2026-12-04 15:40: ISC-122..124 and 126 seen failing (7 failed) before code, then `mix test` 126 pass with warnings-as-errors compile clean. `/?q=trust` → 302 `/search?q=trust`. ISC-125 probe `bun scripts/probe-layout.ts / /search /about` exit 0 at 1440 and 390; mutation (2000px-wide div on /) made it exit 1, restored exit 0. Server restarted for the version bump. Acceptance for F8 fixes and F9 running together.
- acceptance: fail 2026-12-04 (F8 + F9, fresh Opus; captures /private/tmp/claude-501/s/445351245237/scratchpad/caps/): home page, logo (sha matches datatracker), /search, redirect and layout pass; BOMs still said 0.4.0 (written before the bump) and SPDX listed esbuild/tailwind as DEPENDS_ON. Fixed: ISC-130 (version test), ISC-131 (BUILD_DEPENDENCY_OF), ISC-132 (About and home wording); each seen failing (3 failed), then 129 pass, four BOMs valid, live /bom says 0.5.0. Plan's open "which logo?" removed.
- acceptance: fail 2026-12-04 (third pass, fresh Opus; captures `~/Downloads/opus-audit-f8/`): home, logo, search, redirect, layout, BOM placement and formats pass; SBOM missed Tailwind CSS 4.3.3 (its CSS ships) and the esbuild 0.25.4 binary. Fixed: ISC-133 (both tools at config/config.exs versions; tailwindcss required, esbuild excluded / BUILD_DEPENDENCY_OF) and ISC-134 (About's audit claim enforced: `mix bom` runs deps.audit and hex.audit, both clean; mutation with a failing audit task made it exit 1). ISC-113 and 131 tests now match Hex packages by purl. 131 pass, four BOMs valid; commit 324ff9a. Fourth pass running.
- acceptance: pass 2026-12-04 17:22 (fourth pass, F8 + F9, fresh Opus, Interceptor VerifyViewport at 1440 and 390 plus clicks in the test profile; captures `/private/tmp/claude-501/s/504367501826/scratchpad/cap/`). The dev server had been running since 16:07 and served About's old audit wording, so it was restarted before the pass. Logo SHA-256 matches the datatracker; home links land; `/?q=trust` → search results; no sideways overflow; BOMs linked on About only, both formats, all four valid; 27 SBOM entries match mix.lock; CSP present; `mix bom` audits confirmed. F8 (plan F10) and F9 (plan F8, v0.5.0) accepted. Noted, not blocking: the how-to's "what-sbom" paragraph doesn't name Tailwind CSS (required), the esbuild binary, daisyUI or heroicons; "audits its dependencies" covers Hex packages only; "before it is published" is loose (files are written, then checked); daisyUI/heroicons show no license and a commit hash as version, yamerl's license differs between formats, OTP download URLs point at master; About doesn't fully answer the home card's "Who runs the site"; at 390 the header hides About and the theme switch (predates F8); footer wording is jargon.

- F8 / plan F10 (2026-12-04): `mix bom` writes the four files; `bun scripts/validate-boms.ts` reports all four valid against the vendored CycloneDX 1.6, SPDX 2.3 and SPDX 3.0.1 schemas (ISC-114). The validator caught a real defect: the `sbom` package wrote yamerl's license as id "BSD 2-Clause", not an SPDX id; `mix bom` now moves such values to a license name. Tests for ISC-104, 107, 113, 116, 118 seen failing before the code; ISC-111, 112, 115 were written after their how-to and files (how-to first), so each was mutation-checked instead: dropping a package from the SPDX SBOM failed ISC-113, removing an AIBOM model failed ISC-115, moving a BOM file failed ISC-112, and removing `creationInfo` from the SPDX AIBOM made the validator exit 1 (ISC-114); files restored and revalidated. The first ISC-113 version used `Mix.Dep.Converger`, which changes the working directory and broke 4 async data tests; it now walks `mix.lock`. `mix test` 118 pass; warnings-as-errors compile exit 0; sobelow exit 0; deps.audit clean; scan-history 0 hits. `mix hex.audit` flagged yaml_elixir 2.12.2 (EEF-CVE-2026-140436, alias expansion, published before this run and present without F8's changes); updated to 2.13.0, the fixed version per OSV, then hex.audit clean, SBOM regenerated and revalidated. Live: /about, /howto/supply-chain and /bom/* serve 200 (JSON) at v0.4.0 after a server restart.

- ISC-110 (2026-12-04): test seen failing (1 failed), then `mix test` 111 pass; `MIX_ENV=test mix compile --force --warnings-as-errors` exit 0; commit e734353 (`about_html/show.html.heex`, new `#supply-chain` section). Acceptance fail 2026-12-04 (fresh Opus, captures `scratchpad/f10acc/`): "A person reviews and approves every change" was my wording with no record behind it; also missing how a reader checks the lists and the tie to trust and identity. Fixed: now "The work is directed by Duncan Sparrell (sFractal Consulting)", a CycloneDX/footer/release line, a trust-and-identity paragraph, "Neither is published yet". Test tightened and seen failing, then `mix test` 111 pass, warnings-as-errors compile exit 0.
- acceptance: pass 2026-12-04 (F10 About note; second fresh Opus pass, Interceptor and VerifyViewport at 1440 and 390; captures `scratchpad/about-1440-full.png`, `scratchpad/vv-about-1440.png`, `scratchpad/vv-about-390.png`). Its warnings applied after the pass, wording only: the footer and release placement is now "the plan is to", the group-speaking sentence no longer claims what the group asks, and a reader is told how to check (compare the SBOM with the published source). Re-verified: `mix test` 111 pass, compile exit 0, no sideways scroll at 1440 or 390.

- ISC-102, 104, 107, 108 (2026-12-04): new assertions seen failing (4 failed), then `mix test` 110 pass. Code: `about_html/show.html.heex` (how-to links, One Tough Platform throughout, `#name-fits`, "ITU-T hosts", link to /about/cits) and `about_html/cits.html.heex`; commit e348c79. Second fresh acceptance pass (2026-12-04, captures `scratchpad/f5acc2/`): fail on one claim, "an Elixir conference", which came from my reading of the dictated "electric conferences" and is in no source; now "a conference talk a long time ago". "ITU-T hosts" is now "ITU-T's external cooperation includes", matching the CITS page. `mix test` 110 pass; the live /about carries the new wording and the CITS link.
- acceptance: pass 2026-12-04 (third pass, fresh Opus, VerifyViewport 1440 and 390, links clicked, every CITS and ToR statement matched to the two ITU pages; captures `scratchpad/about_*`). Its one code finding, the `/about/cits` route and `cits/2` each defined twice, became ISC-109: `MIX_ENV=test mix compile --force --warnings-as-errors` exited 1 before the fix and 0 after; `mix test` 110 pass. Also applied: process isolation now "makes it hard for a fault … to corrupt another", and CITS is spelled out the same way on both pages. Open for Duncan: the `#name-fits` reason ("keep running, recover by themselves") is mine, not his; the talk reference is still to add. Plan F5 accepted. CITS facts from the CITS page and the FG-TIDA ToR page, both read 2026-12-04.

- ISC-101..106 (2026-12-04): 6 new tests seen failing first (0/6), then `mix test` 108 pass; mutation: "Open Telecom Platform" added outside the history paragraph fails ISC-106, restored passes. VerifyViewport probe on /, /about, /howto, /bibliography: header not clipped, no sideways scroll at 1440 and 390, About in the header at 1440 only; footer v0.3.0. Captures `scratchpad/about/`. Gotcha (sharper): a running `mix phx.server` rewrites the dev `.app` from the mix.exs it loaded at start, so after a version bump stop the server, `MIX_ENV=dev mix compile --force`, then start it.

- ISC-97, 99, 100 (2026-12-04): new assertions seen failing first (5/8), then `mix test` 102 pass. VerifyViewport probe on /, /bibliography and the four how-to pages: title "FG-TIDA Terminology" at 1440 and "FG-TIDA" at 390, not clipped, no sideways scroll, footer v0.2.0; captures `scratchpad/acc2/`.

- ISC-92..98 (2026-12-04): `mix test` 100 pass (6 new in `test/site/howto_test.exs`); mutation: pointing the header link and the footer version link elsewhere fails ISC-93 and ISC-95 (4/6), restored 6/6. sobelow --exit medium, hex.audit, deps.audit clean; `scan-history.ts` 416 versions, 0 hits. Live on 127.0.0.1:4000: footer reads v0.2.0 on /, /bibliography, /terms/trust and the three how-to pages. Gotcha: bumping `version` in mix.exs does not rewrite the dev `.app` file, so the running site showed v0.1.0 until `MIX_ENV=dev mix compile --force` and a server restart. Plain `chrome --headless --window-size=390,…` lays out wider than 390 and clips; Interceptor VerifyViewport sets the width properly, so phone checks use it.

- ISC-86..91: `mix test` 94 pass (with TERMS_SOURCE and TERMS_MANIFEST_SOURCE); each new test seen failing under a mutation: one manifest word changed (ISC-89), the http check removed (ISC-90), the citation condition dropped (ISC-91), a manifest org swapped in data (ISC-87), the kind check disabled (ISC-88). `mix terms.validate` valid; re-import with `--force` gives no diff; hex.audit, deps.audit, sobelow --exit medium clean.

- ISC-1: `git log --oneline` on `main` (hashes changed 2026-12-02 when the 4 local commits took the no-reply author)
- ISC-34: after the key-style change, `mix terms.import --force`, `mix terms.validate` and all 52 tests pass; definition ids unchanged
- Code map for the closed criteria: `lib/fgtida_terminology/terms/{yaml_safe,yaml_emit,store,validator,rst,importer}.ex` and `lib/mix/tasks/terms.{validate,import}.ex` (F1, F2); `router.ex` CSP, `priv/static/theme.js` and `root.html.heex` (ISC-53); `scripts/scan-history.ts` (ISC-8); `scripts/import-idempotent.sh` (ISC-39); tests under `test/terms/` and `test/fgtida_terminology_web/`
- ISC-2/3/4: LICENSE (MIT, contributors), README IPR note, SECURITY.md committed in a2599cc
- ISC-5/6/7: `mix hex.audit`, `mix deps.audit`, `mix sobelow --exit medium` exit 0 (2026-12-02)
- ISC-8: `bun scripts/scan-history.ts` 0 hits on 152 file versions; a planted path, token and email gave 3 hits and exit 1
- ISC-9: `git ls-files '*.py' 'package-lock.json'` empty
- ISC-11..28, 48, 57: `mix test test/terms/validator_test.exs` and `yaml_test.exs` pass; ISC-18/28 seen failing with one attribution removed from trust.yaml
- ISC-27: `yaml_atoms_test.exs` — 200 unknown keys, 0 new atoms
- ISC-29..38, 49..52, 58, 59: `mix test test/terms/importer_test.exs` pass with TERMS_SOURCE; counts 13/6/89/22, 130 attribution pairs; ISC-31 seen failing on a one-word edit, ISC-38 on a dropped attribution
- ISC-39: `bash scripts/import-idempotent.sh` — no change
- ISC-43/53: `test/fgtida_terminology_web/security_headers_test.exs` pass; ISC-53 seen failing with 'unsafe-inline' added
- ISC-40: Interceptor test profile, typed "trust" into searchbox "Search terms": URL patched to `?q=trust`, 89 entries in 61 terms, "trust" first with 14 definitions; captures `.harness/evidence/search-trust-{1440,390}.png`, `term-trust-anchor-390.png`, `bibliography-1440.png`; `mix test --only isc:40` pass
- ISC-41..42, 60..65: `test/site/render_test.exs` and `test/site/pages_test.exs` pass (64 tests total); each seen failing under a one-line mutation of the code it guards (scratch mutate.ts run 2026-12-02), and the plural rule seen failing without `(?:e?s)?`
- ISC-44: `bun scripts/harness-pass.ts` exit 0: launch, ready, doctor, open, searchbox ref, type, live result, exact term first, attribution, teardown; evidence `.harness/evidence/harness-*.json`
- ISC-45, 54, 74..79, 84, 85: `test/report/report_test.exs` (13 tests) pass, 87 total; mutations seen failing: kind filter removed (ISC-76), missing citation filled (ISC-77), same-term order by string (ISC-85). Full run on committed data: 119 definitions at `contributed`, 77 sources, 4 reported "citation missing" ([b-ITU-T X.arch-design], [b-ITU-T Y.2702], [b-NIST], [b-OIX-TFIS]); `--status fg` exits 1 "no definitions at status fg".
- Phase 3 code map: `lib/fgtida_terminology/report.ex`, `lib/fgtida_terminology/report/render.ex`, `lib/mix/tasks/terms.report.ex`, `priv/report/{itu.lua,itu-print.css,reference.docx}`, `scripts/make-reference-docx.ts`.
- Phase 2 code map: `lib/fgtida_terminology/{catalog,search}.ex`, `lib/fgtida_terminology_web/{rst.ex,live/search_live.ex,controllers/term_controller.ex,controllers/term_html.ex,components/term_components.ex,components/layouts.ex}`, `assets/css/app.css`; commit d8d1c8b; audits and history scan (181 versions, 0 hits) clean after it

## Not yet specified

- fog: GitHub repo settings and CI criteria. They resolve once Duncan approves creating `sparrell/fgtida-terminology`.
- fog: Word styles for FG-TIDA. They depend on whether FG-TIDA has a reference .docx; until then the output uses pandoc's default style and is marked unstyled.
- Step 7's criteria are ISC-224..230 (step 4's are ISC-198..204, step 6's ISC-212..221).

## Articulation Log

### 2026-12-01 23:39 · restate
Shown: L3 + L2 (as of this block)
Principal: "yes"
Folded: nothing; direction confirmed. Before the build, compound criteria were split (ISC-48 to ISC-56 added) and entry kinds added for WG0-048 "Related provisions" and "(no definition)" entries (ISC-57 to ISC-59).
