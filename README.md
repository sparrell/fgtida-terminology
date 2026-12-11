<p align="center">
  <img src="priv/static/images/fg-tida-logo.png" alt="FG-TIDA logo" width="96">
</p>

# FG-TIDA terminology

**The terminology of trust and identity for humans and agentic AI.**

Every candidate term and definition for the ITU-T Focus Group on Trust and Identity for Humans and Agentic AI (FG-TIDA), in one searchable place, with the Focus Group's own glossary generated from what WG0 approves.

**Status:** working prototype, run by a WG0 participant. The site is public as a preview at <https://terms.sfractal.com>. The plan is this public preview, then WG0 agreeing the process, then FG-TIDA forking the repository and running the site on its own domain. Everything here is a *candidate*: WG0 decides which definitions the Focus Group uses.

![Search for "trust": filters for status, source, standards body, document, contributor and contribution, with candidate definitions side by side](docs/images/search.png)

![The term page for "trust anchor": two definitions, from ITU-T X.1252 and X.509, each with its source, clause, status and contributor](docs/images/term.png)

## Features

- **Every term and every candidate definition.** 235 terms and 315 entries so far, each with its source text verbatim, its source and clause, who contributed it and in which contribution, and its status history.
- **Search and filters.** Full-text search, filtered by status, source, standards body, the FG-TIDA document a term is used in, contributor and contribution.
- **A page per term.** Its candidate definitions side by side. Terms mentioned inside a definition link to their own pages.
- **Bibliography.** Every cited source with its key (`b-...`), and the terms that cite it.
- **Usage.** Which FG-TIDA work products use each term.
- **Propose on the website.** Signed-in contributors propose a new or changed definition. The site checks it and opens a pull request here. Merged proposals become maintainer-approved, and WG0 then decides.
- **Documents for the Focus Group.** The Technical Report terms clause (every candidate) and the Technical Specification glossary (only what WG0 approved), as reStructuredText for the FG-TIDA spec template, Word and PDF.
- **Open about what it is built from.** An SBOM and an AIBOM (CycloneDX) for the site.

## How-to guides

The guides are pages on the website. Until it is public, these links show their source here on GitHub.

- [How to propose a new or changed term](lib/fgtida_terminology_web/controllers/howto_html/proposing_terms.html.heex)
- [Who can read, propose and approve](lib/fgtida_terminology_web/controllers/howto_html/access.html.heex)
- [How the search filters work](lib/fgtida_terminology_web/controllers/howto_html/filters.html.heex)
- [The two documents: Technical Report and Technical Specification](lib/fgtida_terminology_web/controllers/howto_html/tr_and_ts.html.heex)
- [How the site is versioned](lib/fgtida_terminology_web/controllers/howto_html/versioning.html.heex)
- [What the site is built from: the SBOM and AIBOM](lib/fgtida_terminology_web/controllers/howto_html/supply_chain.html.heex)
- [A definition's source in other languages (multilingual)](lib/fgtida_terminology_web/controllers/howto_html/multilingual.html.heex)

## Contributing

There are three kinds of contribution: to FG-TIDA's work in general, to the website and its tools, and to the terms themselves. Terms are best proposed through the website. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Code of conduct

Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md), the Contributor Covenant 2.1.

## Building and running

Commands, requirements, the data layout and the checks that run before every push are in [BUILDING.md](BUILDING.md).

## Security

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## License

MIT, see [LICENSE](LICENSE).
