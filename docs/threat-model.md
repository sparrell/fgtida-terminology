# Threat model: the editor flow (STRIDE)

Written 2026-12-05 for phase 5 (ISA ISC-47), before the site goes public. It covers how
someone signs in, proposes a definition, and how that proposal becomes approved data.
Reading the site is public and holds nothing secret; it is in scope only where it can be
used to reach the editor flow or take the site down.

Planned deployment (decided 2026-12-05): one Fly.io machine behind Fly's proxy, at
`terms.sfractal.com`, HTTPS only.

## What we protect

| Asset | Why it matters |
|---|---|
| The term data in git (`data/fgtida/`) | It is the record WG0 decides from. A wrong status or a lost contributor misleads the group. |
| Contributor attribution | Must never be lost or forged (a standing rule of the group's work). |
| The editor list (names, addresses, roles) | Personal data; also decides who may propose. Lives outside the repo. |
| Sign-in codes and sessions | Whoever holds one acts as that editor. |
| The site's GitHub credential | It can write to the repository. |
| SMTP credentials | Could send mail as the site. |

## Data flow and trust boundaries

```
 browser ──HTTPS──▶ Fly proxy ──▶ Phoenix app ──SMTP/TLS──▶ mail provider ──▶ editor's inbox
                                     │
                                     ├── reads editor list (file on the machine, outside the repo)
                                     ├── reads term data (shipped in the release)
                                     └──HTTPS──▶ GitHub API (branch, file, pull request)
                                                     │
 maintainer ── reviews and merges on GitHub ◀────────┘
 maintainer ── runs `mix terms.approve_merged` locally, commits the status change
```

Boundaries: (1) the internet to the app, (2) the app to GitHub, (3) the app to the mail
provider, (4) GitHub to a maintainer's machine when approvals are recorded.

## Threats and what answers them

Status: ✅ in place and tested · 🟡 planned for a named phase 5 step · ⚪ accepted.

### Spoofing

| # | Threat | Answer | Status |
|---|---|---|---|
| S1 | Someone guesses a 6-digit code for an editor's address. | Codes are single-use, last 10 minutes, are stored only as a hash and compared in constant time. Five wrong codes lock the address for 15 minutes; each further lockout within 24 hours is four times longer (1 h, 4 h, capped at 24 h), holding guessing to a few dozen tries a day (ISC-184). | ✅ |
| S2 | A stolen or old session cookie is reused. | The cookie is signed and encrypted, the browser drops it after 12 hours, and the app also refuses a sign-in older than 12 hours (ISC-185). The session is renewed at sign-in (no fixation), and sign-out drops it. Removing someone from the editor list ends their access at their next request. | ✅ |
| S3 | Cross-site request forgery makes a signed-in editor propose something. | Phoenix CSRF tokens on every form, `SameSite=Lax` cookie, `form-action 'self'` in the CSP. | ✅ |
| S4 | Someone reads an editor's mailbox. | Out of the site's reach. The code alone is not enough after 10 minutes or after one use. | ⚪ |

### Tampering

| # | Threat | Answer | Status |
|---|---|---|---|
| T1 | A proposer hides a marker in the term name so a merge approves someone else's entry. Found in this review: the old body put the term before the marker, and the marker is an HTML comment, invisible to the maintainer reviewing on GitHub. | The marker now comes first in the body, and `approve_merged` approves an entry only from a merged pull request that changed that entry's own term file (ISC-183). | ✅ |
| T2 | A proposal rewrites other entries in the term file. | The file is rebuilt from `main` with one new entry appended, and the writer re-encodes every committed file byte for byte, so the pull request diff shows only the new entry (ISC-160). The maintainer reviews that diff before merging. | ✅ |
| T3 | Path traversal through the term name. | The file name is a slug of `[a-z0-9-]` only. | ✅ |
| T4 | Injection into the `gh` call. | `gh` is run with argument lists, never a shell; user text goes through `-f` (raw string), never `-F`. | ✅ |
| T5 | Malicious YAML in a term file (from a hand-made pull request). | YAML is loaded without creating atoms; the validator refuses anything malformed, and maintainers review every pull request. | ✅ |
| T6 | Stored cross-site scripting through definition text. | HEEx escapes all output; RST inline markup is rendered by our own code to escaped HTML; the CSP allows no inline script and nothing from other origins. | ✅ |

### Repudiation

| # | Threat | Answer | Status |
|---|---|---|---|
| R1 | An editor denies having proposed something. | The proposal records the signed-in editor's name and organization in the data and the pull request body; GitHub keeps the history. | ✅ |
| R2 | Sign-in abuse goes unseen. | Sign-in successes, failures and lockouts are logged by editor name, never by address or code (ISC-186). | ✅ |
| R3 | Every pull request shows the site's GitHub identity, not the person. | Attribution is in the data itself (contributor, organization, date), which is the record that counts. | ✅ |

### Information disclosure

| # | Threat | Answer | Status |
|---|---|---|---|
| I1 | Editor addresses leak from the cookie. | The session cookie is encrypted (ISC-185). | ✅ |
| I2 | Codes or addresses leak through logs. | `code` and `email` are filtered parameters; auth events log names only (ISC-153, ISC-186). | ✅ |
| I3 | Someone learns whether an address is on the editor list. | The reply is the same either way. Mail is sent only for listed addresses, so response timing can differ slightly. The list is small and its members are named in WG0 anyway, and knowing an address is listed does not get anyone in. | ⚪ |
| I4 | Secrets end up in the repository. | Secrets come only from the environment at run time (`config/runtime.exs`); the history scan (ISC-8) runs over every commit. | ✅ |
| I5 | Dev-only routes (`/dev/mailbox`, LiveDashboard) are reachable in production. | They are compiled in only when `dev_routes` is set, which only `config/dev.exs` does. | ✅ |

### Denial of service

| # | Threat | Answer | Status |
|---|---|---|---|
| D1 | Floods of sign-in requests make the site mail an editor over and over. | At most one code a minute per address, and at most 10 sign-in posts per client IP in 10 minutes, counted on Fly's client-IP header; the next gets 429 (ISC-198, ISC-200). | ✅ |
| D2 | A signed-in editor floods proposals, each opening a pull request. | Field length limits, and at most 10 proposals an hour per editor and 20 per client IP; the next gets 429 and opens no pull request (ISC-199). | ✅ |
| D3 | Large request bodies. | Plug's parser limits; definition 5000 characters, note 2000. | ✅ |
| D4 | Lockout used to keep a real editor out. | An attacker can lock an address by guessing. The editor can still use GitHub (route 3a) and a maintainer can clear it by restarting the app. | ⚪ |

### Elevation of privilege

| # | Threat | Answer | Status |
|---|---|---|---|
| E1 | The site's GitHub credential can do more than open proposals. | In production the credential is a GitHub App installed on this one repository. Each token is asked for this repository with contents and pull-request write only, and lasts an hour, so a compromised site cannot touch other repositories or settings. The key is a Fly secret and is never logged (ISC-212 to ISC-216). Development still uses the maintainer's own `gh` login. | ✅ |
| E2 | A proposer approves their own entry. | Only a merge on GitHub (maintainer permission) and `approve_merged`, run by a maintainer, move an entry past contributed; wg0 and fg only by a WG0 or FG decision recorded in the data. | ✅ |
| E3 | Sign-in state is in one machine's memory, so two machines would each keep their own counts. | `fly.toml` runs exactly one machine that never stops for idle (ISC-203); `fly status` showed one machine on 2026-12-07. A deploy is blue-green (ISC-235), so two machines exist for a short time: the old one takes the traffic until the new one is healthy, then the new one does. Accepted: a deploy already emptied the codes, sessions and counts, so the overlap adds only that a code sent just before the switch must be asked for again. | ✅ |
| E4 | The deploy workflow is made to run someone else's code, or its Fly token is taken, and an attacker deploys their own site. | The workflow (`.github/workflows/deploy.yml`) starts on a push to `main` only, so a fork's pull request never runs beside the token; every action is pinned to a full commit; its GitHub token is `contents: read`; `FLY_API_TOKEN` is a Fly deploy token for this one app, given to one step after the tests pass (ISC-224 to ISC-228). What is left: whoever can push to `main` can deploy, so `main` is for maintainers and code pull requests are read before merging. | ✅ |

## What was open before going public, now closed

- D1, D2, E3: rate limits and one machine, built in step 4 (ISC-198, ISC-199, ISC-203).
- HTTPS and HSTS on the real domain: built in step 4, checked on the live domain in step 8 on 2026-12-07 by `scripts/tls-probe.ts` and `scripts/live-check.ts` (ISC-231 to ISC-233).
- The OWASP ASVS pass (ISC-56): `docs/asvs.md`, with no requirement left planned.
