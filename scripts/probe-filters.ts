// ISC-291: on /search the A.5 buttons, the In use buttons and the Legal text
// checkbox sit on one line at 1440, and the page has no sideways scroll at 390.
// Usage: bun scripts/probe-filters.ts   (SITE=https://… for the live site)
import { execFileSync } from "node:child_process";
import { homedir } from "node:os";
import { join } from "node:path";

const base = process.env.SITE ?? "http://127.0.0.1:4000";
const tool = join(homedir(), ".claude/skills/Interceptor/Tools/VerifyViewport.ts");
const expr = `(() => {
  const top = (sel) => Math.round(document.querySelector(sel)?.getBoundingClientRect().top ?? -1);
  return {
    a5: top("input[name='s[a5]']"),
    use: top("input[name='s[use]']"),
    legal: top("input[type='checkbox'][name='s[legal]']"),
    selects: document.querySelectorAll("#search-form select").length,
    scroll: document.documentElement.scrollWidth - document.documentElement.clientWidth,
  };
})()`;
const out = execFileSync("bun", [tool, "probe", base + "/search", "--widths", "1440,390", "--expr", expr], {
  encoding: "utf8",
});
const json = JSON.parse(out.slice(out.indexOf("{")));
let failed = false;
for (const r of json.results ?? json.widths ?? []) {
  const v = r.value ?? r.result;
  const present = v.a5 > 0 && v.use > 0 && v.legal > 0;
  // The buttons are 32 px tall and the checkbox 20, so "one line" allows that offset.
  const oneLine = Math.abs(v.a5 - v.use) <= 2 && Math.abs(v.legal - v.a5) <= 16;
  const ok = present && v.scroll <= 0 && v.selects === 6 && (r.width < 1000 || oneLine);
  if (!ok) failed = true;
  console.log(`${ok ? "pass" : "FAIL"}  /search @${r.width}  ${JSON.stringify(v)}`);
}
process.exit(failed ? 1 : 0);
