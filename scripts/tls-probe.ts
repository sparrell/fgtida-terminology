#!/usr/bin/env bun
// Asks a live host which TLS versions and cipher suites it accepts (ISA ISC-231, ISC-232;
// ASVS V12.1.1 and V12.1.2).
//
// It sends its own ClientHello, so it can offer TLS 1.0, TLS 1.1 and old cipher suites that
// a current OpenSSL can no longer offer. A version or suite is "accepted" when the server
// answers with a ServerHello choosing it, and "refused" when it answers with an alert or
// closes the connection. The handshake is never finished and no data is sent.
//
// Usage: bun scripts/tls-probe.ts [host] [--json]
// Exit 0 when only TLS 1.2 and 1.3 are accepted and every accepted suite is forward-secret
// AEAD; exit 1 otherwise; exit 2 when the host could not be reached.

import { connect } from "node:net";
import { randomBytes } from "node:crypto";

const args = process.argv.slice(2);
const json = args.includes("--json");
const host = args.find((a) => !a.startsWith("--")) ?? "terms.sfractal.com";

// Cipher suites offered below TLS 1.3: the good ones and the ones that must be refused.
const SUITES: Record<number, string> = {
  0xc02b: "ECDHE-ECDSA-AES128-GCM-SHA256",
  0xc02c: "ECDHE-ECDSA-AES256-GCM-SHA384",
  0xc02f: "ECDHE-RSA-AES128-GCM-SHA256",
  0xc030: "ECDHE-RSA-AES256-GCM-SHA384",
  0xcca8: "ECDHE-RSA-CHACHA20-POLY1305",
  0xcca9: "ECDHE-ECDSA-CHACHA20-POLY1305",
  0xccaa: "DHE-RSA-CHACHA20-POLY1305",
  0x009e: "DHE-RSA-AES128-GCM-SHA256",
  0x009f: "DHE-RSA-AES256-GCM-SHA384",
  0xc023: "ECDHE-ECDSA-AES128-SHA256 (CBC)",
  0xc024: "ECDHE-ECDSA-AES256-SHA384 (CBC)",
  0xc027: "ECDHE-RSA-AES128-SHA256 (CBC)",
  0xc028: "ECDHE-RSA-AES256-SHA384 (CBC)",
  0xc009: "ECDHE-ECDSA-AES128-SHA (CBC)",
  0xc00a: "ECDHE-ECDSA-AES256-SHA (CBC)",
  0xc013: "ECDHE-RSA-AES128-SHA (CBC)",
  0xc014: "ECDHE-RSA-AES256-SHA (CBC)",
  0x0033: "DHE-RSA-AES128-SHA (CBC)",
  0x0039: "DHE-RSA-AES256-SHA (CBC)",
  0x0067: "DHE-RSA-AES128-SHA256 (CBC)",
  0x006b: "DHE-RSA-AES256-SHA256 (CBC)",
  0x009c: "RSA-AES128-GCM-SHA256 (no forward secrecy)",
  0x009d: "RSA-AES256-GCM-SHA384 (no forward secrecy)",
  0x002f: "RSA-AES128-SHA (CBC, no forward secrecy)",
  0x0035: "RSA-AES256-SHA (CBC, no forward secrecy)",
  0x003c: "RSA-AES128-SHA256 (CBC, no forward secrecy)",
  0x003d: "RSA-AES256-SHA256 (CBC, no forward secrecy)",
  0x000a: "RSA-3DES-EDE-CBC-SHA",
  0xc012: "ECDHE-RSA-3DES-EDE-CBC-SHA",
  0xc008: "ECDHE-ECDSA-3DES-EDE-CBC-SHA",
  0x0016: "DHE-RSA-3DES-EDE-CBC-SHA",
  0x0005: "RSA-RC4-128-SHA",
  0x0004: "RSA-RC4-128-MD5",
  0xc011: "ECDHE-RSA-RC4-128-SHA",
  0xc007: "ECDHE-ECDSA-RC4-128-SHA",
  0x0041: "RSA-CAMELLIA128-SHA (CBC)",
  0x0084: "RSA-CAMELLIA256-SHA (CBC)",
  0x0009: "RSA-DES-CBC-SHA",
  0x0003: "EXPORT-RSA-RC4-40-MD5",
  0x0008: "EXPORT-RSA-DES40-CBC-SHA",
  0x0001: "RSA-NULL-MD5",
  0x0002: "RSA-NULL-SHA",
  0x003b: "RSA-NULL-SHA256",
  0xc006: "ECDHE-ECDSA-NULL-SHA",
  0xc010: "ECDHE-RSA-NULL-SHA",
  0x0034: "ADH-AES128-SHA (anonymous)",
  0x003a: "ADH-AES256-SHA (anonymous)",
  0x00a6: "ADH-AES128-GCM-SHA256 (anonymous)",
  0xc018: "AECDH-AES128-SHA (anonymous)",
};

const SUITES13: Record<number, string> = {
  0x1301: "TLS_AES_128_GCM_SHA256",
  0x1302: "TLS_AES_256_GCM_SHA384",
  0x1303: "TLS_CHACHA20_POLY1305_SHA256",
  0x1304: "TLS_AES_128_CCM_SHA256",
  0x1305: "TLS_AES_128_CCM_8_SHA256",
};

// Forward-secret key exchange with an AEAD cipher: what V12.1.2 asks for.
const strong = (name: string) =>
  /^TLS_/.test(name) || /^(ECDHE|DHE)-.*(GCM|CHACHA20)/.test(name);

const VERSIONS = [
  { name: "SSL 3.0", wire: 0x0300 },
  { name: "TLS 1.0", wire: 0x0301 },
  { name: "TLS 1.1", wire: 0x0302 },
  { name: "TLS 1.2", wire: 0x0303 },
  { name: "TLS 1.3", wire: 0x0304 },
];

const u8 = (n: number) => Buffer.from([n & 0xff]);
const u16 = (n: number) => Buffer.from([(n >> 8) & 0xff, n & 0xff]);
const vec8 = (b: Buffer) => Buffer.concat([u8(b.length), b]);
const vec16 = (b: Buffer) => Buffer.concat([u16(b.length), b]);
const ext = (type: number, body: Buffer) => Buffer.concat([u16(type), vec16(body)]);

function clientHello(wire: number, suites: number[]): Buffer {
  const tls13 = wire === 0x0304;
  const exts: Buffer[] = [
    // server_name
    ext(0, vec16(Buffer.concat([u8(0), vec16(Buffer.from(host, "ascii"))]))),
    // supported_groups: x25519, secp256r1, secp384r1, ffdhe2048
    ext(10, vec16(Buffer.concat([0x001d, 0x0017, 0x0018, 0x0100].map(u16)))),
    // ec_point_formats: uncompressed
    ext(11, vec8(u8(0))),
    // signature_algorithms, new and old, so an old suite is not refused for this reason
    ext(
      13,
      vec16(
        Buffer.concat(
          [0x0403, 0x0503, 0x0603, 0x0804, 0x0805, 0x0806, 0x0401, 0x0501, 0x0601, 0x0203, 0x0201].map(
            u16,
          ),
        ),
      ),
    ),
  ];
  if (tls13) {
    exts.push(ext(43, vec8(u16(0x0304)))); // supported_versions: TLS 1.3 only
    // key_share: an x25519 value. Any 32 bytes are a valid public key for a ServerHello.
    exts.push(ext(51, vec16(Buffer.concat([u16(0x001d), vec16(randomBytes(32))]))));
  }
  const body = Buffer.concat([
    u16(tls13 ? 0x0303 : wire), // legacy_version
    randomBytes(32),
    vec8(tls13 ? randomBytes(32) : Buffer.alloc(0)), // session id
    vec16(Buffer.concat(suites.map(u16))),
    vec8(u8(0)), // no compression
    vec16(Buffer.concat(exts)),
  ]);
  const hs = Buffer.concat([u8(1), u8(body.length >> 16), u16(body.length & 0xffff), body]);
  // The record layer says 3.1 at most, as real clients do; for SSL 3.0 it says 3.0.
  return Buffer.concat([u8(22), u16(Math.min(wire, 0x0301)), vec16(hs)]);
}

type Answer =
  | { kind: "hello"; version: number; suite: number }
  | { kind: "alert"; code: number }
  | { kind: "closed" }
  | { kind: "error"; message: string };

function ask(wire: number, suites: number[]): Promise<Answer> {
  return new Promise((resolve) => {
    let buf = Buffer.alloc(0);
    let done = false;
    const finish = (a: Answer) => {
      if (done) return;
      done = true;
      sock.destroy();
      resolve(a);
    };
    const sock = connect({ host, port: 443, timeout: 10_000 }, () => sock.write(clientHello(wire, suites)));
    sock.on("data", (d) => {
      buf = Buffer.concat([buf, d]);
      if (buf.length < 5) return;
      const type = buf[0];
      const len = buf.readUInt16BE(3);
      if (buf.length < 5 + Math.min(len, 6)) return;
      if (type === 21) return finish({ kind: "alert", code: buf[6] });
      if (type !== 22 || buf[5] !== 2) return finish({ kind: "error", message: `record type ${type}` });
      if (buf.length < 5 + len) return;
      // ServerHello: type(1) length(3) version(2) random(32) session id, suite(2)
      let p = 5 + 4;
      let version = buf.readUInt16BE(p);
      p += 2 + 32;
      p += 1 + buf[p];
      const suite = buf.readUInt16BE(p);
      p += 2 + 1;
      // TLS 1.3 says 1.2 here and puts the real version in supported_versions.
      if (p + 2 <= 5 + len) {
        const end = p + 2 + buf.readUInt16BE(p);
        p += 2;
        while (p + 4 <= end) {
          const t = buf.readUInt16BE(p);
          const l = buf.readUInt16BE(p + 2);
          if (t === 43 && l === 2) version = buf.readUInt16BE(p + 4);
          p += 4 + l;
        }
      }
      finish({ kind: "hello", version, suite });
    });
    sock.on("timeout", () => finish({ kind: "error", message: "timed out" }));
    sock.on("error", (e: NodeJS.ErrnoException) =>
      finish(e.code === "ECONNRESET" ? { kind: "closed" } : { kind: "error", message: e.message }),
    );
    sock.on("close", () => finish({ kind: "closed" }));
  });
}

// Offer the whole list, note the server's pick, take it out, and ask again until it refuses.
async function accepted(wire: number, table: Record<number, string>): Promise<string[]> {
  let offer = Object.keys(table).map(Number);
  const got: string[] = [];
  while (offer.length > 0) {
    const a = await ask(wire, offer);
    if (a.kind === "error") throw new Error(a.message);
    if (a.kind !== "hello" || a.version !== wire) break;
    if (!offer.includes(a.suite)) throw new Error(`server chose a suite that was not offered: ${a.suite}`);
    got.push(table[a.suite]);
    offer = offer.filter((s) => s !== a.suite);
  }
  return got;
}

const result: { host: string; versions: Record<string, string[]>; problems: string[] } = {
  host,
  versions: {},
  problems: [],
};

try {
  for (const v of VERSIONS) {
    result.versions[v.name] = await accepted(v.wire, v.wire === 0x0304 ? SUITES13 : SUITES);
  }
} catch (e) {
  console.error(`tls-probe: could not probe ${host}: ${(e as Error).message}`);
  process.exit(2);
}

for (const v of ["SSL 3.0", "TLS 1.0", "TLS 1.1"]) {
  if (result.versions[v].length > 0) result.problems.push(`${v} is accepted`);
}
if (result.versions["TLS 1.2"].length + result.versions["TLS 1.3"].length === 0) {
  result.problems.push("neither TLS 1.2 nor TLS 1.3 is accepted");
}
for (const [v, suites] of Object.entries(result.versions)) {
  for (const s of suites) if (!strong(s)) result.problems.push(`${v} accepts ${s}`);
}

if (json) {
  console.log(JSON.stringify(result, null, 2));
} else {
  console.log(`tls-probe: ${host}`);
  for (const [v, suites] of Object.entries(result.versions)) {
    console.log(`  ${v}: ${suites.length === 0 ? "refused" : "accepted"}`);
    for (const s of suites) console.log(`    ${strong(s) ? "ok  " : "WEAK"} ${s}`);
  }
  console.log(result.problems.length === 0 ? "pass" : `FAIL: ${result.problems.join("; ")}`);
}
process.exit(result.problems.length === 0 ? 0 : 1);
