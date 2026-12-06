# Deploying the site

Phase 5 step 4 (ISA ISC-198..204). The site runs as **one machine on Fly.io** at
`terms.sfractal.com`, behind Fly's proxy, which holds the HTTPS certificate. It moves to an
FG-TIDA domain at handover.

## Why exactly one machine

Sign-in codes, sessions, lockouts and rate limits live in the machine's memory (threat
model E3). Two machines would each keep their own counts, and an editor could get a code
from one and be refused by the other. So:

- the first deploy is `fly deploy --ha=false`, which stops Fly adding its default second machine;
- `fly.toml` keeps the machine running when idle (`auto_stop_machines = "off"`, `min_machines_running = 1`);
- never run `fly scale count` above 1.

A restart or deploy ends every session and clears the counts. Editors sign in again.

## Settings

Plain settings are in `fly.toml` under `[env]`. Secrets are set with `fly secrets set` and
never written to a file in this repository (ASVS V13.3.1). Each secret does one job, so
one leaking does not expose the others (V13.3.2).

| Variable | Kind | What it does |
|---|---|---|
| `PHX_HOST` | env (`fly.toml`) | The site's host name, `terms.sfractal.com`. Used for links and the WebSocket origin check. Required. |
| `PORT` | env (`fly.toml`) | The port the app listens on inside the machine, `4000`. |
| `PHX_SERVER` | set by `bin/server` | Starts the web server in the release. Not set by hand. |
| `SECRET_KEY_BASE` | secret | Signs and encrypts the session cookie. Make one with `mix phx.gen.secret`. Changing it ends every session. |
| `SMTP_HOST` | secret | The mail server that sends sign-in codes (Postmark, step 5). |
| `SMTP_PORT` | secret | Its port; 587 if unset. |
| `SMTP_USERNAME` | secret | The mail account (for Postmark, a server API token). |
| `SMTP_PASSWORD` | secret | Its password (for Postmark, the same token). |
| `MAIL_FROM` | secret | The sender address on sign-in mail. Must be a verified sender at the mail service. |
| `FGTIDA_EDITORS_YAML` | secret | The editor list, as YAML (name, email, organization, role per editor). Kept as a secret so no address is in the image or the repository. A malformed list stops the app from starting. |
| `DNS_CLUSTER_QUERY` | not set | For clustering several machines. This site runs one, so it stays unset. |

Set the editor list from a file kept outside the repository:

```sh
fly secrets set FGTIDA_EDITORS_YAML="$(cat ~/.config/fgtida-terminology/editors.yaml)"
```

Changing a secret restarts the machine, which ends every session.

## First deploy

Needs: a Fly.io account with a payment card, `flyctl` installed and signed in, and access to
the DNS for `sfractal.com`.

```sh
fly apps create fgtida-terms            # the name in fly.toml; pick another if taken
fly secrets set SECRET_KEY_BASE="$(mix phx.gen.secret)" ...   # every secret above
fly deploy --ha=false
fly certs add terms.sfractal.com        # prints the DNS records to add
```

Add the DNS records `fly certs add` prints, then wait for `fly certs show terms.sfractal.com`
to report the certificate issued (Let's Encrypt, ASVS V12.2.2).

## Later deploys

```sh
fly deploy
```

`fly status` should show one machine. Step 7 runs this automatically when a pull request is
merged into `main`.

## Client IP and logs

Fly's proxy puts the client's address in `Fly-Client-IP`. Only that header is trusted, and
only in production (`config/prod.exs`); `X-Forwarded-For` never is. Every request log line
carries the IP. The app cannot change a log line once written: logs go to standard output,
which Fly keeps (ASVS V16.4.2). Read them with `fly logs`. Fly keeps logs only for a short
time; shipping them elsewhere is not decided yet (V16.4.3).

## Proposals on the live site

The image does not contain the `gh` command, so proposing a definition on the live site
does not work until step 6 replaces it with a GitHub App limited to this repository.
Reading and searching work from the first deploy.
