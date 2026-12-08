// ISC-273 (issue 13): the theme buttons in the header change the theme, and the choice
// survives a reload. Runs Interceptor's VerifyViewport (a real Chrome) against the site
// named in SITE, so it can be pointed at the live domain, where the theme script is asked
// for under its fingerprinted name. Exit 0 = pass.
//
//   SITE=https://terms.sfractal.com bun scripts/probe-theme.ts
//   bun scripts/probe-theme.ts            (the local site)
import { execFileSync } from "node:child_process";
import { homedir } from "node:os";
import { join } from "node:path";

const base = process.env.SITE ?? "http://127.0.0.1:4000";
const tool = join(homedir(), ".claude/skills/Interceptor/Tools/VerifyViewport.ts");
const url = base + "/about";

function run(expr: string): any {
  const out = execFileSync("bun", [tool, "probe", url, "--widths", "1440", "--expr", expr], {
    encoding: "utf8",
  });
  const json = JSON.parse(out.slice(out.indexOf("{")));
  const [r] = json.results ?? json.widths ?? [];
  return typeof r?.value === "string" ? JSON.parse(r.value) : r?.value;
}

const state = `({theme: document.documentElement.getAttribute("data-theme"),
  source: document.documentElement.getAttribute("data-theme-source"),
  stored: localStorage.getItem("phx:theme"),
  bg: getComputedStyle(document.documentElement).backgroundColor})`;
const click = (which: string) => `(async () => {
  const b = document.querySelector('[data-phx-theme="${which}"]');
  if (!b) return JSON.stringify({ missing: "${which}" });
  b.click();
  await new Promise((r) => setTimeout(r, 500));
  return JSON.stringify(${state});
})()`;
const read = `JSON.stringify(${state})`;

let failed = false;
function check(name: string, ok: boolean, got: unknown) {
  console.log(`${ok ? "pass" : "FAIL"}  ${name}  ${JSON.stringify(got)}`);
  if (!ok) failed = true;
}

const light = run(click("light"));
check("light button sets light", light?.theme === "light" && light?.stored === "light", light);

const dark = run(click("dark"));
check("dark button sets dark", dark?.theme === "dark" && dark?.stored === "dark", dark);
check("the page colour changed", !!dark?.bg && dark.bg !== light?.bg, { light: light?.bg, dark: dark?.bg });

const reloaded = run(read);
check("a reload keeps dark", reloaded?.theme === "dark" && reloaded?.source === "user", reloaded);

const system = run(click("system"));
check("system button clears the choice", system?.stored === null && system?.source === "system", system);

process.exit(failed ? 1 : 0);
