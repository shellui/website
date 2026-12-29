# Security headers for shellui.com

shellui.com is the `shellui/website` image on the VPS. nginx in that image sends the headers in [`infra/security-headers.json`](../infra/security-headers.json). Caddy terminates TLS in front of the container.

## Image

The image listens on port `8080` as user `101`. `GET /health` returns `200` and the body `ok`.

```bash
docker build -t shellui-website:dev .
docker run --rm -p 8080:8080 shellui-website:dev
```

A GitHub release publishes `shellui/website` to Docker Hub. Coolify runs that image on the VPS.

Put TLS in front of the container. Browsers ignore `Strict-Transport-Security` on plain HTTP. HSTS is `max-age=31536000; includeSubDomains` and does not include `preload`.

## Content-Security-Policy

`infra/security-headers.json` is the only header list. The image build writes it into the nginx snippet.

`script-src` allows `'self'`, the hash of `src/_includes/theme-boot.js`, `'unsafe-eval'`, and `https://challenges.cloudflare.com`. Alpine evaluates template expressions with `new Function`, so `'unsafe-eval'` stays. The theme boot script stays inline so the first paint can set the dark theme. Its hash replaces `'unsafe-inline'`. `style-src` still allows `'unsafe-inline'` for style attributes. `frame-src` and `connect-src` allow `https://challenges.cloudflare.com` for Cloudflare Turnstile on the waitlist, newsletter, and demo forms.

`frame-ancestors 'none'` and `X-Frame-Options: DENY` keep the marketing site out of frames.

## Check

Against the running image:

```bash
./tools/verify-security-headers.sh http://127.0.0.1:8080/
```

Against production:

```bash
./tools/verify-security-headers.sh https://shellui.com/
```

`.github/workflows/security-headers.yml` runs that check every Monday, and you can run it by hand.
