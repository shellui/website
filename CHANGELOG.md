# Change Log

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/)
and this project adheres to [Semantic Versioning](http://semver.org/).

<!---
## [Unreleased] - yyyy-mm-dd

### ✨ Feature - for new features
### 🛠 Improvements - for general improvements
### 🚨 Changed - for changes in existing functionality
### ⚠️ Deprecated - for soon-to-be removed features
### 📚 Documentation - for documentation update
### 🗑 Removed - for removed features
### 🐛 Bug Fixes - for any bug fixes
### 🔒 Security - in case of vulnerabilities
### 🏗 Chore - for tidying code

See for sample https://raw.githubusercontent.com/favoloso/conventional-changelog-emoji/master/CHANGELOG.md
-->

## [0.12.0] - 2026-12-29

### 🔒 Security

- Waitlist, newsletter, and request a demo forms load Cloudflare Turnstile on production builds with site key `0x4AAAAAAHIWJGLisAHjTP0a`. The widget sends `turnstile_token` with the subscribe POST. Local `npm start` keeps the forms working without the widget unless `SHELLUI_TURNSTILE_SITE_KEY` is set.

## [0.11.1] - 2026-12-14

### 🗑 Removed

- Removed the GitHub Pages deploy (`CNAME` and `.github/workflows/pages.yml`). shellui.com is the `shellui/website` image on the VPS: Coolify runs the container, and Caddy terminates TLS. A GitHub release publishes the image to Docker Hub.

### 🛠 Improvements

- IndexNow runs after the Docker image publish succeeds, and on manual dispatch. It reads the live sitemap on shellui.com.
- The weekly security-header check is on again. It requests `https://shellui.com/`.

### 📚 Documentation

- README, development notes, and the security-header notes describe the Docker image on the VPS.

### 🔒 Security

- Access logs store a truncated client address: the last `X-Forwarded-For` value, IPv4 with the last octet set to `0`, IPv6 kept to the first 48 bits, and `-` for anything else. The path drops the query string and stops at 200 characters. The User-Agent stops at 200 characters. The Referer is omitted. `GET /health` is not logged.
- Set `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` to the SigNoz host and UDP port to send that JSON line over syslog. The tag defaults to `website`. With the address set, syslog is the only access log. With it unset, the same line goes to stdout. The image default log (full client IP) is off.
- With `SHELLUI_ACCESS_LOG_SYSLOG_ADDRESS` set, `error_log` goes to that syslog sink at `warn` or more severe. The tag matches the access log. stderr is not an error log destination. With the address unset, `error_log` stays on stderr at `crit` or more severe.

## [0.11.0] - 2026-12-08

### ✨ Feature

- Blog post: One sign-in for your apps, backends, CLI and agents.

## [0.10.1] - 2026-12-05

### 🛠 Improvements

- nginx caches `/assets/` (query-fingerprinted JS, CSS, and fonts) for one year as `immutable`. Unhashed images under `/img/` and the root favicon files use `public, max-age=86400, stale-while-revalidate=604800`. HTML, `robots.txt`, `sitemap.xml`, `llms.txt`, and other entry points keep `no-cache` and ETag so deploys show up after a revalidation. Text responses stay gzip compressed.

## [0.10.0] - 2026-12-04

### 🔒 Security

- The production image `shellui/website` serves the static site with unprivileged nginx and sends the headers in `infra/security-headers.json`, including on `/health`. HSTS keeps `includeSubDomains` and omits preload. The theme boot script is hashed, so `script-src` drops `'unsafe-inline'`. Alpine still needs `'unsafe-eval'`. nginx does not serve dotfiles. `/.well-known/` stays public.
- nginx serves 400 and other early errors from `/404.html`, so those responses send the same security headers. `/.well-known` redirects to `/.well-known/`. The publish workflow records the image digest.
- GitHub Pages still deploys on push to `main` until DNS moves to the image.
- Theme updates are posted only to the parent origin, never to `*`, and CI actions are pinned to commit SHAs.
- The image build runs the static site build on the runner's own platform, so the multi-arch publish does not build it under emulation.

## [0.9.2] - 2026-12-01

### 🏗 Chore

- Dependencies updated: `@xyflow/react` 13, `@shellui/sdk` 0.8.7, Eleventy 3.1.8, Tailwind CSS 4.3.5 and Shiki 4.6. CI and Pages builds now run on Node.js 26 (Active LTS), and `.nvmrc` pins 26.13.1 for local work.

## [0.9.1] - 2026-11-26

### 🐛 Bug Fixes

- MCP access copy now separates account and project rules. Full access runs non-destructive account writes with no approval, and an account destructive tool is refused unless it was allowed at consent. Project tools for identity, storage, hosting, and email open at Ask, and a destructive project call returns an approval link only an owner can use.

### 🛠 Improvements

- MCP docs links go to the public connector on docs.shellui.com.
- The 0.9.0 changelog line now says each section has its own visual. The guidelines changelog lists Design 2.1.0.

## [0.9.0] - 2026-11-26

### ✨ Feature

- CLI, MCP, and OpenTelemetry pages under Developers. Each page has a feature header and several sections, and each section has its own visual.
- The MCP page documents `https://ai.shellui.com/mcp` only. You choose how much an agent can do, and writes wait for your approval by default.
- OpenTelemetry covers trace and metric export to a backend you run. Logs carry trace and span ids and are not an OTLP signal.
- Homepage bento adds CLI, MCP, and OpenTelemetry tiles.

### 🛠 Improvements

- Homepage bento folds SAML SSO and SCIM into Sign-in included.
- Roadmap marks Smart Shell shipped in November 2026. Marketplace and Horizon stay planned.

### 🚨 Changed

- Writing 2.1.0, Brand 2.1.0, and Interface 2.2.0. Shellui is AI native. Shipped MCP, agent skills, and on-device AI can appear where they help. shellui.ai is where agents learn to use Shellui. Unreleased AI and marketplace teasers stay out.

### 🗑 Removed

- Homepage bento drops the Audit and privacy tile.

## [0.8.1] - 2026-11-04

### 📚 Documentation

- Privacy policy no longer shows TO CONFIRM placeholders, and the email retention and GitHub log entries are filled in.

## [0.8.0] - 2026-11-04

### ✨ Feature

- Blog post: How Shellui sandboxes your apps.
- Privacy policy page at /company/privacy/.

### 🛠 Improvements

- Legal notice rewritten for Shellui as a free and open-source project.
- Privacy notices on the waitlist, newsletter and request a demo forms.
- security.txt and the security page list security@shellui.com as the contact.
- Privacy link in the footer.
- Introducing Shellui Open Graph image shows the Shellui logo in black.
- Default blog Open Graph template draws the Shellui logo in white on dark.

### 🐛 Bug Fixes

- Changelog site check only looks for a Removed section in the 0.5.0 entry.

### 🏗 Chore

- Bump sharp from 0.34.5 to 0.35.5 in the dev dependencies group.

## [0.7.2] - 2026-10-29

### ✨ Feature

- Security page at /security/ and a security.txt file.
- Who it's for section on the homepage, after the feature overview.
- New page: An app shell for internal tools.
- New page: Shellui vs building it yourself.

### 🛠 Improvements

- Trust signals under the hero: MIT license, GitHub, self-hostable, security practices.
- Try the playground and Read the docs links under the waitlist form.
- Legal notice describes Shellui as a free and open-source project.
- Shellui for AI link to shellui.ai in the footer and under the agent prompt, and shellui.ai in the Organization sameAs.

### 🐛 Bug Fixes

- No horizontal scroll at 390px on the homepage and guidelines pages.
- Tab lists on feature pages pass Lighthouse accessibility checks.

## [0.7.1] - 2026-10-29

### 🛠 Improvements

- Homepage h1 now names Shellui.
- Longer, more descriptive title tag on /pricing/.
- BreadcrumbList structured data on /features/, /pricing/ and every guidelines page.
- Homepage hero dot animation starts after load, so it no longer competes with first paint.
- Accessibility: better contrast on homepage inline code, valid definition lists on the newsletter blocks.

## [0.7.0] - 2026-10-29

### ✨ Feature

- Interface guidelines add light and dark image rules and a `themedImage` shortcode for raster and SVG.
- Refresh the "Introducing Shellui" blog post for v0.7 with light and dark SVG cover and list thumbnail, and a PNG Open Graph image.
- Blog post "Introducing Shellui" rewritten by Sébastien Barbier, same URL.
- Blog shows Sébastien Barbier's profile photo as the author avatar.
- Homepage hero adds a discreet dot field that reacts to the mouse.
- Homepage hero adds a faded wireframe Shellui S on wide screens, drawn once on load, with more space above the copy and less below.
- Homepage hero Shellui S draws in about 1 second and starts on the first frame.
- Features page shows a toaster illustration on the Apps and navigation card, animated on hover and focus.
- Apps and navigation page adds a "Components ready to use" grid with Toaster, Dialog, Modal, Drawer, and Action buttons cards.
- Apps and navigation page replaces the layout tiles with an interactive playground window that morphs between the seven layouts.
- Newsletter sign-up is back on at `/newsletter/` and on the home, contact, and features pages.
- Top bar adds "Log in" (dashboard) and "Join waitlist" (`/waitlist/`, double opt-in through email-service once a list key is set).
- Publish Shellui brand kit v1 (PDF) and brand assets v1 (ZIP), with unzipped logo, icon, Open Graph, social, and email files at stable `/brand-assets/*` paths. Brand kit source lives under `tools/brand-kit/` and reads `tokens/tokens.json`.
- Guidelines v2.0.0: hub with cards; Brand (downloads on `#downloads`), Foundations (generated tokens), Writing, Interface (merged design + web design), Print, and guidelines changelog. Agent surfaces: `/llms-full.txt`, trimmed `/design.md`, full `/guidelines/interface.md`, forever `/guidelines/web-design.md` copy.
- Self-hosted Inter on shellui.com (preload, swap, Latin subset). Text gold `#8A6300` / `#E8B84A` in dark mode via generated tokens.
- Open Graph images for guideline pages (`tools/og/guidelines.mjs`).
- Generate per-page Open Graph images at build time (1200×630, brand kit v1 templates via Satori and resvg). Every public page gets `og:image`, dimensions, and alt text; `npm run verify` checks PNG presence, size, and copy quality.

### 🛠 Improvements

- SEO: longer page titles and descriptions, IndexNow ping on deploy, and richer JSON-LD.

### 🚨 Changed

- Apps and navigation drawer animation shows the floating drawer: inset panel, rounded corners, and a softer backdrop in light and dark.
- Drawer card copy says the panel floats over the page, and the unused shell preview block and shell layout animation are removed.
- Layout playground, Apps and navigation visual, and homepage bento match the redesigned Shellui 0.7 layouts.
- Layout playground drops its own dot background, so only the windows desktop shows dots.
- Administration page, features card, and homepage bento tile are redesigned around the admin 0.8 panel, with a roles table and new light and dark visuals.
- Homepage bento gives File storage, Web and desktop, and Audit and privacy their own visuals, and the bento styles use site tokens only.
- Homepage bento tiles share one art height, padding, and dot background, drawings fit without cropping, and "See all features" is a centred outline button.
- Homepage bento, Apps and navigation intro, and features Apps card share a new "One shell for all your apps" visual that switches from Chat to Docs on hover.
- Remove links to unavailable hosted services and most service hostnames from copy and `llms.txt`.
- Legacy URLs (`/brand-assets/`, `/product/brand-assets/`, `/guidelines/design/`, `/guidelines/web-design/`) use HTML fallback redirects (`noindex`, canonical, `location.replace` with hash preserved). GitHub Pages serves the site directly (no edge 301s). Sitemap lists canonical guideline URLs only.
- Remove duplicated `website/skills/` (skills live in `shellui/skills` only).

### 📚 Documentation

- Review screenshots: `docs/guidelines-screens/` (hub and each guideline page, light and dark).
- Document the Open Graph build pipeline in `docs/development.md` and sample PNGs under `docs/og-samples/`.
- Correct brand guidelines: flat gold backgrounds for print and Open Graph; soft honey gold wash allowed on the website.
- Fix `undpadded` typo in web-design guidelines (`unpadded`).

### 🐛 Bug Fixes

- Remap `primary-ink` to `#8a6300` on light backgrounds and `#e8b84a` in dark mode so gold text meets WCAG AA without per-page `dark:text-primary` overrides.
### 🏗 Chore

- Update dependencies: @shellui/sdk 0.6.2, alpinejs 3.17.5, Eleventy 3.1.7, markdown-it 15.0.3, and shiki 4.5.0.

## [0.6.0] - 2026-10-08

### ✨ Feature

- Newsletter sign-up at `/newsletter/`, and on the home, contact, and features pages, turns on once a list key is set. Confirmation mail goes through email-service.

### 📚 Documentation

- Email page for sign-in mail, event mail, newsletters, and broadcasts.
- Authentication covers SCIM, SAML, and 15 OAuth providers, with brand-color marks.
- Webhooks and n8n are documented for identity, storage, hosting, and email.
- Architecture adds email-service beside identity, storage, and hosting.
- Pricing Free plan lists email, newsletters, and broadcasts.
- Features menu uses two columns on desktop.
- Product changelog and the homepage badge lead with Shellui 0.6.

### 🐛 Bug Fixes

- Changelog merge keeps the 0.6 notes and the newsletter entry, newest first.

## [0.5.2] - 2026-09-21

### 🐛 Bug Fixes

- React Flow graphs on Architecture / Authentication no longer flash blank on load (reserved skeleton until ready).

## [0.5.1] - 2026-09-18

### 🔒 Security

- Document GitHub Pages header limitation and add Cloudflare edge config (`infra/security-headers.json`, Transform Rules checklist, optional Worker). Verification: `tools/verify-security-headers.sh` and weekly `security-headers` workflow.
- Enable Dependabot for npm and GitHub Actions; standardize on npm (`package-lock.json`) and remove `pnpm-lock.yaml`.
- Enable Nunjucks autoescape; escape changelog inline HTML at build time; document intentional `| safe` usage in `docs/security-html-policy.md`.
- Self-host `@shellui/sdk@0.5.0` tiny (`/assets/js/shellui.tiny.js`) instead of loading from jsDelivr without Subresource Integrity.
- Pin upstream changelog fetch to shellui tag `v0.5.0` (commit `a0c1c907`) and escape HTML in build-time markdown rendering so remote release notes cannot inject script.

### 🛠 Improvements

- Changelog deploy: fetch shellui/shellui CHANGELOG on every build via GitHub releases API (`npm run fetch:changelog` / `prebuild`); bypass disk cache in CI. Homepage hero badge and changelog callout use latest product release, not `site.version`.
- Brand assets: show each logo once with SVG and PNG downloads on the same card; use checkerboard preview wells (near-white in light mode, mid-dark for light marks) so dark and light logos stay readable. Group Primary, Transparent, Documentation, and Playground under Logos; omit Files and the Documentation / Playground wordmarks from the press kit.

## [0.5.0] - 2026-09-16

### ✨ Feature

- Add `/llms.txt` agent index (product summary, curated links, CLI happy path) and point to it from the guidelines hub.
- Rebuild `/architecture/` around an interactive stack graph with two views: the full Shellui stack and the Supabase swap. Pan, zoom, keyboard controls, per-view deep links (`?stack=supabase`), and a static fallback when the bundle does not load.

### 🛠 Improvements

- Add React islands: `src/islands/` builds with esbuild to a page-scoped bundle that loads when its mount point scrolls into view. Only `/architecture/` ships one today.

### 📚 Documentation

- design.md v1.3.0 documents the island exception to the Eleventy plus Alpine stack rule.
- Add hosting-service to `/architecture/` (Docker image behind shellui.app) as the sixth stack piece, last in the graph and reference list.
- Keep Files and hosting-service (shellui.app all-in temporary deploys of the Browser group) in both architecture graph views; Supabase view shows the official mark on that project frame.
- Pin the homepage `@shellui/sdk` tiny script to jsDelivr `@0.5.0` (was `0.5.0-beta.3`).
- Curate the `/changelog/` latest entry for Shellui product 0.5.0: chrome actions, new init frameworks, OKLCH themes, layouts, CLI companion, identity login, and host detection. Deduplicate messy upstream notes and strip conflict markers.

### 🛠 Improvements

- Mark roadmap v0.5 Pixel Perfect as shipped (September 2026) and bump `site.version` to `0.5.0`.
- Add skip link, theme-color, color-scheme, touch-action, heading scroll-margin, and 44px hit targets on chrome controls.

### 📚 Documentation

- Apply writing, web design, and design.md across public pages: sentence-case headings, banned-word cleanup, no em dashes, quieter composition.
- Restore Shellui brand ambient (soft primary/amber hero wash). design.md v1.2.0 allows that signature glow; still rejects multi-color blobs.
- Add versioned guidelines (`content/guidelines/writing.md`, `web-design.md`, and `design.md`, v1.0.0) with agent skills under `skills/`.
- Publish a `/guidelines/` hub plus topic pages. Writing and web design render the same markdown. Design is a visual human handbook at `/guidelines/design/`; agents fetch lean `/design.md`.
- Link guidelines from the footer. Brand assets stay at `/brand-assets/` with a cross-link.
- Style GFM tables and H4s on markdown guidelines pages. Design swatches, type, and surfaces use shared token data so values cannot drift from `input.css`.
- Add `/llms.txt` agent index (product summary, curated links, CLI happy path) and point to it from the guidelines hub.

## [0.4.2] - 2026-09-07

### ✨ Feature

- Load `@shellui/sdk` tiny from jsDelivr (`@0.5.0-alpha.5`) so the site syncs with a parent Shellui shell out of the box.

### 🏗 Chore

- Add GitHub Actions for PR CI (build, security, links) and a develop→main pre-release checklist.

## [0.4.1] - 2026-08-29

### ✨ Feature

- Animate dark/light mode switches with a circular reveal from the toggle using the View Transitions API.

## [0.4.0] - 2026-08-22

### ✨ Feature

- Rebuild the site as Eleventy with Tailwind CSS, Tailwind Plus Elements, Alpine demo blocks, sitemap, and GitHub Pages deploy. Homepage content is unchanged from the previous landing page.
- Add a centered header with Features, Developers, Pricing, Docs, and Blog. Features, Developers, Pricing, and Blog are work-in-progress pages; Docs points to docs.shellui.com.
- Use the Tailwind Plus simple-centered hero on the homepage.
- Add the official blog with a full-width post list and a first article, Introducing Shellui.
- Make the header responsive with a mobile hamburger menu; dark mode moves into the menu on small screens.
- Add feature sub-pages for microfrontend, authentication, and storage.
- Add a Features flyout menu in the header with links to each sub-page.
- Add a custom 404 page at `/404.html` so GitHub Pages can serve it for missing URLs.

### 🛠 Improvements

- Drop the custom warm palette and self-hosted fonts; use Tailwind CSS default colors and the system font stack, with a honey-gold primary accent.
- Remake the footer with navigation links and a made-in-Zurich tagline.

### 🐛 Bug Fixes

- Ship sized favicon assets (ICO, 16/32 PNG, 180px Apple touch icon) so the tab icon works on iPad and other devices.
- Bust cached assets with a content-hash query string instead of renaming files, so GitHub Pages' 10-minute HTML cache cannot request hashed URLs a new deploy already replaced.

## [0.3.0] - 2026-05-14

### ✨ Feature

- Update references to latest release Shellui v0.3.0
- Highlight authentication, legal documents, the identity-service backend, and optional in-app admin panels

## [0.2.0] - 2026-02-20

### ✨ Feature

- Update references to latest release Shellui v0.2.0

## [0.1.0] - 2026-02-09

### ✨ Feature

- First website version
