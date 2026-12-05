# OWASP ASVS: status before going public

ISA ISC-56: before phase 5 ships, the OWASP ASVS checks pass at Level 1 for reading and
Level 2 for editing (sign-in and proposing). This file tracks that pass.

**State, 2026-12-05: chapter-level review done; the requirement-by-requirement pass against
the official ASVS 5.0 text is still to do.** ISC-56 stays open until it is done and every
Level 1 and Level 2 requirement that applies is marked here, with its evidence.

Status: ✅ met, with the test or file that shows it · 🟡 planned for a named phase 5 step ·
➖ not applicable (with the reason).

| Area | Status | Evidence or plan |
|---|---|---|
| Encoding and output (XSS) | ✅ | HEEx escaping; `rst.ex` escapes every segment and links only `http(s)` URLs; strict CSP with no inline script (security headers test). |
| Input validation and business logic | ✅ | Proposal limits and checks (ISC-161); validator refuses malformed data; approval only from a pull request that changed the entry's file (ISC-183). |
| Web frontend (CSP, framing, cookies) | ✅ | CSP with `frame-ancestors 'none'`, `form-action 'self'`; `SameSite=Lax` session cookie; HSTS comes with `force_ssl` in production (checked live in step 8). |
| File handling | ➖ | The site accepts no uploads. |
| Authentication | ✅ / 🟡 | Single-use 6-digit codes, 10 minutes, hashed, constant-time compare (ISC-152, 153); escalating lockout (ISC-184). Per-IP limits on sign-in: step 4. |
| Session management | ✅ | Renewed at sign-in, encrypted cookie, 12-hour limit enforced by the app and the browser (ISC-185), sign-out drops it (ISC-154). |
| Authorization | ✅ | `/propose` requires a listed editor (ISC-159); approval needs maintainer rights on GitHub (threat model E2). |
| Tokens, OAuth, OIDC | ➖ | None used. |
| Cryptography | ✅ | `:crypto.strong_rand_bytes` for codes; SHA-256 hash with constant-time compare; Phoenix's signed and encrypted cookies. |
| Secure communication | 🟡 | HTTPS only through `force_ssl`; TLS to the mail provider (`tls: :always`). Checked on the live domain in step 8. |
| Configuration and dependencies | ✅ / 🟡 | `mix hex.audit`, `mix deps.audit` and Sobelow clean (ISC-5, 6, 7); SBOM per release (ISC-10); secrets only from the environment. Production release config: step 4. |
| Data protection | ✅ | Editor list outside the repo; addresses never logged and not readable from the cookie (ISC-185, 186). |
| Logging and errors | ✅ | Auth events logged by name only (ISC-186); production shows no debug errors. |
| Anti-automation | 🟡 | Per-address code limits now; per-IP and per-editor rate limits in step 4 (threat model D1, D2). |
| Third-party integration (GitHub) | 🟡 | Argument-list `gh` calls now; a GitHub App with one repository's write rights in step 6 (threat model E1). |
