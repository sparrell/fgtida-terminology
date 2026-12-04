# Contributing to FG-TIDA terminology

There are three kinds of contribution. Pick the one that matches what you want to change.

### 1. To FG-TIDA or one of its Working Groups in general

Contributions to the work of a Working Group are possible once a work item has been adopted by that Working Group and its official repository has been created. The instructions are in the contribution guide: https://fg-tida.github.io/.github/#existing

Anything you contribute is offered as input to the Working Group's work and may be incorporated into its deliverables. Participation follows the ITU-T and FG-TIDA participation, conduct, and IPR rules.

Terminology is already an accepted work product, so terms and definitions do not go this way: use 3 below.

### 2. To the website and its tools

Changes to how the site, the generators or the checks work are ordinary contributions to this repository: open an issue, or a pull request against `main`. `mix test` must pass, and the checks in [BUILDING.md](BUILDING.md#security) run before every push.

### 3. Adding or changing terms and definitions

Every change to a term becomes a pull request against this repository, whichever way it starts. Merging it makes the entries maintainer-approved; WG0 then raises them to `wg0` at its next meeting. The full process is in the how-to page [How to propose a new or changed term](https://github.com/sparrell/fgtida-terminology/blob/main/lib/fgtida_terminology_web/controllers/howto_html/proposing_terms.html.heex).

- **3b, preferred: use the website.** Sign in to the FG-TIDA Terminology website with your email address and a one-time code it emails you (there is no password, and no GitHub account is needed), then open *Contribute term[src]:definition* (in the menu at the top of every page), and fill in the term, the definition, its source and, if you like, the clause and a note. The site checks it against the rest of the data (term names, bibliography keys, inline references), writes the YAML, credits you, and opens the pull request for you. Who may sign in is on [Who can read, propose and approve](https://github.com/sparrell/fgtida-terminology/blob/main/lib/fgtida_terminology_web/controllers/howto_html/access.html.heex). The site is not public yet; until it is, these links show the how-to pages' source here on GitHub.
- **3a: a pull request by hand.** Edit or add files under [`data/fgtida/terms/`](data/fgtida/terms) yourself. You must keep each entry consistent with the other YAML files by hand: its `origin` must be a key in `data/fgtida/bibliography.yaml` (or `new`), every inline `[b-...]` reference must exist there, ids must be unique, and the entry needs its attribution and status history. Run `mix terms.validate` before opening the pull request.

Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).
