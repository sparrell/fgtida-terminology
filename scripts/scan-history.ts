// Scans every file in git history (all commits, all refs) and the working tree's tracked
// files for secrets, local paths and personal contact data. Exit 1 on any hit.
//
//   bun scripts/scan-history.ts
//
// Uses execFile with argument arrays, never a shell.
import { execFileSync } from "node:child_process";

const git = (...args: string[]) =>
  execFileSync("git", args, { encoding: "utf8", maxBuffer: 512 * 1024 * 1024, stdio: ["ignore", "pipe", "ignore"] });

const checks: { name: string; re: RegExp }[] = [
  { name: "home directory path", re: /\/(Users|home)\/[A-Za-z0-9._-]+\//g },
  { name: "private key", re: /-----BEGIN [A-Z ]*PRIVATE KEY-----/g },
  { name: "GitHub token", re: /\bgh[pousr]_[A-Za-z0-9]{30,}\b/g },
  { name: "AWS access key", re: /\bAKIA[0-9A-Z]{16}\b/g },
  { name: "Slack token", re: /\bxox[abprs]-[A-Za-z0-9-]{10,}/g },
  { name: "generic secret assignment", re: /\b(secret|password|passwd|api[_-]?key|token)\s*[:=]\s*["'][^"'\s]{12,}["']/gi },
  { name: "email address", re: /\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b/g },
  { name: "phone number", re: /(?<![\w.\/-])(\+\d{1,3}[ -]\d{1,4}[ -]\d{3,4}[ -]\d{3,4}|\(?\d{3}\)?[ -]\d{3}[ -]\d{4})(?![\w.\/-])/g },
];

// Phoenix's generated session salt and signing settings are not secrets, but tokens that
// look like them would be; nothing is allowlisted except this file's own patterns.
const SELF = "scripts/scan-history.ts";

const revs = git("rev-list", "--all").split("\n").filter(Boolean);
const blobs = new Map<string, string>(); // blob sha -> first path seen

for (const rev of revs) {
  for (const line of git("ls-tree", "-r", rev).split("\n").filter(Boolean)) {
    const [meta, path] = line.split("\t");
    const [, type, sha] = meta.split(" ");
    if (type === "blob" && !blobs.has(sha) && path !== SELF) blobs.set(sha, path);
  }
}
// Staged and tracked working-tree files too, so a scan before the first commit still counts.
for (const path of git("ls-files").split("\n").filter(Boolean)) {
  if (path === SELF) continue;
  const sha = git("hash-object", path).trim();
  if (!blobs.has(sha)) blobs.set(sha, path + " (working tree)");
}

let hits = 0;
for (const [sha, path] of blobs) {
  let text: string;
  try {
    text = sha.length === 40 ? git("cat-file", "-p", sha) : "";
  } catch {
    text = require("node:fs").readFileSync(path.replace(" (working tree)", ""), "utf8");
  }
  if (text.includes("\u0000")) continue; // binary
  for (const { name, re } of checks) {
    for (const m of text.matchAll(re)) {
      hits++;
      console.log(`${path}: ${name}: ${m[0].slice(0, 80)}`);
    }
  }
}

console.log(`scan-history: ${blobs.size} file versions scanned, ${hits} hit(s)`);
process.exit(hits === 0 ? 0 : 1);
