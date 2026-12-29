# Website development notes

Details for people working on shellui.com. The [README](../README.md) has the short version.

## Stack

- **[Eleventy 3](https://www.11ty.dev/)** - static HTML pages
- **[Tailwind CSS v4](https://tailwindcss.com/)** - compiled at build time (no CDN)
- **[Tailwind Plus Elements](https://tailwindcss.com/plus/ui-blocks/documentation/elements)** - licensed interactive HTML (`el-*` custom elements) for Plus UI blocks
- **[Alpine.js](https://alpinejs.dev/)** - light interactivity in `src/blocks/`
- **[esbuild](https://esbuild.github.io/)** - bundles the React islands in `src/islands/`

Islands are the exception to the Alpine rule: one page lazy-loads one React bundle for a single piece it cannot express in Alpine. `/architecture/` uses [`@xyflow/react`](https://reactflow.dev/) for the stack graph. Each island builds to `_site/assets/js/<name>.island.js` with its CSS inlined, and a small loader in `src/assets/js/` imports it when the mount point scrolls into view. Every other page stays on the Eleventy plus Alpine budget. Ship a static fallback in the Nunjucks so the page works without the bundle.

Paste Tailwind Plus HTML into layouts or `{% demo "name" %}` blocks. Demos are real HTML (no iframes). `content/` is IA notes and is not published, except `content/guidelines/*.md` (canonical guidelines). `design.md` is also copied to the site root as `/design.md`.

## Open Graph images

Every page that uses `layouts/base.njk` gets a **1200×630** PNG at build time (`/og/<slug>.png`), styled from brand kit v1 (default, docs, blog, and changelog templates). [Satori](https://github.com/vercel/satori) renders React markup to SVG; `@resvg/resvg-js` rasterizes it. Inter comes from `@fontsource/inter`.

- **Metadata**: `tools/og/page-data.mjs` merges each template’s source front matter (via gray-matter) with Eleventy data before `resolve-meta.mjs` picks the template and copy. Overrides: `ogTemplate`, `ogTitle`, `ogDescription`, or `ogImage` (custom URL skips generation). Cache keys always include the page path so identical fallback copy cannot reuse one PNG across pages.
- **Build hook**: `eleventy.after` calls `tools/og/generate.mjs`, which **re-renders every PNG** (no cache reads) and logs `[og] <url> [template] <title>` for all 27 pages. Refresh committed samples with `./tools/regenerate-og-samples.sh`.
- **Head tags**: `base.njk` emits `og:image`, dimensions, alt text, and Twitter card fields; `eleventyComputed.js` sets absolute image URLs.
- **Verify**: `npm run verify` runs `tools/verify-og-images.mjs` (missing meta, missing PNG, or wrong dimensions fail the build).

Redirect stubs (`layout: false`) and non-HTML outputs (feed, sitemap, `llms.txt`) are excluded from generation and verification.

## Turnstile on the forms

The waitlist, newsletter, and request a demo forms post to email-service at `/api/v1/public/newsletters/<id>/subscribe`. Cloudflare Turnstile protects those posts.

Production builds write the public site key `0x4AAAAAAHIWJGLisAHjTP0a` into the form pages. Set `SHELLUI_TURNSTILE_SITE_KEY` only to override that value. The matching secret stays in email-service, never in this repo.

Local `npm start` leaves the widget off unless `SHELLUI_TURNSTILE_SITE_KEY` is set, so the forms still submit during development.

1. Keep a Managed Turnstile widget in Cloudflare for `shellui.com`.
2. Production image builds use the committed site key. The publish workflow can still pass `SHELLUI_TURNSTILE_SITE_KEY` as a build argument.
3. In email-service admin, each list (newsletter, waitlist, request a demo) stores the Turnstile site key and secret.

The browser sends the token as `turnstile_token`.

## Guidelines

Canonical rules live in [`content/guidelines/`](../content/guidelines/) (v2.0.0 in frontmatter). Humans read `/guidelines/` (hub), Brand, Foundations, Writing, Interface, and Print. Agents fetch `/design.md` (alias), `/llms.txt`, and `/llms-full.txt`. Skills live in the `shellui/skills` repo only. Tokens: `tokens/tokens.json`. Downloads: `/guidelines/brand/#downloads` (legacy `/brand-assets/` HTML fallback redirect; files stay under `/brand-assets/*`).

See [`AGENTS.md`](../AGENTS.md) for the short pointer.

## CI

GitHub Actions run on every pull request and on pushes to `develop` / `main`:

| Workflow | When | What |
| --- | --- | --- |
| `ci.yml` | PRs + pushes to `develop`/`main` | `npm ci`, production build, `_site` smoke checks, secret scan, `npm audit`, naming/hygiene, markdown link check, website image smoke test (including truncated access logs and syslog error logs) |
| `pre-release.yml` | PRs into `main` (and manual dispatch) | `package.json` ↔ `CHANGELOG.md` version alignment, no active Unreleased section, full build + verify |

Locally:

```bash
npm run build && npm run verify
npm run pre-release          # same checks as the develop → main gate
```

## Deploy

A GitHub release publishes the `shellui/website` image to Docker Hub (`.github/workflows/publish.yml`). Coolify runs that image on the VPS. Caddy terminates TLS in front of the container.

After that publish succeeds, `.github/workflows/indexnow.yml` submits the live sitemap to IndexNow. You can run the workflow by hand. It reads `https://shellui.com/sitemap.xml`, so the list is the sitemap shellui.com is serving at that moment.

Missing URLs are served from `_site/404.html` at the site root. nginx `error_page` uses that file. Do not publish `/404/index.html`.

### Production image

The image is a multi-stage build. Node 26 compiles the site, then `nginxinc/nginx-unprivileged:1.31-alpine-slim` serves it on port `8080` as user `101`. `GET /health` returns `200`.

```bash
docker build -t shellui-website:dev .
docker run --rm -p 8080:8080 shellui-website:dev
```

Run notes for Docker Hub are in [`docker/README.md`](../docker/README.md).

### Access logs

The image logs each response as one JSON line and skips `GET /health`. The client address is the last `X-Forwarded-For` value, which is the address Caddy appends. IPv4 is written with the last octet set to `0`. IPv6 keeps the first 48 bits.

The path drops the query string and stops at 200 characters. The User-Agent stops at 200 characters. The Referer is omitted.

Set `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` on the Coolify service to the SigNoz host and UDP port. The tag defaults to `website`. With that address set, syslog is the only access log. With it unset, the same line goes to stdout.

The image default log (full client IP) is off. The field list is in the [Docker image readme](../docker/README.md).

### Error logs

nginx writes `error_log` to stderr at `crit` or more severe when `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` is unset. Local Docker logs keep critical failures.

With the address set, nginx writes `error_log` to the same syslog server at `warn` or more severe. The tag is `SHELLUI_ACCESS_LOG_SYSLOG_TAG`, and the default is `website`. stderr does not receive a copy.

An error line can include the request, the query string, and the Referer. The collector receives that line.

### Security headers

The image sends [`infra/security-headers.json`](../infra/security-headers.json) on every response, including `/health` and early errors such as 400. nginx does not serve dotfiles. `/.well-known` redirects to `/.well-known/`. nginx does not keep a second copy of the header values. Rollout notes: [`docs/deploy-security-headers.md`](deploy-security-headers.md).

```bash
./tools/verify-security-headers.sh http://127.0.0.1:8080/
```

`.github/workflows/security-headers.yml` checks `https://shellui.com/` every Monday at 12:00 UTC. You can run it by hand.

Dependabot watches `package-lock.json` and GitHub Actions (`.github/dependabot.yml`). Nunjucks autoescape and intentional raw HTML are documented in [`docs/security-html-policy.md`](security-html-policy.md).

