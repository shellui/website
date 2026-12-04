# Security headers for shellui.com

shellui.com is still GitHub Pages. Pages cannot send response headers. The production target is the `shellui/website` image on the VPS. nginx in that image sends the headers in [`infra/security-headers.json`](../infra/security-headers.json). The weekly header check stays paused until DNS points at that image.

## Image

The image listens on port `8080` as user `101`. `GET /health` returns `200` and the body `ok`.

```bash
docker build -t shellui-website:dev .
docker run --rm -p 8080:8080 shellui-website:dev
```

A GitHub release publishes `shellui/website` to Docker Hub. GitHub Pages (`.github/workflows/pages.yml`) still deploys `main` until DNS moves.

Put TLS in front of the container. Browsers ignore `Strict-Transport-Security` on plain HTTP. HSTS is `max-age=31536000; includeSubDomains` and does not include `preload`.

## Content-Security-Policy

`infra/security-headers.json` is the only header list. The image build writes it into the nginx snippet.

`script-src` allows `'self'`, the hash of `src/_includes/theme-boot.js`, and `'unsafe-eval'`. Alpine evaluates template expressions with `new Function`, so `'unsafe-eval'` stays. The theme boot script stays inline so the first paint can set the dark theme. Its hash replaces `'unsafe-inline'`. `style-src` still allows `'unsafe-inline'` for style attributes.

`frame-ancestors 'none'` and `X-Frame-Options: DENY` keep the marketing site out of frames.

## Check

Against the running image:

```bash
./tools/verify-security-headers.sh http://127.0.0.1:8080/
```

Against production, after DNS moves:

```bash
./tools/verify-security-headers.sh https://shellui.com/
```

The manual workflow `.github/workflows/security-headers.yml` stays available. Its weekly schedule stays off until the public site is served by this image.
