# Security policy

## Reporting a vulnerability

Please report security problems privately through GitHub's private vulnerability reporting
("Report a vulnerability" on this repository's Security tab). Do not open a public issue.

Include what you found, how to reproduce it, and the impact you expect. You will get an
acknowledgement within seven days and a fix or a plan within thirty.

## How fast fixes come

For a vulnerability in this code or in a dependency (found by a report, `mix hex.audit`
or `mix deps.audit`): critical within 7 days, high within 30, medium within 90, low with
the next release. A release is not cut while either audit reports anything.

## Scope

- The site, the import and validation tasks, and the report generator in this repository.
- The data files: anything in `data/` that executes, injects markup into the site, or
  leaks personal data beyond contributor names and organizations.

## What the project does

- Dependencies are pinned in `mix.lock` and checked with `mix hex.audit` and `mix deps.audit`.
- `sobelow` scans the Phoenix code; medium and higher findings fail the check.
- YAML is parsed without creating atoms, with size and depth limits.
- Definition text is treated as untrusted and rendered as escaped HTML.
- The site sends a strict Content-Security-Policy with no inline script.
- No secrets, tokens, local paths, email addresses or phone numbers are kept in the
  repository or its history; a scan checks this before every push.
