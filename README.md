# FG-TIDA terminology

Candidate terms, definitions and bibliography for the terminology Technical Report of the
ITU-T Focus Group on Trust and Identity for Humans and Agentic AI (FG-TIDA), kept as plain
YAML in git, with a site to search and compare them, sign in and propose changes, and generators for the
Technical Report's terminology clause and for the Technical Specification (the glossary).

## Contributing

There are three kinds of contribution. Pick the one that matches what you want to change.

### 1. To FG-TIDA or one of its Working Groups in general

Contributions to the work of a Working Group are possible once a work item has been adopted by that Working Group and its official repository has been created. The instructions are in the contribution guide: https://fg-tida.github.io/.github/#existing

Anything you contribute is offered as input to the Working Group's work and may be incorporated into its deliverables. Participation follows the ITU-T and FG-TIDA participation, conduct, and IPR rules.

Terminology is already an accepted work product, so terms and definitions do not go this way: use 3 below.

### 2. To the website and its tools

Changes to how the site, the generators or the checks work are ordinary contributions to this repository: open an issue, or a pull request against `main`. `mix test` must pass, and the checks under [Security](#security) run before every push.

### 3. Adding or changing terms and definitions

Every change to a term becomes a pull request against this repository, whichever way it starts. Merging it makes the entries maintainer-approved; WG0 then raises them to `wg0` at its next meeting. The full process is in the how-to page [How to propose a new or changed term](https://github.com/sparrell/fgtida-terminology/blob/main/lib/fgtida_terminology_web/controllers/howto_html/proposing_terms.html.heex).

- **3b, preferred: use the website.** Sign in, open *Propose a definition*, and fill in the term, the definition, its source and, if you like, the clause and a note. The site checks it against the rest of the data (term names, bibliography keys, inline references), writes the YAML, credits you, and opens the pull request for you. Who may sign in is on [Who can read, propose and approve](https://github.com/sparrell/fgtida-terminology/blob/main/lib/fgtida_terminology_web/controllers/howto_html/access.html.heex). The site is not public yet; until it is, these links show the how-to pages' source here on GitHub.
- **3a: a pull request by hand.** Edit or add files under [`data/fgtida/terms/`](data/fgtida/terms) yourself. You must keep each entry consistent with the other YAML files by hand: its `origin` must be a key in `data/fgtida/bibliography.yaml` (or `new`), every inline `[b-...]` reference must exist there, ids must be unique, and the entry needs its attribution and status history. Run `mix terms.validate` before opening the pull request.

## The data

```
data/<group>/group.yaml          status ladder, key prefix, output path
data/<group>/bibliography.yaml   sources, keyed b-...
data/<group>/terms/<slug>.yaml   one term and all its candidate entries
```

Each entry keeps the source text verbatim (with `(sic)` marks), its origin (`new` or a
bibliography key and clause), its status on the group's ladder, every attribution
(contributor, organization, date, contribution number) and its status history. Text fields
use reStructuredText inline markup, as FG-TIDA's spec-template does. Git history is the
audit trail.

Statuses for `fgtida`: `contributed` → `maintainer-approved` → `wg0` → `fg`, plus `rejected`, `withdrawn` and
`superseded`, which stay in the record but are hidden by default and never reach a report.

## Commands

```
mix terms.validate                     # schema, ids, keys, statuses, attributions; non-zero on any problem
mix terms.import --from <dir>          # seed from submitted RST contributions (see below)
mix terms.report --format docx,pdf     # the TR terms clause and bibliography (see below)
mix terms.spec --format docx,pdf       # the TS (glossary): only definitions at wg0 or fg
mix terms.usage                        # which terms each FG-TIDA work product uses
mix terms.approve_merged               # record maintainer approval for merged site proposals
mix test                               # all checks; tests tagged :source need TERMS_SOURCE
```

`terms.report` writes the terms clause and bibliography in ITU Technical Report style to the
group's `output_path` (or `--out DIR`):

- `02_definitions.rst` and `07_references.rst`, chapters that drop into an FG-TIDA
  `spec-template` repo, whose own build numbers the sections. Terms defined elsewhere carry
  their `[b-...]` key, terms defined in the report carry `[new]`, each numbered 3.1.n or
  3.2.n (`--clause N` for another clause number). The bibliography holds only the sources
  cited, ITU-T Recommendations first, then ISO and ISO/IEC, then the rest.
- `--format docx`: `terms-clause.docx`, made by pandoc with `priv/report/reference.docx`
  (ITU template look: A4, Times New Roman 12 pt, bibliography as hanging-indent "Reftext"
  paragraphs). Rebuild that file with `bun scripts/make-reference-docx.ts`.
- `--format pdf`: `terms-clause.pdf`, pandoc HTML printed by headless Chrome (set `CHROME`
  if it is not in the default place).

`--status` picks which definitions go in (default: the top of the ladder, `fg`; a comma
list such as `wg0,fg` works). Hidden statuses are refused, and a selection with no
definitions is an error rather than an empty clause. The output has no cover page and names
no editor. Needs pandoc 3.

`terms.import` reads `SUBMITTED.md` in the directory given and every listed package with a
`src/doc/chapters/02_definitions.rst`. Citations written as `[b-key]` use the package's
keyed bibliography; ITU-T Recommendations and ISO standards cited inline are keyed by rule;
everything else is keyed through the reviewed `import/<group>/keymap.yaml`. Any line it
cannot parse or key is listed and nothing is written. It refuses to overwrite existing data
unless `--force` is given, so it is for seeding, never for data the group has since edited.

## Requirements

Elixir 1.20 on Erlang/OTP 29 (see `.tool-versions`). No database. pandoc 3 and Chrome for
`terms.report --format docx|pdf`.

## Security

See [SECURITY.md](SECURITY.md). Checks run before every push: `mix hex.audit`,
`mix deps.audit`, `mix sobelow --exit medium` and `bun scripts/scan-history.ts` (no secrets,
local paths or personal contact data anywhere in history). Sobelow's remaining low-confidence
findings are file reads in the import task, whose paths come from the operator's command line.

## License

MIT, see [LICENSE](LICENSE).
