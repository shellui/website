#!/usr/bin/env node
// Write nginx add_header lines from infra/security-headers.json.
import fs from "node:fs";
import path from "node:path";
import {
  assertSecurityHeaders,
  nginxSecurityHeaderLines,
  readSecurityHeaders,
} from "./security-headers.mjs";

const outPath = process.argv[2];
if (!outPath) {
  console.error("usage: node tools/render-nginx-security-headers.mjs <outfile>");
  process.exit(1);
}

const headers = readSecurityHeaders();
assertSecurityHeaders(headers);
fs.mkdirSync(path.dirname(outPath), { recursive: true });
fs.writeFileSync(outPath, nginxSecurityHeaderLines(headers));
console.log(`OK: wrote ${outPath}`);
