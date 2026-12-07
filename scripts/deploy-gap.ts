// Watches the live site through a deploy (ISA ISC-241; issue 4).
//
// Asks for one page twice a second until stopped (Ctrl-C) or until the given number of
// seconds has passed, and reports every answer that was not 200 and each change of the
// site version in the footer. Exit 0 if every answer was 200, 1 otherwise.
//
//   bun scripts/deploy-gap.ts                      # terms.sfractal.com, until Ctrl-C
//   bun scripts/deploy-gap.ts terms.sfractal.com 600
//
// Start it before the push and stop it after the run is green.

const host = process.argv[2] ?? "terms.sfractal.com";
const seconds = Number(process.argv[3] ?? 0);
const url = `https://${host}/about`;
const everyMs = 500;

let asked = 0;
let failed = 0;
let gapStart = 0;
let longestGapMs = 0;
let version = "";
const versions: string[] = [];
let stop = false;

const stamp = () => new Date().toISOString().slice(11, 23);

function summary(): never {
  if (gapStart) longestGapMs = Math.max(longestGapMs, Date.now() - gapStart);
  console.log(
    `\n${url}: ${asked} requests, ${failed} failed, longest gap ${(longestGapMs / 1000).toFixed(1)} s, ` +
      `versions seen: ${versions.join(" -> ") || "none"}`,
  );
  process.exit(failed === 0 && asked > 0 ? 0 : 1);
}

process.on("SIGINT", () => {
  stop = true;
});

const began = Date.now();

while (!stop && (seconds === 0 || Date.now() - began < seconds * 1000)) {
  const t0 = Date.now();
  asked++;
  let problem = "";

  try {
    // A new connection each time, so a request never rides one kept open to the old machine.
    const res = await fetch(url, {
      redirect: "manual",
      signal: AbortSignal.timeout(5000),
      headers: { connection: "close", "cache-control": "no-cache" },
    });

    if (res.status !== 200) problem = `status ${res.status}`;

    const v = (await res.text()).match(/\bv(\d+\.\d+\.\d+)\b/)?.[1] ?? "";

    if (!problem && v && v !== version) {
      version = v;
      versions.push(v);
      console.log(`${stamp()} version ${v}`);
    }
  } catch (e) {
    problem = e instanceof Error ? e.name + ": " + e.message : String(e);
  }

  if (problem) {
    failed++;
    if (!gapStart) gapStart = t0;
    console.log(`${stamp()} FAILED ${problem}`);
  } else if (gapStart) {
    longestGapMs = Math.max(longestGapMs, t0 - gapStart);
    gapStart = 0;
  }

  await Bun.sleep(Math.max(0, everyMs - (Date.now() - t0)));
}

summary();
