#!/usr/bin/env bash
# Verify security response headers.
# Allow https://shellui.com and HTTP loopback (the website image smoke test).
# No userinfo, no other host, no shell metacharacters.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
URL="${1:-${URL:-https://shellui.com/}}"
CONFIG="${ROOT}/infra/security-headers.json"
# https://shellui.com, or http://127.0.0.1 / http://localhost with an optional port.
allowed_url_re='^(https://shellui\.com|http://127\.0\.0\.1(:[0-9]{1,5})?|http://localhost(:[0-9]{1,5})?)(/[A-Za-z0-9._~:/?#@!$&()*+,;=%-]*)?$'

log() { printf '==> %s\n' "$*"; }
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ -f "${CONFIG}" ]] || fail "missing ${CONFIG}"

if [[ ! "${URL}" =~ ${allowed_url_re} ]]; then
  fail "refusing URL outside the header-check allowlist"
fi

required=(
  Content-Security-Policy
  Strict-Transport-Security
  X-Content-Type-Options
  Referrer-Policy
)

log "Fetching headers from ${URL}"
headers="$(curl -fsSI "${URL}" || fail "could not reach ${URL}")"

missing=()
for name in "${required[@]}"; do
  if ! printf '%s\n' "${headers}" | grep -qi "^${name}:"; then
    missing+=("${name}")
  fi
done

if ((${#missing[@]} > 0)); then
  printf '%s\n' "${headers}" | head -20
  fail "missing headers: ${missing[*]} (see docs/deploy-security-headers.md)"
fi

csp_expected="$(node -e "const c=require('${CONFIG}'); process.stdout.write(c.headers['Content-Security-Policy'])")"
csp_actual="$(printf '%s\n' "${headers}" | grep -i '^content-security-policy:' | head -1 | cut -d: -f2- | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"

if [[ "${csp_actual}" != "${csp_expected}" ]]; then
  log "CSP present but differs from infra/security-headers.json"
  log "expected: ${csp_expected}"
  log "actual:   ${csp_actual}"
  fail "sync infra/security-headers.json with the response"
fi

if ! printf '%s\n' "${headers}" | grep -qi '^strict-transport-security:.*max-age='; then
  fail "Strict-Transport-Security missing max-age"
fi

if ! printf '%s\n' "${headers}" | grep -qi '^x-content-type-options:.*nosniff'; then
  fail "X-Content-Type-Options must be nosniff"
fi

printf 'OK: security headers verified for %s\n' "${URL}"
