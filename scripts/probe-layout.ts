// ISC-125: at 1440 and 390 px each page has no sideways scroll and the header
// title is not clipped. Runs Interceptor's VerifyViewport (a real Chrome with a
// live rendering lifecycle) against the local site. Exit 0 = all pass.
//
//   bun scripts/probe-layout.ts / /search
import { execFileSync } from "node:child_process";
import { homedir } from "node:os";
import { join } from "node:path";

const base = process.env.SITE ?? "http://127.0.0.1:4000";
const tool = join(homedir(), ".claude/skills/Interceptor/Tools/VerifyViewport.ts");
const paths = process.argv.slice(2);
if (paths.length === 0) paths.push("/", "/search");

const expr = `(() => {
  const d = document.documentElement;
  const t = [...document.querySelectorAll('#title-short, #title-full')]
    .find(e => getComputedStyle(e).display !== 'none');
  return JSON.stringify({
    sideways: d.scrollWidth > window.innerWidth,
    titleClipped: !t || t.scrollWidth > t.clientWidth + 1,
    logo: !!document.querySelector('header img[src="/images/fg-tida-logo.png"]')
  });
})()`;

let failed = 0;
for (const p of paths) {
  const out = execFileSync("bun", [tool, "probe", base + p, "--widths", "1440,390", "--expr", expr], {
    encoding: "utf8",
  });
  const json = JSON.parse(out.slice(out.indexOf("{")));
  for (const r of json.results ?? json.widths ?? []) {
    const v = typeof r.value === "string" ? JSON.parse(r.value) : r.value;
    const ok = !v.sideways && !v.titleClipped && v.logo;
    if (!ok) failed++;
    console.log(`${ok ? "pass" : "FAIL"}  ${p} @${r.width}  ${JSON.stringify(v)}`);
  }
}
process.exit(failed ? 1 : 0);
