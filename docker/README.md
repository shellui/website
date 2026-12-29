# Shellui website

This image serves the Shellui website and the guidelines. nginx serves the static build and sends the security headers from the repository.

## What the image contains

- **Base**: `nginxinc/nginx-unprivileged:1.31-alpine-slim`
- **Port**: `8080`
- **User**: `101` (non-root)
- **Health**: `GET /health` returns `200` and the body `ok`
- **Access log**: truncated JSON on stdout, or UDP syslog when `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` is set
- **Error log**: stderr at `crit` or more severe, or that same syslog sink at `warn` or more severe when the address is set

The image stores no secrets. It reads `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` and `SHELLUI_ACCESS_LOG_SYSLOG_TAG` for the access log and the error log. The publish workflow builds `linux/amd64` and `linux/arm64`.

## Run the image

```bash
docker run -p 8080:8080 shellui/website:latest
```

Open `http://127.0.0.1:8080/`. Put TLS in front of the container on the VPS. Browsers ignore `Strict-Transport-Security` on plain HTTP.

## Headers

The image build reads `infra/security-headers.json` and writes one nginx snippet. Responses send the same headers on success and on error pages, including nginx 400 responses:

- `Content-Security-Policy`, including `frame-ancestors 'none'`
- `X-Frame-Options: DENY`
- `X-Content-Type-Options: nosniff`
- `Referrer-Policy`
- `Permissions-Policy`
- `Strict-Transport-Security` with `includeSubDomains` and without `preload`

`script-src` allows `'self'`, the hash of the theme boot script, `'unsafe-eval'` for Alpine expressions, and `https://challenges.cloudflare.com`. `style-src` allows `'unsafe-inline'`. `frame-src` and `connect-src` allow `https://challenges.cloudflare.com` for Turnstile.

## Caching

- `/assets/` (JS, CSS, fonts, fingerprinted with a `?v=` query): `Cache-Control: public, max-age=31536000, immutable`
- `/img/` and the root favicon files: `Cache-Control: public, max-age=86400, stale-while-revalidate=604800`
- HTML and other entry points (`robots.txt`, `sitemap.xml`, `llms.txt`, feeds): `Cache-Control: no-cache`, with ETag
- Error pages also send `no-cache`. nginx still emits ETag and compresses text with gzip. This image does not include a brotli module.

## Image tags

The publish workflow pushes these tags:

- **`X.Y.Z`**: release version, such as `0.10.0` from tag `v0.10.0`
- **`X.Y`**: major and minor, such as `0.10`
- **`latest`**: the highest stable release

A pre-release, or a stable tag below the highest, leaves `latest` on the highest stable release.

## Access logs

nginx writes one JSON line per response. `GET /health` is not logged. The line uses the `shellui_access` format in `docker/nginx.conf`.

The client address is the last value in `X-Forwarded-For`. Caddy appends that value, so the log follows the connecting client.

IPv4 is written with the last octet set to `0`. IPv6 keeps the first 48 bits. Any other value is `-`.

The path has no query string and stops at 200 characters. The User-Agent stops at 200 characters. The Referer header is not logged.

Set `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` to the SigNoz host and User Datagram Protocol (UDP) port. `SHELLUI_ACCESS_LOG_SYSLOG_TAG` defaults to `website`.

The address allows letters, digits, `.`, `:`, `_`, and `-`. The tag allows letters, digits, and `_`. Any other character stops the container.

With the address set, syslog is the only access log. With the address unset, the same JSON line goes to stdout. The image default log, which stored the full client IP and the Referer, is turned off.

```bash
docker run --rm -p 8080:8080 \
  -e SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS=192.0.2.10:514 \
  shellui/website:latest
```

`192.0.2.10:514` stands in for the SigNoz syslog host and UDP port.

## Error logs

nginx writes `error_log` to stderr at `crit` or more severe when `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` is unset. Local Docker logs keep critical failures.

With the address set, nginx writes `error_log` to that syslog server at `warn` or more severe. The tag is `SHELLUI_ACCESS_LOG_SYSLOG_TAG`, and the default is `website`. stderr does not receive a copy.

An error line can include the request, the query string, and the Referer. The collector receives that line. The address and tag rules match the access log.

## Health check

The image health check runs wget against `http://127.0.0.1:8080/health`. It runs every 30s, with a 3s timeout, a 5s start period, and 3 retries. nginx returns `200` and the body `ok`.

## Source and license

- [GitHub repository](https://github.com/shellui/website)
- [Changelog](https://github.com/shellui/website/blob/develop/CHANGELOG.md)
- [MIT license](https://github.com/shellui/website/blob/develop/LICENSE)
- [Shellui](https://shellui.com)
