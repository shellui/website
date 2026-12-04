# Cloudflare

shellui.com is still served by GitHub Pages until DNS moves. Pages cannot send response headers. The website image sends the headers in [`../security-headers.json`](../security-headers.json). See [the rollout notes](../../docs/deploy-security-headers.md).

Do not add a second copy of those headers in a Cloudflare transform rule. nginx reads the JSON at image build.
