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

assert_headers() {
  local label="$1"
  local blob="$2"
  local pattern
  for pattern in \
    '^content-security-policy:' \
    '^x-content-type-options:.*nosniff' \
    '^referrer-policy:.*strict-origin-when-cross-origin' \
    '^permissions-policy:' \
    '^x-frame-options:.*DENY' \
    "frame-ancestors 'none'" \
    '^strict-transport-security:.*max-age=31536000'
  do
    if ! printf '%s\n' "${blob}" | grep -qi "${pattern}"; then
      printf 'ERROR: %s missing %s\n' "${label}" "${pattern}" >&2
      printf '%s\n' "${blob}" >&2
      exit 1
    fi
  done
  if printf '%s\n' "${blob}" | grep -qi '^strict-transport-security:.*preload'; then
    printf 'ERROR: %s HSTS includes preload\n' "${label}" >&2
    exit 1
  fi
  if printf '%s\n' "${blob}" | grep -Eqi "script-src[^;]*'unsafe-inline'"; then
    printf 'ERROR: %s script-src still includes unsafe-inline\n' "${label}" >&2
    exit 1
  fi
}

assert_cache() {
  local label="$1"
  local blob="$2"
  local expected="$3"
  if ! printf '%s\n' "${blob}" | grep -qiE "^cache-control:[[:space:]]*${expected}[[:space:]]*$"; then
    printf 'ERROR: %s Cache-Control is not %s\n' "${label}" "${expected}" >&2
    printf '%s\n' "${blob}" >&2
    exit 1
  fi
  if ! printf '%s\n' "${blob}" | grep -qiE '^etag:'; then
    printf 'ERROR: %s missing ETag\n' "${label}" >&2
    printf '%s\n' "${blob}" >&2
    exit 1
  fi
}

fetch_headers() {
  curl -sSI "$1"
}

headers="$(curl -fsSI "http://127.0.0.1:${PORT}/")"
printf '%s\n' "${headers}"
assert_headers "GET /" "${headers}"
assert_cache "GET /" "${headers}" "no-cache"
assert_headers "GET /health" "$(curl -fsSI "http://127.0.0.1:${PORT}/health")"
assert_cache "GET /assets/css/site.css" "$(fetch_headers "http://127.0.0.1:${PORT}/assets/css/site.css")" "public, max-age=31536000, immutable"
assert_cache "GET /img/favicon.ico" "$(fetch_headers "http://127.0.0.1:${PORT}/img/favicon.ico")" "public, max-age=86400, stale-while-revalidate=604800"
assert_cache "GET /favicon.ico" "$(fetch_headers "http://127.0.0.1:${PORT}/favicon.ico")" "public, max-age=86400, stale-while-revalidate=604800"
assert_cache "GET /robots.txt" "$(fetch_headers "http://127.0.0.1:${PORT}/robots.txt")" "no-cache"
assert_cache "GET /sitemap.xml" "$(fetch_headers "http://127.0.0.1:${PORT}/sitemap.xml")" "no-cache"
assert_cache "GET /llms.txt" "$(fetch_headers "http://127.0.0.1:${PORT}/llms.txt")" "no-cache"

missing_body="$(mktemp)"
missing_code="$(curl -sS -o "${missing_body}" -w '%{http_code}' "http://127.0.0.1:${PORT}/does-not-exist-web01")"
[[ "${missing_code}" == "404" ]] || {
  printf 'ERROR: missing path returned %s\n' "${missing_code}" >&2
  exit 1
}
missing_headers="$(curl -sSI "http://127.0.0.1:${PORT}/does-not-exist-web01")"
assert_headers "missing path" "${missing_headers}"
assert_cache "missing path" "${missing_headers}" "no-cache"
rm -f "${missing_body}"

# nginx reports an oversized header as 494, then as 400. The built-in page has no add_header.
overflow="$(head -c 20000 /dev/zero | tr '\0' A)"
early_headers="$(mktemp)"
early_code="$(curl -sS -D "${early_headers}" -o /dev/null -w '%{http_code}' \
  -H "X-Overflow: ${overflow}" \
  "http://127.0.0.1:${PORT}/" || true)"
[[ "${early_code}" == "400" ]] || {
  printf 'ERROR: oversized header returned %s\n' "${early_code}" >&2
  printf '%s\n' "$(cat "${early_headers}")" >&2
  exit 1
}
assert_headers "early 400" "$(cat "${early_headers}")"
rm -f "${early_headers}"

docker exec -u 0 "${NAME}" sh -c 'mkdir -p /usr/share/nginx/html/listing-test && printf secret > /usr/share/nginx/html/.secret-file && printf secret > /usr/share/nginx/html/listing-test/.hidden'
dot_body="$(mktemp)"
for path in /.secret-file /listing-test/.hidden; do
  dot_code="$(curl -sS -o "${dot_body}" -w '%{http_code}' "http://127.0.0.1:${PORT}${path}")"
  [[ "${dot_code}" != "200" ]] || {
    printf 'ERROR: %s was served\n' "${path}" >&2
    exit 1
  }
  if grep -q 'secret' "${dot_body}"; then
    printf 'ERROR: %s leaked the dotfile body\n' "${path}" >&2
    exit 1
  fi
done
rm -f "${dot_body}"
well_dir_headers="$(mktemp)"
well_dir_code="$(curl -sS -D "${well_dir_headers}" -o /dev/null -w '%{http_code}' \
  "http://127.0.0.1:${PORT}/.well-known")"
[[ "${well_dir_code}" == "301" ]] || {
  printf 'ERROR: /.well-known returned %s\n' "${well_dir_code}" >&2
  exit 1
}
if ! grep -Eqi '^location:[[:space:]]+(https?://[^/[:space:]]+(:[0-9]+)?)?/\.well-known/[[:space:]]*$' "${well_dir_headers}"; then
  printf 'ERROR: /.well-known Location is not /.well-known/\n' >&2
  printf '%s\n' "$(cat "${well_dir_headers}")" >&2
  exit 1
fi
assert_headers "GET /.well-known" "$(cat "${well_dir_headers}")"
if grep -qiE '^cache-control:.*(max-age=31536000|immutable)' "${well_dir_headers}"; then
  printf 'ERROR: /.well-known redirect is cached for too long\n' >&2
  cat "${well_dir_headers}" >&2
  exit 1
fi
rm -f "${well_dir_headers}"
well_code="$(curl -sS -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PORT}/.well-known/security.txt")"
[[ "${well_code}" == "200" ]] || {
  printf 'ERROR: /.well-known/security.txt returned %s\n' "${well_code}" >&2
  exit 1
}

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
