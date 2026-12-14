# Cloudflare

shellui.com is the `shellui/website` image on the VPS. nginx sends the headers in [`../security-headers.json`](../security-headers.json). See [the rollout notes](../../docs/deploy-security-headers.md).

Do not add a second copy of those headers in a Cloudflare transform rule. nginx reads the JSON at image build.
