# FG-TIDA terminology

Candidate terms, definitions and bibliography for the terminology Technical Report of the
ITU-T Focus Group on Trust and Identity for Humans and Agentic AI (FG-TIDA), kept as plain
YAML in git, with a read-only site to search and compare them and (coming) a generator for
the TR's terminology clause.

## Contributing

Contributions to the work of a Working Group are possible once a work item has been adopted by that Working Group and its official repository has been created. The instructions are in the contribution guide: https://fg-tida.github.io/.github/#existing

Anything you contribute is offered as input to the Working Group's work and may be incorporated into its deliverables. Participation follows the ITU-T and FG-TIDA participation, conduct, and IPR rules.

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

Statuses for `fgtida`: `contributed` → `wg0` → `fg`, plus `rejected`, `withdrawn` and
`superseded`, which stay in the record but are hidden by default and never reach a report.

## Commands

```
mix terms.validate                     # schema, ids, keys, statuses, attributions; non-zero on any problem
mix terms.import --from <dir>          # seed from submitted RST contributions (see below)
mix test                               # all checks; tests tagged :source need TERMS_SOURCE
```

`terms.import` reads `SUBMITTED.md` in the directory given and every listed package with a
`src/doc/chapters/02_definitions.rst`. Citations written as `[b-key]` use the package's
keyed bibliography; ITU-T Recommendations and ISO standards cited inline are keyed by rule;
everything else is keyed through the reviewed `import/<group>/keymap.yaml`. Any line it
cannot parse or key is listed and nothing is written. It refuses to overwrite existing data
unless `--force` is given, so it is for seeding, never for data the group has since edited.

## Requirements

Elixir 1.20 on Erlang/OTP 29 (see `.tool-versions`). No database.

## Security

See [SECURITY.md](SECURITY.md). Checks run before every push: `mix hex.audit`,
`mix deps.audit`, `mix sobelow --exit medium` and `bun scripts/scan-history.ts` (no secrets,
local paths or personal contact data anywhere in history). Sobelow's remaining low-confidence
findings are file reads in the import task, whose paths come from the operator's command line.

## License

MIT, see [LICENSE](LICENSE).
