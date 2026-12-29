const SITE_KEY_RE = /^[A-Za-z0-9_-]{1,100}$/;

// Public Cloudflare Turnstile site key for shellui.com. Safe to commit.
const PRODUCTION_SITE_KEY = "0x4AAAAAAHIWJGLisAHjTP0a";

function isLocalServe() {
  if (process.argv.includes("--serve")) return true;
  const mode = process.env.ELEVENTY_RUN_MODE;
  if (mode === "serve" || mode === "watch") return true;
  const lifecycle = process.env.npm_lifecycle_event;
  return lifecycle === "start" || lifecycle === "dev";
}

function readSiteKey() {
  const raw = String(process.env.SHELLUI_TURNSTILE_SITE_KEY || "").trim();
  if (SITE_KEY_RE.test(raw)) return raw;
  // Local `npm start` stays without a widget unless the env override is set.
  if (isLocalServe()) return "";
  return PRODUCTION_SITE_KEY;
}

export default {
  siteKey: readSiteKey(),
};
