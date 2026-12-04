import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const bootPath = path.join(root, "src/_includes/theme-boot.js");

// Bytes inside the inline <script> tag. One trailing newline in the file is
// not part of the hashed source.
export function themeBootSource() {
  const raw = fs.readFileSync(bootPath, "utf8");
  return raw.endsWith("\n") ? raw.slice(0, -1) : raw;
}

export function themeBootCspToken(source = themeBootSource()) {
  const digest = createHash("sha256").update(source).digest("base64");
  return `'sha256-${digest}'`;
}
