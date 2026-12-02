#!/usr/bin/env bun
// End-to-end pass over the local site (ISA § Harness, ISC-44):
// launch `mix phx.server` → wait until ready → doctor (`mix terms.validate`) →
// drive a search through the searchbox "Search terms" in a real browser via the
// `interceptor` CLI → check the result → write evidence → stop the server it launched.
//
// Needs the `interceptor` CLI and a connected browser context (default name
// "interceptor-test"; override with INTERCEPTOR_CONTEXT). Exit 0 only when every step passed.
import { spawn, spawnSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const BASE = "http://127.0.0.1:4000";
const CONTEXT = process.env.INTERCEPTOR_CONTEXT ?? "interceptor-test";
const QUERY = "trust";
const root = join(import.meta.dir, "..");
const evidenceDir = join(root, ".harness", "evidence");
mkdirSync(evidenceDir, { recursive: true });

type Step = { step: string; ok: boolean; detail: string };
const steps: Step[] = [];
const record = (step: string, ok: boolean, detail: string) => {
  steps.push({ step, ok, detail });
  console.log(`${ok ? "ok  " : "FAIL"} ${step}: ${detail}`);
  return ok;
};

const run = (cmd: string, args: string[], timeout = 60_000) =>
  spawnSync(cmd, args, { cwd: root, encoding: "utf8", timeout });
const ic = (...args: string[]) => run("interceptor", ["--context", CONTEXT, ...args]);

async function ready(timeoutMs: number) {
  const until = Date.now() + timeoutMs;
  while (Date.now() < until) {
    try {
      if ((await fetch(`${BASE}/`)).ok) return true;
    } catch {}
    await Bun.sleep(500);
  }
  return false;
}

let server: ReturnType<typeof spawn> | null = null;

async function main() {
  // isolation: serial: refuse to share the port with another server
  if (await ready(500)) {
    return record("launch", false, `${BASE} is already serving; stop it first (isolation: serial)`);
  }
  server = spawn("mix", ["phx.server"], { cwd: root, stdio: "ignore", detached: true });
  record("launch", true, `mix phx.server pid ${server.pid}`);

  if (!record("ready", await ready(60_000), `GET ${BASE}/`)) return false;

  const doctor = run("mix", ["terms.validate"]);
  if (!record("doctor", doctor.status === 0, "mix terms.validate exit " + doctor.status)) return false;

  // always a fresh tab: a reused tab can be left wedged by an earlier run (2026-12-02: every
  // read on a reused tab timed out while a new tab answered in 0.1 s)
  const open = ic("open", `${BASE}/`, "--no-reuse");
  if (!record("open", open.status === 0, (open.stderr || "opened").trim().split("\n").pop()!)) return false;
  ic("wait-stable");

  // the Reach entry: searchbox "Search terms"
  const state = ic("state").stdout ?? "";
  const ref = state.match(/\[(e\d+)\] searchbox "Search terms"/)?.[1];
  if (!record("find searchbox", !!ref, ref ? `ref ${ref}` : "no searchbox \"Search terms\" on the page")) return false;

  const typed = ic("type", ref!, QUERY);
  if (!record("type query", typed.status === 0, `typed "${QUERY}"`)) return false;

  // read until the live result arrives
  let text = "";
  let lastErr = "";
  for (let i = 0; i < 20; i++) {
    await Bun.sleep(500);
    const r = ic("text");
    text = r.stdout ?? "";
    lastErr = (r.stderr ?? "").trim().split("\n")[0] ?? "";
    if (/\d+ entries in \d+ terms/.test(text)) break;
  }
  writeFileSync(join(evidenceDir, "harness-search-text.txt"), text);

  const count = text.match(/(\d+) entries in (\d+) terms/);
  record(
    "live result",
    !!count,
    count ? count[0] : `no result count after typing${lastErr ? `; interceptor: ${lastErr}` : ""}`,
  );
  const firstHeading = text.split("\n").map((l) => l.trim()).find((l, i, a) => /entries in \d+ terms/.test(a[i - 1] ?? "") || false);
  const trustFirst = /entries in \d+ terms[\s\S]*?\n\s*trust\s*\n/.test(text);
  record("exact term first", trustFirst, trustFirst ? 'first heading is "trust"' : `first line after count: ${firstHeading ?? "?"}`);
  const attributed = text.includes("Duncan Sparrell, sFractal Consulting, FG-TIDA-WG0-047");
  record("attribution shown", attributed, attributed ? "attribution line present" : "no attribution line");
  return steps.every((s) => s.ok);
}

let ok = false;
try {
  ok = await main();
} finally {
  if (server?.pid) {
    try {
      process.kill(-server.pid, "SIGTERM");
    } catch {}
    await Bun.sleep(1000);
    record("teardown", !(await ready(500)), "server stopped");
  }
  const file = join(evidenceDir, `harness-${new Date().toISOString().replace(/[:.]/g, "-")}.json`);
  writeFileSync(file, JSON.stringify({ base: BASE, query: QUERY, steps }, null, 2));
  console.log(`evidence: ${file}`);
}
process.exit(ok && steps.every((s) => s.ok) ? 0 : 1);
