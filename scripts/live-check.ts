#!/usr/bin/env bun
// Checks on the live domain that only the live domain can answer (ISA ISC-233; the live
// half of ASVS V3.4.1, V4.4.2 and V12.2.1): HSTS, the HTTP to HTTPS redirect, the
// WebSocket origin check and the session cookie's flags. Reads only; sends no form.
//
// Usage: bun scripts/live-check.ts [host]      exit 0 when every check passes.

import { connect } from "node:tls";
import { randomBytes } from "node:crypto";

const host = process.argv[2] ?? "terms.sfractal.com";
const results: [boolean, string][] = [];
const check = (ok: boolean, what: string) => results.push([ok, what]);

// 1. HSTS for at least a year, and the other headers every page carries.
const home = await fetch(`https://${host}/`, { redirect: "manual" });
const hsts = home.headers.get("strict-transport-security") ?? "";
const maxAge = Number(/max-age=(\d+)/.exec(hsts)?.[1] ?? 0);
check(home.status === 200, `GET / over HTTPS answers 200 (got ${home.status})`);
check(maxAge >= 31_536_000, `HSTS max-age is at least one year (got "${hsts}")`);
check(home.headers.get("x-content-type-options") === "nosniff", "X-Content-Type-Options is nosniff");
const csp = home.headers.get("content-security-policy") ?? "";
check(/default-src 'self'/.test(csp) && /frame-ancestors 'none'/.test(csp), "CSP is 'self' only and forbids framing");
check(!/unsafe-inline|unsafe-eval/.test(csp), "CSP allows no inline or eval script");

// 2. Plain HTTP is redirected, permanently, to the same host over HTTPS.
const plain = await fetch(`http://${host}/`, { redirect: "manual" });
check(
  plain.status === 301 && plain.headers.get("location") === `https://${host}/`,
  `plain HTTP redirects 301 to https://${host}/ (got ${plain.status} ${plain.headers.get("location")})`,
);

// 3. The session cookie: __Host- prefix, Secure, HttpOnly, SameSite=Lax; sign-in is not cached.
const signin = await fetch(`https://${host}/signin`, { redirect: "manual" });
const cookie = signin.headers.getSetCookie().find((c) => c.includes("session")) ?? "";
const flags = cookie.replace(/=[^;]*/, "=[value]");
check(cookie.startsWith("__Host-"), `session cookie has the __Host- prefix (${flags})`);
check(/;\s*secure/i.test(cookie), "session cookie is Secure");
check(/;\s*httponly/i.test(cookie), "session cookie is HttpOnly");
check(/;\s*samesite=lax/i.test(cookie), "session cookie is SameSite=Lax");
check(signin.headers.get("cache-control") === "no-store", "the sign-in page is no-store");

// 4. The LiveView socket takes an upgrade from this origin and refuses another one.
function upgrade(origin: string): Promise<number> {
  return new Promise((resolve) => {
    const sock = connect({ host, port: 443, servername: host, ALPNProtocols: ["http/1.1"] }, () => {
      sock.write(
        `GET /live/websocket?vsn=2.0.0 HTTP/1.1\r\nHost: ${host}\r\nConnection: Upgrade\r\n` +
          `Upgrade: websocket\r\nSec-WebSocket-Version: 13\r\n` +
          `Sec-WebSocket-Key: ${randomBytes(16).toString("base64")}\r\nOrigin: ${origin}\r\n\r\n`,
      );
    });
    sock.setTimeout(10_000, () => (sock.destroy(), resolve(0)));
    sock.once("data", (d) => (sock.destroy(), resolve(Number(/^HTTP\/1\.1 (\d{3})/.exec(d.toString())?.[1] ?? 0))));
    sock.once("error", () => resolve(0));
  });
}
const own = await upgrade(`https://${host}`);
const other = await upgrade("https://other-origin.example");
check(own === 101, `WebSocket from this origin is accepted (got ${own})`);
check(other === 403, `WebSocket from another origin is refused with 403 (got ${other})`);

console.log(`live-check: ${host}`);
for (const [ok, what] of results) console.log(`  ${ok ? "ok  " : "FAIL"} ${what}`);
const failed = results.filter(([ok]) => !ok).length;
console.log(failed === 0 ? "pass" : `FAIL: ${failed} check(s)`);
process.exit(failed === 0 ? 0 : 1);
