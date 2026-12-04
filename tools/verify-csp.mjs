#!/usr/bin/env node
// Check the header source and that built HTML has one hashed inline script.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { assertSecurityHeaders, readSecurityHeaders } from "./security-headers.mjs";
import { themeBootSource } from "./theme-boot.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const site = path.join(root, "_site");
const boot = themeBootSource();
const allowedTypes = new Set(["application/ld+json", "application/json"]);
const scriptRe = /<script\b([^>]*)>([\s\S]*?)<\/script>/gi;

let failed = 0;

function fail(message) {
  console.error(`ERROR: ${message}`);
  failed += 1;
}

try {
  assertSecurityHeaders(readSecurityHeaders());
} catch (err) {
  fail(err.message);
}

function walk(dir) {
  const files = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) files.push(...walk(full));
    else if (entry.name.endsWith(".html")) files.push(full);
  }
  return files;
}

if (!fs.existsSync(site)) {
  fail("_site/ missing");
} else {
  for (const file of walk(site)) {
    const html = fs.readFileSync(file, "utf8");
    const rel = path.relative(root, file);
    if (/\son[a-z]+\s*=/i.test(html)) {
      fail(`${rel} has an inline event handler`);
    }
    if (/href\s*=\s*["']\s*javascript:/i.test(html)) {
      fail(`${rel} has a javascript: URL`);
    }
    for (const match of html.matchAll(scriptRe)) {
      const attrs = match[1] || "";
      if (/\bsrc\s*=/i.test(attrs)) continue;
      const typeMatch = attrs.match(/\btype\s*=\s*["']([^"']+)["']/i);
      const type = typeMatch ? typeMatch[1].toLowerCase() : "";
      if (allowedTypes.has(type)) continue;
      const body = match[2];
      if (body !== boot) {
        fail(`${rel} has an inline script that is not the theme boot snippet`);
      }
    }
  }
}

if (failed) process.exit(1);
console.log("OK: CSP source and inline scripts");
