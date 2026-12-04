#!/usr/bin/env bun
// Validates the four bill-of-materials files written by `mix bom` against the
// official JSON schemas vendored in test/fixtures/schemas (offline, no network).
// Exit 0 when all four are valid (ISA ISC-114). Run: bun scripts/validate-boms.ts
import Ajv from "ajv";
import Ajv2020 from "ajv/dist/2020";
import addFormats from "ajv-formats";
import { readFileSync } from "node:fs";
import { join } from "node:path";

const root = join(import.meta.dir, "..");
const schemas = join(root, "test/fixtures/schemas");
const bom = join(root, "priv/static/bom");
const load = (dir: string, f: string) => JSON.parse(readFileSync(join(dir, f), "utf8"));

// CycloneDX 1.6 and SPDX 2.3 are draft-07; SPDX 3.0.1 is draft 2020-12.
const ajv7 = new Ajv({ strict: false, allErrors: true, validateFormats: true });
addFormats(ajv7);
// Formats ajv-formats lacks; the schemas use them only for URLs and emails.
for (const a of [ajv7]) for (const f of ["iri-reference", "idn-email"]) a.addFormat(f, true);
ajv7.addSchema(load(schemas, "spdx.schema.json"));
ajv7.addSchema(load(schemas, "jsf-0.82.schema.json"));
const cdx = ajv7.compile(load(schemas, "bom-1.6.schema.json"));
const spdx23 = ajv7.compile(load(schemas, "spdx-2.3.schema.json"));

const ajv20 = new Ajv2020({ strict: false, allErrors: true });
addFormats(ajv20);
const spdx3 = ajv20.compile(load(schemas, "spdx-3.0.1.schema.json"));

const checks = [
  ["sbom.cdx.json", cdx, "CycloneDX 1.6"],
  ["aibom.cdx.json", cdx, "CycloneDX 1.6"],
  ["sbom.spdx.json", spdx23, "SPDX 2.3"],
  ["aibom.spdx.json", spdx3, "SPDX 3.0.1"],
] as const;

let failed = 0;
for (const [file, validate, label] of checks) {
  const ok = validate(load(bom, file));
  console.log(`${ok ? "valid  " : "INVALID"} ${file} (${label})`);
  if (!ok) {
    failed++;
    for (const e of (validate.errors ?? []).slice(0, 10)) console.log(`  ${e.instancePath || "/"} ${e.message}`);
  }
}
process.exit(failed ? 1 : 0);
