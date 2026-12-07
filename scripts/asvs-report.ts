// ISC-56: writes docs/asvs.md, marking every OWASP ASVS 5.0 Level 1 and Level 2
// requirement with a status and its evidence. It refuses to write the file if any such
// requirement has no entry below, or if an entry names a requirement that does not exist.
//
//   gh release download v5.0.0_release --repo OWASP/ASVS --pattern '*5.0.0_en.flat.json' --dir /tmp/asvs
//   bun scripts/asvs-report.ts /tmp/asvs/OWASP_Application_Security_Verification_Standard_5.0.0_en.flat.json
//
// Status: Y met · N not applicable · P planned for a named phase 5 step · A accepted by Duncan.
import { writeFileSync } from "node:fs";

type S = "Y" | "N" | "P" | "A";
const NA_CHAPTERS: Record<string, string> = {
  "OAuth and OIDC": "The site uses neither OAuth nor OIDC.",
  "Self-contained Tokens": "No JWTs or other self-contained tokens; the session is Phoenix's encrypted cookie.",
  WebRTC: "No WebRTC.",
};
const NOPW = "No passwords: sign-in is by an emailed one-time code.";
const NOUP = "The site accepts no file uploads.";

const st: Record<string, [S, string]> = {
  // V1 Encoding and Sanitization
  "V1.1.1": ["Y", "Plug decodes each request once, before the app sees it."],
  "V1.1.2": ["Y", "HEEx escapes at render; `rst.ex` escapes every segment as it builds HTML."],
  "V1.2.1": ["Y", "HEEx contextual escaping; `rst.ex` uses `html_escape` for text and attributes."],
  "V1.2.2": ["Y", "Links from text accept only http(s) URLs (`rst.ex`); internal links use verified routes."],
  "V1.2.3": ["Y", "No JavaScript is built from data; LiveView encodes its JSON."],
  "V1.2.4": ["N", "No database; data is YAML files in git."],
  "V1.2.5": ["Y", "`gh` and `git` run with argument lists, never a shell (threat model T4)."],
  "V1.2.6": ["N", "No LDAP."],
  "V1.2.7": ["N", "No XPath."],
  "V1.2.8": ["N", "No LaTeX; the TR/TS PDFs are built offline by maintainers, not by the site."],
  "V1.2.9": ["Y", "Term phrases are passed through `Regex.escape` (`Catalog.phrase_regex`)."],
  "V1.3.1": ["N", "No WYSIWYG or HTML input."],
  "V1.3.2": ["Y", "No eval of input; the only `Code.eval_file` reads `mix.lock` in the `mix bom` build task."],
  "V1.3.3": ["Y", "Lengths capped (term 200, definition 5000, clause 40, note 2000); file names are `[a-z0-9-]` slugs."],
  "V1.3.4": ["N", "No user-supplied SVG."],
  "V1.3.5": ["Y", "RST markup in definitions is rendered by our own escaping renderer (`rst.ex`); no raw HTML passes."],
  "V1.3.6": ["Y", "The server fetches no user-given URL; GitHub calls go to the configured repository only."],
  "V1.3.7": ["Y", "Templates are compiled HEEx; none is built from input."],
  "V1.3.8": ["N", "No JNDI."],
  "V1.3.9": ["N", "No memcache."],
  "V1.3.10": ["Y", "No format strings built from input."],
  "V1.3.11": ["Y", "Mail goes only to addresses on the editor list, with names from that list and a fixed subject."],
  "V1.4.1": ["Y", "Erlang/Elixir is memory-safe."],
  "V1.4.2": ["Y", "Erlang integers do not overflow."],
  "V1.4.3": ["Y", "Garbage-collected runtime; no manual memory."],
  "V1.5.1": ["N", "The site parses no XML."],
  "V1.5.2": ["Y", "Only Phoenix's signed and encrypted session cookie is deserialized; YAML loads without atoms (`YamlSafe`)."],
  // V2 Validation and Business Logic
  "V2.1.1": ["Y", "Proposal rules and limits are on `/howto/proposing-terms` (\"What the site checks\")."],
  "V2.1.2": ["Y", "Same page: a source is `new` or a bibliography key, and cited keys must exist."],
  "V2.1.3": ["Y", "Limits per editor and site-wide: same page and the threat model (S1, D1, D2)."],
  "V2.2.1": ["Y", "ISC-161: proposals are checked against fixed rules."],
  "V2.2.2": ["Y", "All checks run on the server (`Proposals.build`)."],
  "V2.2.3": ["Y", "Cited bibliography keys must exist; a duplicate definition is refused."],
  "V2.3.1": ["Y", "A code works only in the browser that asked for it (ISC-188)."],
  "V2.3.2": ["Y", "ISC-161, ISC-184."],
  "V2.3.3": ["Y", "A proposal that fails part-way deletes its branch (ISC-192); nothing reaches `main` without a merge."],
  "V2.3.4": ["N", "No limited-quantity resources."],
  "V2.4.1": ["Y", "Per-IP limit of 10 sign-in posts in 10 minutes; 10 proposals per editor and 20 per IP an hour; 429 with Retry-After (ISC-198, 199). Live since v0.11.0."],
  // V3 Web Frontend Security
  "V3.2.1": ["Y", "Correct content types and `nosniff` on every response (ISC-193)."],
  "V3.2.2": ["Y", "Text is rendered by HEEx on the server; no client script inserts data as HTML."],
  "V3.3.1": ["Y", "Production cookie is `Secure` with the `__Host-` prefix (ISC-187)."],
  "V3.3.2": ["Y", "`SameSite=Lax`."],
  "V3.3.3": ["Y", "ISC-187."],
  "V3.3.4": ["Y", "`HttpOnly` (Plug.Session default; seen on the live response)."],
  "V3.4.1": ["Y", "`force_ssl` sends HSTS with a one-year max age in production; seen on the live domain 2026-12-07 by `scripts/live-check.ts` (ISC-233)."],
  "V3.4.2": ["Y", "No CORS headers are sent."],
  "V3.4.3": ["Y", "Strict CSP on every response (ISC-193)."],
  "V3.4.4": ["Y", "ISC-193."],
  "V3.4.5": ["Y", "`strict-origin-when-cross-origin` on every response (ISC-193)."],
  "V3.4.6": ["Y", "`frame-ancestors 'none'` on every response (ISC-193)."],
  "V3.5.1": ["Y", "Phoenix CSRF tokens on every form."],
  "V3.5.2": ["N", "The site does not rely on CORS preflight."],
  "V3.5.3": ["Y", "Sign-in, proposing and sign-out are POST or DELETE."],
  "V3.5.4": ["Y", "The site has its own host, `terms.sfractal.com`."],
  "V3.5.5": ["N", "No postMessage."],
  "V3.7.1": ["Y", "Only current Phoenix LiveView JavaScript."],
  "V3.7.2": ["Y", "Redirects go only to the site's own paths."],
  // V4 API and Web Service
  "V4.1.1": ["Y", "Every body has a content type with charset."],
  "V4.1.2": ["Y", "Every endpoint is user-facing; all go to HTTPS."],
  "V4.1.3": ["Y", "Client IP only from Fly's `Fly-Client-IP`, never `X-Forwarded-For` (ISC-200); `force_ssl` rewrites on `X-Forwarded-Proto` from Fly's edge. Live: plain HTTP gets 301 to HTTPS, logs show the real client address."],
  "V4.2.1": ["Y", "Bandit and Fly's proxy parse HTTP/1.1 and HTTP/2 framing per spec."],
  "V4.3.1": ["N", "No GraphQL."],
  "V4.3.2": ["N", "No GraphQL."],
  "V4.4.1": ["Y", "LiveView's socket runs over the HTTPS origin (wss) in production."],
  "V4.4.2": ["Y", "Phoenix checks the socket Origin against the configured host in production; on the live domain another origin gets 403 (`scripts/live-check.ts`, ISC-233)."],
  "V4.4.3": ["Y", "The socket uses the normal session."],
  "V4.4.4": ["Y", "The socket session comes from the authenticated HTTPS session."],
  // V5 File Handling
  "V5.1.1": ["N", NOUP],
  "V5.2.1": ["N", NOUP],
  "V5.2.2": ["N", NOUP],
  "V5.2.3": ["N", NOUP],
  "V5.3.1": ["N", NOUP],
  "V5.3.2": ["Y", "File paths come from slugs of `[a-z0-9-]` (threat model T3)."],
  "V5.4.1": ["N", "No user-named downloads; the BOM files have fixed names."],
  "V5.4.2": ["N", "No user-named files are served."],
  "V5.4.3": ["N", NOUP],
  // V6 Authentication
  "V6.1.1": ["Y", "Threat model S1 and D1 document the code limits, lockouts and rate limits."],
  "V6.1.2": ["N", NOPW],
  "V6.1.3": ["Y", "One way in (emailed code), documented on `/howto/access` and in the threat model."],
  "V6.2.1": ["N", NOPW], "V6.2.2": ["N", NOPW], "V6.2.3": ["N", NOPW], "V6.2.4": ["N", NOPW],
  "V6.2.5": ["N", NOPW], "V6.2.6": ["N", NOPW], "V6.2.7": ["N", NOPW], "V6.2.8": ["N", NOPW],
  "V6.2.9": ["N", NOPW], "V6.2.10": ["N", NOPW], "V6.2.11": ["N", NOPW], "V6.2.12": ["N", NOPW],
  "V6.3.1": ["Y", "ISC-184 escalating lockout; per-IP limits added in step 4."],
  "V6.3.2": ["Y", "No default accounts; only people on the hand-kept list."],
  "V6.3.3": ["A", "Duncan, 2026-12-05: no MFA. Editors can only propose; nothing changes the record until a maintainer merges on GitHub."],
  "V6.3.4": ["Y", "No other pathway exists."],
  "V6.4.1": ["Y", "Codes from `:crypto.strong_rand_bytes`, valid 10 minutes."],
  "V6.4.2": ["Y", "No hints or secret questions."],
  "V6.4.3": ["N", NOPW],
  "V6.4.4": ["N", "No second factor (see V6.3.3)."],
  "V6.5.1": ["Y", "Codes are single use (ISC-153)."],
  "V6.5.2": ["N", "No stored lookup secrets; codes are short-lived out-of-band codes."],
  "V6.5.3": ["Y", "`:crypto.strong_rand_bytes`."],
  "V6.5.4": ["Y", "6 random digits."],
  "V6.5.5": ["Y", "10-minute lifetime."],
  "V6.6.1": ["N", "No phone or SMS codes."],
  "V6.6.2": ["Y", "Bound to the asking browser (ISC-188)."],
  "V6.6.3": ["Y", "ISC-184."],
  "V6.8.1": ["N", "No identity providers."],
  "V6.8.2": ["N", "No identity providers."],
  "V6.8.3": ["N", "No SAML."],
  "V6.8.4": ["N", "No identity providers."],
  // V7 Session Management
  "V7.1.1": ["Y", "12 h absolute, 2 h idle, documented in `CurrentEditor` and the threat model (S2)."],
  "V7.1.2": ["Y", "Any number of sessions per editor; signing out ends them all (threat model S2)."],
  "V7.1.3": ["N", "No federated sign-in."],
  "V7.2.1": ["Y", "The server checks the session on every request (`CurrentEditor`)."],
  "V7.2.2": ["Y", "Session cookies are made per sign-in."],
  "V7.2.3": ["N", "No reference tokens; the session is a signed and encrypted cookie."],
  "V7.2.4": ["Y", "The session is renewed at sign-in."],
  "V7.3.1": ["Y", "2 h idle limit (ISC-189)."],
  "V7.3.2": ["Y", "12 h absolute limit (ISC-185)."],
  "V7.4.1": ["Y", "Sign-out ends every copy of the session (ISC-189)."],
  "V7.4.2": ["Y", "Removing someone from the list ends their access at the next request (ISC-154)."],
  "V7.4.3": ["N", "No authentication factor can be changed in the site."],
  "V7.4.4": ["Y", "Sign out is in the header on every page."],
  "V7.4.5": ["Y", "A maintainer removes an editor from the list (ends theirs) or restarts the app (ends all)."],
  "V7.5.1": ["N", "No account attributes can be changed in the site."],
  "V7.5.2": ["A", "Duncan, 2026-12-05: no list of active sessions; signing out ends them all."],
  "V7.6.1": ["N", "No identity providers."],
  "V7.6.2": ["Y", "A session starts only when the person types the code."],
  // V8 Authorization
  "V8.1.1": ["Y", "`/howto/access`: read for all, propose for listed editors, approve by maintainers."],
  "V8.1.2": ["N", "No field-level permissions."],
  "V8.2.1": ["Y", "`/propose` requires a listed editor (ISC-159)."],
  "V8.2.2": ["Y", "All data is public to read; changes go only through reviewed pull requests."],
  "V8.2.3": ["N", "No field-level permissions."],
  "V8.3.1": ["Y", "Checked on the server on every request."],
  "V8.4.1": ["N", "Single tenant."],
  // V11 Cryptography
  "V11.1.1": ["Y", "Key policy below: `SECRET_KEY_BASE` lives only in Fly secrets, rotated on compromise or handover."],
  "V11.1.2": ["Y", "Crypto inventory below."],
  "V11.2.1": ["Y", "Erlang `:crypto` (OpenSSL) and `Plug.Crypto`."],
  "V11.2.2": ["Y", "Code hashing is one function; cookie crypto is Plug's, configured in one place."],
  "V11.2.3": ["Y", "AES-256-GCM cookies, SHA-256 hashes, a 64-byte secret key base."],
  "V11.3.1": ["Y", "No ECB or weak padding."],
  "V11.3.2": ["Y", "AES-GCM (Plug.Crypto.MessageEncryptor)."],
  "V11.3.3": ["Y", "Authenticated encryption (GCM) plus signing."],
  "V11.4.1": ["Y", "SHA-256 only."],
  "V11.4.2": ["N", NOPW],
  "V11.4.3": ["Y", "SHA-256 and HMAC-SHA-256."],
  "V11.4.4": ["N", NOPW],
  "V11.5.1": ["Y", "`:crypto.strong_rand_bytes` for codes, browser bindings and the run id."],
  "V11.6.1": ["N", "The site generates no keys or signatures of its own."],
  // V12 Secure Communication
  "V12.1.1": ["Y", "On the live domain (Fly's edge) SSL 3.0, TLS 1.0 and TLS 1.1 are refused; TLS 1.2 and 1.3 are accepted. Checked 2026-12-07 by `scripts/tls-probe.ts` (ISC-231)."],
  "V12.1.2": ["Y", "The live domain accepts six suites, all ECDHE with AES-GCM or ChaCha20-Poly1305 (three in TLS 1.2, three in TLS 1.3), and refuses the 43 other suites offered: CBC, RC4, 3DES, NULL, EXPORT, anonymous and plain RSA. Checked 2026-12-07 by `scripts/tls-probe.ts` (ISC-232)."],
  "V12.1.3": ["N", "No mTLS."],
  "V12.2.1": ["Y", "`force_ssl` redirects to HTTPS; on the live domain plain HTTP gets a 301 (`scripts/live-check.ts`, ISC-233)."],
  "V12.2.2": ["Y", "Fly's Let's Encrypt certificate for `terms.sfractal.com`, issued 2026-12-06, expires 2027-03-06."],
  "V12.3.1": ["Y", "Outbound to GitHub over HTTPS; to the mail server over TLS (`tls: :always`)."],
  "V12.3.2": ["Y", "The mail client checks the certificate and host name (ISC-194); `gh` verifies by default."],
  "V12.3.3": ["Y", "Fly's proxy reaches the app over Fly's encrypted private network."],
  "V12.3.4": ["N", "No internal services with their own certificates."],
  // V13 Configuration
  "V13.1.1": ["Y", "Threat model, data flow: GitHub API, mail provider, Fly proxy."],
  "V13.2.1": ["N", "No backend components besides the two outside services."],
  "V13.2.2": ["Y", "The site reaches GitHub as a GitHub App installed on this repository only; each installation token is asked for this repository with contents and pull-requests write only (ISC-212, ISC-213)."],
  "V13.2.3": ["Y", "No default credentials; all come from the environment."],
  "V13.2.4": ["Y", "The app calls only the configured repository and mail host."],
  "V13.2.5": ["Y", "Same: outbound targets are fixed in configuration."],
  "V13.3.1": ["Y", "Secrets only in Fly secrets (`fly secrets list`: SECRET_KEY_BASE, SMTP_*, MAIL_FROM); none in the repository or `fly.toml` (ISC-203)."],
  "V13.3.2": ["Y", "Each secret does one thing: the mail token sends mail, the session key signs cookies, the GitHub App key can only mint tokens for this repository with two write permissions (ISC-213, ISC-204)."],
  "V13.4.1": ["Y", "`.dockerignore` keeps out `.git`; the built image has no `/app/.git` (ISC-202)."],
  "V13.4.2": ["Y", "Production config has no debug errors or code reloading."],
  "V13.4.3": ["Y", "`Plug.Static` serves no directory listings."],
  "V13.4.4": ["Y", "No route accepts TRACE; in production it gets 404 (Phoenix NoRouteError)."],
  "V13.4.5": ["Y", "LiveDashboard and the dev mailbox exist only in dev."],
  // V14 Data Protection
  "V14.1.1": ["Y", "Threat model, assets: editor list, codes and sessions, credentials are sensitive; term data is public."],
  "V14.1.2": ["Y", "Protection per class below."],
  "V14.2.1": ["Y", "Addresses and codes travel only in POST bodies."],
  "V14.2.2": ["Y", "`no-store` on signed-in and sign-in pages (ISC-190)."],
  "V14.2.3": ["Y", "No trackers or third-party scripts (CSP `'self'` only)."],
  "V14.2.4": ["Y", "Protection per class below."],
  "V14.3.1": ["Y", "Sign-out sends `Clear-Site-Data` (ISC-195)."],
  "V14.3.2": ["Y", "ISC-190."],
  "V14.3.3": ["Y", "The cookie is encrypted (ISC-185); local storage holds only the theme choice."],
  // V15 Secure Coding and Architecture
  "V15.1.1": ["Y", "`SECURITY.md`: fix times by severity."],
  "V15.1.2": ["Y", "SBOM in CycloneDX and SPDX, committed with each release (ISC-10, ISC-112)."],
  "V15.1.3": ["Y", "Below: search and page rendering are the only heavy paths; TR/TS builds run offline."],
  "V15.2.1": ["Y", "`mix hex.audit` and `mix deps.audit` clean (ISC-5, ISC-6), run by every `mix bom`."],
  "V15.2.2": ["Y", "Search input is capped; the term catalog is built once and cached."],
  "V15.2.3": ["Y", "Dev routes and dashboards are compiled out of production."],
  "V15.3.1": ["Y", "Pages show public term data only; editor addresses are never rendered."],
  "V15.3.2": ["Y", "GitHub and mail calls follow no redirects to user-given places."],
  "V15.3.3": ["Y", "A proposal entry is built field by field (`Proposals.build`)."],
  "V15.3.4": ["Y", "Client IP only from Fly's `Fly-Client-IP`; a non-IP value is ignored (ISC-200). Live logs show the real client address."],
  "V15.3.5": ["Y", "Pattern matching and guards on types throughout."],
  "V15.3.6": ["Y", "No custom JavaScript logic beyond LiveView and the theme switch."],
  "V15.3.7": ["Y", "Parameters are read as maps with expected keys; anything else is refused."],
  // V16 Security Logging and Error Handling
  "V16.1.1": ["Y", "Log inventory below."],
  "V16.2.1": ["Y", "Request id, UTC time, client IP and editor name on every log line (ISC-200). Live in Fly logs since v0.11.0."],
  "V16.2.2": ["Y", "UTC (ISC-197)."],
  "V16.2.3": ["Y", "Logs go only to standard output, collected by Fly."],
  "V16.2.4": ["Y", "Elixir Logger's line format."],
  "V16.2.5": ["Y", "`email` and `code` are filtered; auth logs carry names only (ISC-186)."],
  "V16.3.1": ["Y", "ISC-186."],
  "V16.3.2": ["Y", "ISC-191."],
  "V16.3.3": ["Y", "Lockouts, failed codes and refusals are logged (ISC-184, 186, 191); CSRF failures logged with path and client IP and still 403 (ISC-201). Live probe 2026-12-06: POST /signin with no token gave 403 and a `refused:` warning in Fly logs."],
  "V16.3.4": ["Y", "Crashes are logged by Phoenix; failed code mail is logged (ISC-196)."],
  "V16.4.1": ["Y", "Logged values come from the editor list or the request path, which cannot hold a raw newline."],
  "V16.4.2": ["Y", "Logs go to Fly's log store, outside the app machine; the app cannot change a line once written, and reading them needs the Fly account."],
  "V16.4.3": ["A", "Duncan, 2026-12-06: logs stay on Fly only for now. Shipping them to whatever log system ITU uses is a feature for after the handover."],
  "V16.5.1": ["Y", "Production shows Phoenix's generic error pages."],
  "V16.5.2": ["Y", "If GitHub or mail fails, the user sees a plain message and nothing changes."],
  "V16.5.3": ["Y", "Any failed session check means signed out; a missing editor list means nobody can sign in."],
};

const file = process.argv[2];
if (!file) throw new Error("usage: bun scripts/asvs-report.ts <ASVS 5.0 flat.json>");
const reqs: any[] = (await Bun.file(file).json()).requirements;
const l12 = reqs.filter((r) => +r.L <= 2);
const ids = new Set(l12.map((r) => r.req_id));
const missing = l12.filter((r) => !NA_CHAPTERS[r.chapter_name] && !st[r.req_id]).map((r) => r.req_id);
const unknown = Object.keys(st).filter((id) => !ids.has(id));
if (missing.length || unknown.length) {
  console.error(`missing: ${missing.join(" ")}\nunknown: ${unknown.join(" ")}`);
  process.exit(1);
}

const mark: Record<S, string> = { Y: "✅", N: "➖", P: "🟡", A: "⚪" };
const count: Record<S, number> = { Y: 0, N: 0, P: 0, A: 0 };
let body = "";
let chapter = "";
for (const r of l12) {
  if (r.chapter_name !== chapter) {
    chapter = r.chapter_name;
    body += `\n### ${r.chapter_id} ${chapter}\n\n`;
    if (NA_CHAPTERS[chapter]) {
      const n = l12.filter((x) => x.chapter_name === chapter).length;
      count.N += n;
      body += `➖ All ${n} requirements: ${NA_CHAPTERS[chapter]}\n`;
      continue;
    }
    body += "| Req | L | | Evidence |\n|---|---|---|---|\n";
  }
  if (NA_CHAPTERS[chapter]) continue;
  const [s, ev] = st[r.req_id];
  count[s]++;
  body += `| ${r.req_id} | ${r.L} | ${mark[s]} | ${ev} |\n`;
}

const doc = `# OWASP ASVS 5.0: Level 1 and 2 status

ISA ISC-56: before phase 5 ships, the OWASP ASVS checks pass at Level 1 for reading and
Level 2 for editing. Every Level 1 and Level 2 requirement of ASVS 5.0.0 is marked below.
Generated by \`scripts/asvs-report.ts\` from the official requirement list; it refuses to
write this file if any requirement is unmarked.

**${l12.length} requirements:** ✅ ${count.Y} met · ➖ ${count.N} not applicable · 🟡 ${count.P} planned for a
named phase 5 step · ⚪ ${count.A} accepted by Duncan. ISC-56 closes when no 🟡 remains.
Step 8 checked the live site on 2026-12-07 (\`scripts/tls-probe.ts\`, \`scripts/live-check.ts\`).

## Policies the requirements ask for

**Sensitive data and its protection (V14.1, V14.2.4).** Editor list (names, addresses,
roles): kept outside the repository, never logged or rendered, not readable from the
cookie. Sign-in codes: hashed in memory only, single use, 10 minutes, never logged. Session:
encrypted cookie, 12 h absolute, 2 h idle. GitHub and mail credentials and
\`SECRET_KEY_BASE\`: environment only (Fly secrets). Term data and the bibliography: public.

**Keys and crypto inventory (V11.1).** \`SECRET_KEY_BASE\` (64 bytes; signs and, with
AES-256-GCM, encrypts the session cookie): generated with \`mix phx.gen.secret\`, kept in
Fly secrets, rotated on suspected compromise and at handover; rotating it signs everyone
out. Signing and encryption salts in \`endpoint.ex\` are not secrets. Sign-in code hashes:
SHA-256. Random values: \`:crypto.strong_rand_bytes\`. TLS: Fly's edge certificate for the
site; the mail provider's certificate, checked by the mailer (ISC-194).

**Heavy functions (V15.1.3).** Search runs over a cached in-memory catalog with the query
capped; term pages are rendered from the same cache. TR and TS documents are built by
maintainers offline, never by the site.

**Log inventory (V16.1.1).** The app writes to standard output only, collected by Fly:
each request (method, path, status, time, request id), sign-in successes, failures and
lockouts by editor name, refused access to editors-only pages, failed code mail, and
crashes. Never logged: addresses, codes, session contents.
${body}`;

writeFileSync("docs/asvs.md", doc);
console.log(`docs/asvs.md: ${l12.length} requirements, Y ${count.Y} N ${count.N} P ${count.P} A ${count.A}`);
