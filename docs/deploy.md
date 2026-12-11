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

The one exception is a deploy, which is blue-green (`strategy = "bluegreen"` in
`fly.toml`, ISC-235): two machines exist for a short time, the old one serving until the
new one passes its health check. See "Later deploys".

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
| `PRIVACY_CONTACT` | secret | The address shown on the privacy note (`/privacy`) for questions, corrections and removal. Kept out of the repository; without it the page names the maintainer on GitHub. |
| `GITHUB_APP_ID` | secret | The number of the site's GitHub App (step 6). Set together with the key. |
| `GITHUB_APP_PRIVATE_KEY` | secret | The app's private key: PEM text, or one line of base64 of it. Used only to sign the short-lived request for a token limited to this repository. |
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

Every push to `main`, a merged pull request included, deploys by itself. The workflow is
`.github/workflows/deploy.yml`:

1. the test job runs the history scan and the whole test suite, on the same Elixir and
   Erlang as the image;
2. only if that passes, the deploy job runs `flyctl deploy --remote-only`, which builds the
   image on Fly's builders and deploys it blue-green.

A blue-green deploy (`[deploy] strategy = "bluegreen"` in `fly.toml`) goes like this:

1. Fly starts a second machine on the new release, beside the running one;
2. the old machine keeps serving until the new one passes the health check (`GET /about`);
3. Fly moves traffic to the new machine and destroys the old one.

So the site stays reachable through a deploy, and a release that cannot start never takes
traffic. Two machines exist for a short time, each with its own memory. An editor who was
sent a sign-in code just before the switch finds it refused on the new machine, and asks
for a new one.

The new machine starts with empty memory, so a deploy still ends every session: editors
sign in again. A merge during a working session signs every editor out.

Both of these were seen on a throwaway copy of the app on 2026-12-11 (issue 4):

- A release that fails its health check never takes traffic. Fly starts the new machine,
  waits, logs "Rolling back failed deployment", deletes the new machine and leaves the old
  one serving; a client asking for `/about` every second got 200 every time (198 of 198).
- An open page reconnects by itself. On a `/search` page with a search typed in, the
  LiveView socket closed when the old machine stopped and reopened within the same second,
  with no page reload; the search box and its results stayed as they were.

Blue-green needs the health check in `fly.toml` and cannot be used with a volume, so
neither may change without changing the strategy.

To see that a deploy failed no request, run `bun scripts/deploy-gap.ts` before pushing and
stop it (Ctrl-C) when the run is done. It asks for `/about` twice a second and exits 1 if
any answer was not 200.

Watch a run with `gh run watch`, or on the repository's Actions tab. A failed test job
means nothing was deployed. `fly status` should still show one machine.

### The deploy token

The workflow reads one GitHub Actions secret, `FLY_API_TOKEN`. It is a Fly deploy token
for this one app: it can deploy `fgtida-terms` and nothing else in the Fly account. Make
it and store it without it ever appearing on screen:

```sh
fly tokens create deploy -a fgtida-terms -n github-actions -x 8760h \
  | gh secret set FLY_API_TOKEN --repo sparrell/fgtida-terminology
```

It lasts one year; make a new one the same way before then. To cut it off at once,
`fly tokens list -a fgtida-terms` then `fly tokens revoke <id>`.

The repository is public, so the workflow is written to keep that token away from other
people's code: it starts on a push to `main` only (a pull request from a fork never runs
it), every action is pinned to a full commit, and the token is given to one step, after
the tests. Anyone who can push to `main` can deploy, so only maintainers may, and a pull
request that changes code or this workflow is read before it is merged. A site proposal
changes one file under `data/fgtida/terms/`.

By hand, from a checkout, `fly deploy` still works.

## Client IP and logs

Fly's proxy puts the client's address in `Fly-Client-IP`. Only that header is trusted, and
only in production (`config/prod.exs`); `X-Forwarded-For` never is. Every request log line
carries the IP. The app cannot change a log line once written: logs go to standard output,
which Fly keeps (ASVS V16.4.2). Read them with `fly logs`. Fly keeps logs only for a short
time; shipping them elsewhere is not decided yet (V16.4.3).

## Proposals on the live site

The image does not contain the `gh` command. In production the site opens pull requests as
its own GitHub App (threat model E1): it signs a nine-minute JWT with the app's private key
and exchanges it for an installation token asked for this repository only, with contents
write and pull-requests write only. Every call checks GitHub's certificate and host name.
Nothing logs the key, the JWT or a token.

The app is registered on GitHub with two repository permissions (Contents: read and write,
Pull requests: read and write), no webhook, and is installed on this repository only. Its
two secrets are set together, in a terminal, so the key is never in a chat or a file in git:

```sh
fly secrets set GITHUB_APP_ID=<the app's number> \
  GITHUB_APP_PRIVATE_KEY="$(base64 < <the downloaded .pem file> | tr -d '\n')"
```

`GITHUB_APP_PRIVATE_KEY` is the key's PEM text, or that text as one line of base64. With
neither secret set the site runs and refuses a proposal with a plain message. With one set
without the other, or a key that cannot be read, the site refuses to start and says which
setting is wrong, never the key. Rotate the key by generating a new one in the app's
settings, setting the secret again, and deleting the old key on GitHub.

Development and the tests need no app secret: locally the site uses the `gh` command.
