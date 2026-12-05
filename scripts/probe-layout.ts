// ISC-125: at 1440 and 390 px each page has no sideways scroll and the header
// title is not clipped. Runs Interceptor's VerifyViewport (a real Chrome with a
// live rendering lifecycle) against the local site. Exit 0 = all pass.
//
//   bun scripts/probe-layout.ts / /search
//   bun scripts/probe-layout.ts --signin /propose     (ISC-165)
//
// --signin signs the probe's own Chrome in first, through the real email-code
// flow against the dev server (code read from /dev/mailbox), and then fails any
// page that lands anywhere other than the path asked for, so a redirect to
// /signin can never pass as the signed-in page. The editor address is read at
// run time from the hand-kept editor list outside the repo (or EDITOR_EMAIL).
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const base = process.env.SITE ?? "http://127.0.0.1:4000";
const tool = join(homedir(), ".claude/skills/Interceptor/Tools/VerifyViewport.ts");
const args = process.argv.slice(2);
const signin = args.includes("--signin");
const paths = args.filter((a) => a !== "--signin");
if (paths.length === 0) paths.push("/", "/search");

function probe(url: string, widths: string, expr: string): any[] {
  const out = execFileSync("bun", [tool, "probe", url, "--widths", widths, "--expr", expr], {
    encoding: "utf8",
  });
  const json = JSON.parse(out.slice(out.indexOf("{")));
  return json.results ?? json.widths ?? [];
}

function editorEmail(): string {
  if (process.env.EDITOR_EMAIL) return process.env.EDITOR_EMAIL;
  const file = join(homedir(), ".config/fgtida-terminology/editors.yaml");
  const m = readFileSync(file, "utf8").match(/^\s*email:\s*(\S+)/m);
  if (!m) throw new Error(`no editor email in ${file}`);
  return m[1];
}

if (signin) {
  // Same-origin fetches inside the page, so the session cookie lands in the
  // probe's Chrome exactly as a person signing in would leave it.
  const signinExpr = `(async () => {
    const email = ${JSON.stringify(editorEmail())};
    const token = (html) => new DOMParser().parseFromString(html, 'text/html')
      .querySelector('input[name="_csrf_token"]').value;
    const post = async (url, fields, html) => {
      const body = new URLSearchParams({ _csrf_token: token(html), ...fields });
      return (await fetch(url, { method: 'POST', body, credentials: 'same-origin' })).text();
    };
    const step1 = await (await fetch('/signin', { credentials: 'same-origin' })).text();
    const step2 = await post('/signin', { 'signin[email]': email }, step1);
    const mails = (await (await fetch('/dev/mailbox/json')).json()).data;
    const mail = mails.find(m => /sign-in code/.test(m.subject));
    const code = mail && (mail.text_body.match(/\\b\\d{6}\\b/) || [])[0];
    if (!code) return JSON.stringify({ signedIn: false, why: 'no code in mailbox' });
    await post('/signin/code', { 'signin[email]': email, 'signin[code]': code }, step2);
    const home = await (await fetch('/', { credentials: 'same-origin' })).text();
    return JSON.stringify({ signedIn: /Sign out/.test(home) });
  })()`;
  const [r] = probe(base + "/signin", "1440", signinExpr);
  const v = typeof r?.value === "string" ? JSON.parse(r.value) : r?.value;
  if (!v?.signedIn) {
    console.log(`FAIL  sign-in  ${JSON.stringify(v)}`);
    process.exit(1);
  }
  console.log("pass  signed in");
}

const expr = `(() => {
  const d = document.documentElement;
  const t = [...document.querySelectorAll('#title-short, #title-full')]
    .find(e => getComputedStyle(e).display !== 'none');
  return JSON.stringify({
    path: location.pathname,
    sideways: d.scrollWidth > window.innerWidth,
    titleClipped: !t || t.scrollWidth > t.clientWidth + 1,
    logo: !!document.querySelector('header img[src="/images/fg-tida-logo.png"]')
  });
})()`;

let failed = 0;
for (const p of paths) {
  for (const r of probe(base + p, "1440,390", expr)) {
    const v = typeof r.value === "string" ? JSON.parse(r.value) : r.value;
    const landed = !signin || v.path === p;
    const ok = landed && !v.sideways && !v.titleClipped && v.logo;
    if (!ok) failed++;
    console.log(`${ok ? "pass" : "FAIL"}  ${p} @${r.width}  ${JSON.stringify(v)}`);
  }
}
process.exit(failed ? 1 : 0);
