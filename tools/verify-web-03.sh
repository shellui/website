#!/usr/bin/env bash
# WEB-03: workflow actions are pinned, and the header-check URL stays in the shell.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

mapfile -t uses_lines < <(grep -nE '^[[:space:]]*(- )?uses:' .github/workflows/*.yml)
[[ ${#uses_lines[@]} -gt 0 ]] || fail "no workflow uses: lines found"

for line in "${uses_lines[@]}"; do
  if [[ ! "${line}" =~ uses:[[:space:]]*[^[:space:]@]+@[0-9a-f]{40}([[:space:]]+#.*)?[[:space:]]*$ ]]; then
    fail "workflow action is not pinned to a 40-character SHA: ${line}"
  fi
done

if ! grep -q 'sha256sum -c -' .github/workflows/ci.yml; then
  fail "gitleaks archive must be checked with sha256sum before tar"
fi
if grep -n '| tar' .github/workflows/ci.yml; then
  fail "gitleaks archive must be checksummed before tar"
fi

if grep -n 'github.event.inputs.url' .github/workflows/security-headers.yml | grep -v 'URL:'; then
  fail "header-check URL must be passed through the URL environment variable"
fi

checker="${ROOT}/tools/verify-security-headers.sh"

rm -f /tmp/pwned
URL='https://shellui.com/"; touch /tmp/pwned'
set +e
"${checker}" "$URL" >/dev/null 2>&1
status=$?
set -e
[[ "${status}" -ne 0 ]] || fail "crafted header-check URL must exit non-zero"
[[ ! -e /tmp/pwned ]] || fail "crafted header-check URL ran a shell command"

assert_rejected_before_curl() {
  local url="$1"
  local dir marker status
  dir="$(mktemp -d)"
  marker="${dir}/curl-called"
  cat > "${dir}/curl" <<EOF
#!/bin/sh
echo called > "${marker}"
exit 0
EOF
  chmod +x "${dir}/curl"
  set +e
  PATH="${dir}:${PATH}" "${checker}" "${url}" >/dev/null 2>&1
  status=$?
  set -e
  [[ "${status}" -ne 0 ]] || fail "non-allowlisted URL must exit non-zero: ${url}"
  [[ ! -e "${marker}" ]] || fail "non-allowlisted URL reached curl: ${url}"
  rm -rf "${dir}"
}

assert_rejected_before_curl 'https://evil.example/'
assert_rejected_before_curl 'http://shellui.com/'
assert_rejected_before_curl 'https://shellui.com.evil.example/'
assert_rejected_before_curl 'https://user:pass@shellui.com/'

dir="$(mktemp -d)"
marker="${dir}/curl-called"
cat > "${dir}/curl" <<EOF
#!/bin/sh
echo called > "${marker}"
exit 0
EOF
chmod +x "${dir}/curl"
set +e
PATH="${dir}:${PATH}" "${checker}" "https://shellui.com/" >/dev/null 2>&1
set -e
[[ -e "${marker}" ]] || fail "https://shellui.com/ must reach curl"
rm -rf "${dir}"

printf 'OK: workflow pins and header-check URL allowlist\n'
