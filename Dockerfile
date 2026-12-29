# syntax=docker/dockerfile:1

# Static Shellui website. The image holds no secrets.
# Response headers are generated from infra/security-headers.json.
# Access logs are truncated. SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS sends access
# and error logs by UDP syslog.

FROM --platform=$BUILDPLATFORM node:26.13.1-alpine@sha256:6bd9ab43c0ec0190ca7b2d193906cb8b7edf6e7f4afa43ddeccd6452710bffb5 AS build

WORKDIR /src/website

COPY package.json package-lock.json ./
RUN npm ci

COPY . .
# Public site key only. Empty falls back to the committed production key.
ARG SHELLUI_TURNSTILE_SITE_KEY=""
ENV SHELLUI_TURNSTILE_SITE_KEY=$SHELLUI_TURNSTILE_SITE_KEY
RUN npm run build \
 && node tools/verify-csp.mjs \
 && node tools/render-nginx-security-headers.mjs /tmp/security-headers.conf

FROM nginxinc/nginx-unprivileged:1.31-alpine-slim@sha256:a8cb0f33d51fa107c96fd2bd3a71aaf564ec131e9d2bdf8700944f0ed8b170d7

# Tag for syslog. The address is unset, so the access log goes to stdout
# and the error log goes to stderr at crit.
ENV SHELLUI_ACCESS_LOG_SYSLOG_TAG=website

USER root
# The base image logs the full client IP to stdout via /var/log/nginx/access.log.
# Turn that sink off. The error log path is a symlink to stderr: replace it
# with a snippet. docker/45-shellui-access-log.sh picks syslog or the local sinks.
RUN set -eu \
 && mkdir -p /etc/nginx/snippets \
 && chown 101:101 /etc/nginx/snippets \
 && grep -qE 'access_log[[:space:]]+/var/log/nginx/access\.log' /etc/nginx/nginx.conf \
 && sed -i -E 's|^[[:space:]]*access_log[[:space:]]+/var/log/nginx/access\.log[[:space:]]+[^;]+;|    access_log off;|' /etc/nginx/nginx.conf \
 && grep -q 'access_log off;' /etc/nginx/nginx.conf \
 && ! grep -q '/var/log/nginx/access.log' /etc/nginx/nginx.conf \
 && grep -qE 'error_log[[:space:]]+/var/log/nginx/error\.log' /etc/nginx/nginx.conf \
 && sed -i -E 's|^[[:space:]]*error_log[[:space:]]+/var/log/nginx/error\.log[[:space:]]+[^;]+;|include /tmp/shellui-error-log.conf;|' /etc/nginx/nginx.conf \
 && grep -q 'include /tmp/shellui-error-log.conf;' /etc/nginx/nginx.conf \
 && ! grep -q '/var/log/nginx/error.log' /etc/nginx/nginx.conf \
 && printf 'access_log /dev/stdout shellui_access;\n' > /tmp/shellui-access-log.conf \
 && printf 'error_log stderr crit;\n' > /tmp/shellui-error-log.conf \
 && chown 101:101 /tmp/shellui-access-log.conf /tmp/shellui-error-log.conf \
 && chmod 644 /tmp/shellui-access-log.conf /tmp/shellui-error-log.conf
COPY docker/45-shellui-access-log.sh /docker-entrypoint.d/45-shellui-access-log.sh
RUN chmod 755 /docker-entrypoint.d/45-shellui-access-log.sh
USER 101

COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /tmp/security-headers.conf /etc/nginx/snippets/security-headers.conf
COPY --from=build /src/website/_site /usr/share/nginx/html

RUN nginx -t

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/health || exit 1
