#!/usr/bin/env bun
// Every commit after the F8 start must carry a Co-Authored-By trailer naming
// the model that made it, so git records the AI part (ISA ISC-119, plan F10).
// Run: bun scripts/check-trailers.ts
import { execFileSync } from "node:child_process";

const SINCE = "61f6b76"; // last commit before F8 (SBOM/AIBOM) began
const out = execFileSync("git", ["log", "--format=%h%x1f%s%x1f%(trailers:key=Co-Authored-By,valueonly,separator=%x2c)%x1e", `${SINCE}..HEAD`], {
  encoding: "utf8",
  cwd: import.meta.dir,
});
const commits = out.split("\x1e").map((c) => c.trim()).filter(Boolean).map((c) => c.split("\x1f"));
const missing = commits.filter(([, , t]) => !/claude|anthropic/i.test(t ?? ""));
for (const [h, s] of missing) console.log(`missing Co-Authored-By: ${h} ${s}`);
console.log(`${commits.length - missing.length}/${commits.length} commits since ${SINCE} carry a model co-author`);
process.exit(commits.length === 0 || missing.length ? 1 : 0);
