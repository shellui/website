#!/usr/bin/env bash
# Run a built website image and check /health plus the security headers.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${1:-shellui-website:ci}"
NAME="${2:-shellui-website-smoke}"
PORT="${PORT:-8080}"

docker rm -f "${NAME}" >/dev/null 2>&1 || true
docker run -d --name "${NAME}" -p "${PORT}:8080" "${IMAGE}"

ready=0
for _ in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 1
done
if [[ "${ready}" -ne 1 ]]; then
  docker logs "${NAME}" || true
  printf 'ERROR: /health did not return\n' >&2
  exit 1
fi

[[ "$(curl -fsS "http://127.0.0.1:${PORT}/health")" == "ok" ]]

headers="$(curl -fsSI "http://127.0.0.1:${PORT}/")"
printf '%s\n' "${headers}"

need() {
  if ! printf '%s\n' "${headers}" | grep -qi "$1"; then
    printf 'ERROR: response missing %s\n' "$1" >&2
    exit 1
  fi
}

need '^content-security-policy:'
need '^x-content-type-options:.*nosniff'
need '^referrer-policy:.*strict-origin-when-cross-origin'
need '^permissions-policy:'
need '^x-frame-options:.*DENY'
need "frame-ancestors 'none'"
need '^strict-transport-security:.*max-age=31536000'

if printf '%s\n' "${headers}" | grep -qi '^strict-transport-security:.*preload'; then
  printf 'ERROR: HSTS must not include preload\n' >&2
  exit 1
fi
if printf '%s\n' "${headers}" | grep -Eqi "script-src[^;]*'unsafe-inline'"; then
  printf 'ERROR: script-src still includes unsafe-inline\n' >&2
  exit 1
fi

homepage="$(mktemp)"
curl -fsS "http://127.0.0.1:${PORT}/" -o "${homepage}"
grep -q 'Shellui' "${homepage}"
grep -q 'localStorage.getItem("theme")' "${homepage}"
rm -f "${homepage}"
writing_code="$(curl -sS -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PORT}/guidelines/writing/")"
[[ "${writing_code}" == "200" ]] || {
  printf 'ERROR: /guidelines/writing/ returned %s\n' "${writing_code}" >&2
  exit 1
}

user="$(docker inspect -f '{{.Config.User}}' "${IMAGE}")"
[[ "${user}" == "101" ]] || {
  printf 'ERROR: image user is %s, expected 101\n' "${user}" >&2
  exit 1
}

chmod +x "${ROOT}/tools/verify-security-headers.sh"
"${ROOT}/tools/verify-security-headers.sh" "http://127.0.0.1:${PORT}/"

printf 'OK: website image smoke test\n'
