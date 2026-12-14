#!/usr/bin/env bash
# Run a built website image and check /health plus the security headers.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${1:-shellui-website:ci}"
NAME="${2:-shellui-website-smoke}"
PORT="${PORT:-8080}"

docker run --rm --entrypoint nginx "${IMAGE}" -t
docker run --rm --entrypoint sh "${IMAGE}" -c \
  'test -x /docker-entrypoint.d/45-shellui-access-log.sh && test "$(stat -c %u /tmp/shellui-access-log.conf)" = 101 && test "$(stat -c %u /tmp/shellui-error-log.conf)" = 101 && test "$(cat /tmp/shellui-error-log.conf)" = "error_log stderr crit;" && grep -qx "include /tmp/shellui-error-log.conf;" /etc/nginx/nginx.conf && ! grep -q "/var/log/nginx/error.log" /etc/nginx/nginx.conf'
if ! docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "${IMAGE}" \
  | grep -qx 'SHELLUI_ACCESS_LOG_SYSLOG_TAG=website'; then
  printf 'ERROR: image is missing SHELLUI_ACCESS_LOG_SYSLOG_TAG=website\n' >&2
  exit 1
fi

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

assert_absent() {
  local label="$1"
  local needle="$2"
  shift 2
  if grep -a -F -q -e "${needle}" "$@"; then
    printf 'ERROR: %s contains %s\n' "${label}" "${needle}" >&2
    grep -a -F -n -e "${needle}" "$@" >&2 || true
    exit 1
  fi
}

assert_present() {
  local label="$1"
  local needle="$2"
  local file="$3"
  if ! grep -a -F -q -e "${needle}" "${file}"; then
    printf 'ERROR: %s missing %s\n' "${label}" "${needle}" >&2
    cat "${file}" >&2
    exit 1
  fi
}

request_privacy_log() {
  local base="$1"
  curl -fsS -o /dev/null \
    -H 'X-Forwarded-For: 203.0.113.77' \
    -H 'Referer: https://example.invalid/from-page?token=REFERERQUERY99' \
    "${base}/?token=SECRET"
  curl -fsS -o /dev/null \
    -H 'X-Forwarded-For: 198.51.100.23, 203.0.113.77' \
    -H 'Referer: https://example.invalid/from-page?token=REFERERQUERY99' \
    "${base}/?token=SECRET"
}

assert_log_omits_private_fields() {
  local label="$1"
  shift
  assert_absent "${label}" '203.0.113.77' "$@"
  assert_absent "${label}" '198.51.100' "$@"
  assert_absent "${label}" 'SECRET' "$@"
  assert_absent "${label}" 'REFERERQUERY99' "$@"
  assert_absent "${label}" 'example.invalid' "$@"
  assert_absent "${label}" 'token=' "$@"
  assert_absent "${label}" '"path":"/health"' "$@"
}

stdout_log="$(mktemp)"
stderr_log="$(mktemp)"
request_privacy_log "http://127.0.0.1:${PORT}"
found=0
for _ in $(seq 1 20); do
  docker logs "${NAME}" >"${stdout_log}" 2>"${stderr_log}"
  if grep -a -F -q -e '"client_ip":"203.0.113.0"' "${stdout_log}"; then
    found=1
    break
  fi
  sleep 0.5
done
if [[ "${found}" -ne 1 ]]; then
  printf 'ERROR: stdout access log missing truncated client_ip\n' >&2
  printf '--- stdout ---\n' >&2
  cat "${stdout_log}" >&2
  printf '--- stderr ---\n' >&2
  cat "${stderr_log}" >&2
  exit 1
fi
assert_present "stdout access log" '"client_ip":"203.0.113.0"' "${stdout_log}"
assert_log_omits_private_fields "stdout access log" "${stdout_log}" "${stderr_log}"

stdout_conf="$(docker exec "${NAME}" cat /tmp/shellui-access-log.conf)"
[[ "${stdout_conf}" == 'access_log /dev/stdout shellui_access;' ]] || {
  printf 'ERROR: stdout mode access log config is %s\n' "${stdout_conf}" >&2
  exit 1
}
main_access="$(docker exec "${NAME}" grep 'access_log' /etc/nginx/nginx.conf)"
[[ "${main_access}" == *'access_log off;'* ]] || {
  printf 'ERROR: image default access_log was not turned off: %s\n' "${main_access}" >&2
  exit 1
}
if printf '%s\n' "${main_access}" | grep -E -q 'access\.log|/dev/stdout|syslog:'; then
  printf 'ERROR: image nginx.conf still has a default access log sink\n' >&2
  printf '%s\n' "${main_access}" >&2
  exit 1
fi
if docker exec "${NAME}" grep -q '/var/log/nginx/error.log' /etc/nginx/nginx.conf; then
  printf 'ERROR: image nginx.conf still logs errors to the stderr symlink\n' >&2
  exit 1
fi
if ! docker exec "${NAME}" grep -qx 'include /tmp/shellui-error-log.conf;' /etc/nginx/nginx.conf; then
  printf 'ERROR: image nginx.conf does not include the error log snippet\n' >&2
  exit 1
fi
stdout_err_conf="$(docker exec "${NAME}" cat /tmp/shellui-error-log.conf)"
[[ "${stdout_err_conf}" == 'error_log stderr crit;' ]] || {
  printf 'ERROR: stdout mode error log config is %s\n' "${stdout_err_conf}" >&2
  exit 1
}
if docker exec "${NAME}" grep -nE 'http_referer|real_ip|realip' /etc/nginx/conf.d/default.conf; then
  printf 'ERROR: default.conf logs Referer or loads realip\n' >&2
  exit 1
fi

assert_refuses_env() {
  local name="$1"
  local env_name="$2"
  local env_value="$3"
  local expect="$4"
  local running="true"
  local logs=""
  docker rm -f "${name}" >/dev/null 2>&1 || true
  docker run -d --name "${name}" -e "${env_name}=${env_value}" "${IMAGE}" >/dev/null
  for _ in $(seq 1 20); do
    running="$(docker inspect -f '{{.State.Running}}' "${name}")"
    if [[ "${running}" != "true" ]]; then
      break
    fi
    sleep 0.5
  done
  logs="$(docker logs "${name}" 2>&1 || true)"
  docker rm -f "${name}" >/dev/null 2>&1 || true
  if [[ "${running}" == "true" ]]; then
    printf 'ERROR: %s did not stop the container\n' "${env_name}" >&2
    printf '%s\n' "${logs}" >&2
    exit 1
  fi
  if ! printf '%s\n' "${logs}" | grep -F -q "${expect}"; then
    printf 'ERROR: %s did not report the validation failure\n' "${env_name}" >&2
    printf '%s\n' "${logs}" >&2
    exit 1
  fi
}

assert_refuses_env "${NAME}-bad-address" \
  SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS '127.0.0.1:55140,facility=local0' \
  'SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS must be host:port'
assert_refuses_env "${NAME}-bad-tag" \
  SHELLUI_ACCESS_LOG_SYSLOG_TAG 'web site' \
  'SHELLUI_ACCESS_LOG_SYSLOG_TAG must be letters, digits and underscores'

# Syslog must be the only access sink. Host networking reaches a UDP listener on 127.0.0.1.
docker stop "${NAME}" >/dev/null
# Published port 8080 has to be free before the host-network container binds it.
sleep 1
SYSLOG_NAME="${NAME}-syslog"
SYSLOG_PORT=55140
UDP_PID=""
syslog_capture="$(mktemp)"
cleanup_syslog() {
  if [[ -n "${UDP_PID}" ]]; then
    kill "${UDP_PID}" >/dev/null 2>&1 || true
    wait "${UDP_PID}" >/dev/null 2>&1 || true
    UDP_PID=""
  fi
  docker rm -f "${SYSLOG_NAME}" >/dev/null 2>&1 || true
}
trap cleanup_syslog EXIT

# A second bind on this port races the listener and makes it exit. The ready
# file is created only after the listener holds the port.
syslog_ready="${syslog_capture}.ready"
rm -f "${syslog_ready}"
python3 - "${SYSLOG_PORT}" "${syslog_capture}" "${syslog_ready}" <<'PY' &
import socket
import sys
import time

port = int(sys.argv[1])
path = sys.argv[2]
ready = sys.argv[3]
sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
deadline = time.monotonic() + 5
while True:
    try:
        sock.bind(("127.0.0.1", port))
        break
    except OSError:
        if time.monotonic() >= deadline:
            raise
        time.sleep(0.05)
with open(ready, "w", encoding="ascii") as handle:
    handle.write("ok\n")
sock.settimeout(60)
chunks = []
try:
    while True:
        data, _addr = sock.recvfrom(65535)
        chunks.append(data)
        sock.settimeout(2)
except socket.timeout:
    pass
with open(path, "wb") as handle:
    handle.write(b"\n".join(chunks))
raise SystemExit(0 if chunks else 1)
PY
UDP_PID=$!

bound=0
for _ in $(seq 1 50); do
  if [[ -f "${syslog_ready}" ]]; then
    bound=1
    break
  fi
  sleep 0.1
done
if [[ "${bound}" -ne 1 ]]; then
  printf 'ERROR: syslog listener did not bind\n' >&2
  exit 1
fi

docker rm -f "${SYSLOG_NAME}" >/dev/null 2>&1 || true
docker run -d --name "${SYSLOG_NAME}" --network host \
  -e "SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS=127.0.0.1:${SYSLOG_PORT}" \
  "${IMAGE}" >/dev/null

ready=0
for _ in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 1
done
if [[ "${ready}" -ne 1 ]]; then
  printf 'ERROR: syslog-mode /health did not return\n' >&2
  docker logs "${SYSLOG_NAME}" >&2 || true
  exit 1
fi

syslog_conf="$(docker exec "${SYSLOG_NAME}" cat /tmp/shellui-access-log.conf)"
[[ "${syslog_conf}" == "access_log syslog:server=127.0.0.1:${SYSLOG_PORT},tag=website shellui_access;" ]] || {
  printf 'ERROR: syslog access log config is %s\n' "${syslog_conf}" >&2
  exit 1
}
syslog_err_conf="$(docker exec "${SYSLOG_NAME}" cat /tmp/shellui-error-log.conf)"
expected_err="$(printf 'error_log syslog:server=127.0.0.1:%s,tag=website warn;\nerror_log /dev/null emerg;\n' "${SYSLOG_PORT}")"
[[ "${syslog_err_conf}" == "${expected_err}" ]] || {
  printf 'ERROR: syslog error log config is %s\n' "${syslog_err_conf}" >&2
  exit 1
}

# An unreadable file logs the request line at crit. That line must reach syslog
# and must not show up on stdout or stderr.
docker exec -u 0 "${SYSLOG_NAME}" sh -c 'printf x >/usr/share/nginx/html/unreadable-error-check.txt && chmod 000 /usr/share/nginx/html/unreadable-error-check.txt'
request_privacy_log "http://127.0.0.1:${PORT}"
curl -sS -o /dev/null \
  -H 'Referer: https://error-referer.invalid/page?err=ERRREFERER99' \
  "http://127.0.0.1:${PORT}/unreadable-error-check.txt?err=ERRQUERY99"
set +e
wait "${UDP_PID}"
udp_status=$?
set -e
UDP_PID=""
if [[ "${udp_status}" -ne 0 ]]; then
  printf 'ERROR: syslog listener received no access line\n' >&2
  docker logs "${SYSLOG_NAME}" >&2 || true
  exit 1
fi
assert_present "syslog access log" '"client_ip":"203.0.113.0"' "${syslog_capture}"
assert_log_omits_private_fields "syslog access log" "${syslog_capture}"
assert_present "syslog error log" 'Permission denied' "${syslog_capture}"
assert_present "syslog error log" 'ERRQUERY99' "${syslog_capture}"
assert_present "syslog error log" 'ERRREFERER99' "${syslog_capture}"

syslog_out="$(mktemp)"
syslog_err="$(mktemp)"
docker logs "${SYSLOG_NAME}" >"${syslog_out}" 2>"${syslog_err}"
assert_absent "syslog mode container logs" '"client_ip"' "${syslog_out}" "${syslog_err}"
assert_absent "syslog mode container logs" '203.0.113' "${syslog_out}" "${syslog_err}"
assert_log_omits_private_fields "syslog mode container logs" "${syslog_out}" "${syslog_err}"
assert_absent "syslog mode container logs" 'Permission denied' "${syslog_out}" "${syslog_err}"
assert_absent "syslog mode container logs" 'ERRQUERY99' "${syslog_out}" "${syslog_err}"
assert_absent "syslog mode container logs" 'ERRREFERER99' "${syslog_out}" "${syslog_err}"
assert_absent "syslog mode container logs" 'error-referer.invalid' "${syslog_out}" "${syslog_err}"

rm -f "${stdout_log}" "${stderr_log}" "${syslog_capture}" "${syslog_ready}" "${syslog_out}" "${syslog_err}"
trap - EXIT
cleanup_syslog

printf 'OK: website image smoke test\n'
