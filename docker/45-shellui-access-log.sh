#!/bin/sh
# Picks where nginx writes the access log and the error log.
# Set SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS (host:port, UDP) to send both to the
# log collector. The error log is warn on that sink. Without the address, the
# access log goes to stdout and the error log goes to stderr at crit.
# The visitor IP in the access log is already truncated by nginx.conf.
set -eu

out=/tmp/shellui-access-log.conf
err=/tmp/shellui-error-log.conf
address="${SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS:-}"
tag="${SHELLUI_ACCESS_LOG_SYSLOG_TAG:-shellui_site}"

case "$tag" in
  *[!A-Za-z0-9_]*) echo "SHELLUI_ACCESS_LOG_SYSLOG_TAG must be letters, digits and underscores" >&2; exit 1 ;;
esac

if [ -z "$address" ]; then
  printf 'access_log /dev/stdout shellui_access;\n' > "$out"
  printf 'error_log stderr crit;\n' > "$err"
else
  case "$address" in
    *[!A-Za-z0-9.:_-]*) echo "SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS must be host:port" >&2; exit 1 ;;
  esac
  printf 'access_log syslog:server=%s,tag=%s shellui_access;\n' "$address" "$tag" > "$out"
  # nginx opens the compiled-in error log unless main has a file error_log.
  # In this image that path is a symlink to stderr. /dev/null is the file,
  # at emerg so request errors are not written there. nginx then points
  # stderr at /dev/null, so Docker logs do not receive the error line.
  printf 'error_log syslog:server=%s,tag=%s warn;\nerror_log /dev/null emerg;\n' "$address" "$tag" > "$err"
fi
