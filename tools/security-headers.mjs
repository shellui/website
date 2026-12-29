import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { themeBootCspToken } from "./theme-boot.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
export const headersPath = path.join(root, "infra/security-headers.json");

export function readSecurityHeaders() {
  const config = JSON.parse(fs.readFileSync(headersPath, "utf8"));
  if (!config.headers || typeof config.headers !== "object") {
    throw new Error("infra/security-headers.json is missing headers");
  }
  return config.headers;
}

export function assertSecurityHeaders(headers) {
  const csp = headers["Content-Security-Policy"] || "";
  const token = themeBootCspToken();
  const errors = [];
  if (!csp.includes(token)) {
    errors.push(`CSP is missing the theme boot hash ${token}`);
  }
  if (/script-src[^;]*'unsafe-inline'/.test(csp)) {
    errors.push("script-src must not include 'unsafe-inline'");
  }
  if (!/script-src[^;]*'unsafe-eval'/.test(csp)) {
    errors.push("script-src must include 'unsafe-eval' for Alpine expressions");
  }
  if (!/script-src[^;]*https:\/\/challenges\.cloudflare\.com/.test(csp)) {
    errors.push("script-src must allow https://challenges.cloudflare.com for Turnstile");
  }
  if (!/frame-src[^;]*https:\/\/challenges\.cloudflare\.com/.test(csp)) {
    errors.push("frame-src must allow https://challenges.cloudflare.com for Turnstile");
  }
  if (!/connect-src[^;]*https:\/\/challenges\.cloudflare\.com/.test(csp)) {
    errors.push("connect-src must allow https://challenges.cloudflare.com for Turnstile");
  }
  if (!csp.includes("frame-ancestors 'none'")) {
    errors.push("CSP must set frame-ancestors 'none'");
  }
  const hsts = headers["Strict-Transport-Security"] || "";
  if (!/max-age=\d+/.test(hsts)) {
    errors.push("HSTS must set max-age");
  }
  if (/\bpreload\b/.test(hsts)) {
    errors.push("HSTS must not include preload");
  }
  if (headers["X-Content-Type-Options"] !== "nosniff") {
    errors.push("X-Content-Type-Options must be nosniff");
  }
  if (!headers["Referrer-Policy"]) {
    errors.push("Referrer-Policy is missing");
  }
  if (!headers["Permissions-Policy"]) {
    errors.push("Permissions-Policy is missing");
  }
  if (headers["X-Frame-Options"] !== "DENY") {
    errors.push("X-Frame-Options must be DENY");
  }
  for (const [name, value] of Object.entries(headers)) {
    if (typeof value !== "string" || value.includes("\n") || value.includes('"')) {
      errors.push(`header ${name} has a newline or a double quote`);
    }
  }
  if (errors.length) {
    throw new Error(errors.join("\n"));
  }
  return token;
}

export function nginxSecurityHeaderLines(headers) {
  return [
    "# Generated from infra/security-headers.json. Do not edit.",
    ...Object.entries(headers).map(
      ([name, value]) => `add_header ${name} "${value}" always;`,
    ),
    "",
  ].join("\n");
}
