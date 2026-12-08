---
layout: layouts/post.njk
title: "One sign-in for your apps, backends, CLI and agents"
heading: One sign-in for your apps, backends, CLI and agents
lede: One identity server signs the tokens. The shell holds your session, backends verify tokens with published keys, and terminals and AI agents sign in with a device code. Here is the whole picture, and what is still missing.
description: "An overview of Shellui authentication: one sign-in across apps, JWKS for backends, OAuth 2.0 and OpenID Connect, sign-in providers, and device authorization for the CLI and AI agents."
date: 2026-12-08
author: Shellui Team
authorRole: Shellui maintainers
category: Engineering
image: /img/blog/shellui-sign-in-1200x630.png
thumbnailLight: /img/blog/shellui-sign-in-square-light.svg
thumbnailDark: /img/blog/shellui-sign-in-square-dark.svg
heroLight: /img/blog/shellui-sign-in-cover-light.svg
heroDark: /img/blog/shellui-sign-in-cover-dark.svg
imageAlt: A shell window with a sidebar, an identity server card holding a key, and two dashed app frames, each receiving a profile
ogImage: /img/blog/shellui-sign-in-1200x630.png
ogImageAlt: One sign-in for your apps, backends, CLI and agents
tags:
  - blog
---

A product built on Shellui is several things at once. A shell in the browser with apps inside it. A backend or two. A command line. Increasingly, an AI agent acting for someone on your team. Each of them needs to know who the person is, and nobody wants five logins.

Shellui answers with one identity server and one kind of credential: a signed token. Everything else verifies it. This post walks through that design from the browser outward, says what each part does today, and ends with what we have not built yet.

{% themedImage { light: "/img/blog/shellui-sign-in-architecture-light.svg", dark: "/img/blog/shellui-sign-in-architecture-dark.svg", mobileLight: "/img/blog/shellui-sign-in-architecture-mobile-light.svg", mobileDark: "/img/blog/shellui-sign-in-architecture-mobile-dark.svg", mobileWidth: 800, mobileHeight: 1250, width: 1200, height: 675, alt: "One Shellui identity server at the center signs tokens. Company identity providers (OIDC, SAML 2.0, SCIM) feed into it. It serves the browser shell, which holds the session and the refresh token and passes a profile to the apps in its frames, your backend, which verifies the token with the published JWKS, the CLI, which signs in with a device code, and AI agents, which use a device code or MCP OAuth." } %}

## One sign-in across apps

Apps in Shellui run in their own iframes, so the browser will not share a session between them. The shell does it on purpose. It signs the person in, refreshes the tokens and passes each app a profile: id, email, name, theme and language. An app gets the access token only if you mark it as trusted in config, and no app ever receives the refresh token. On `shellui start` and `serve:dist`, the refresh token sits in an HttpOnly cookie on the shell's own origin, so page JavaScript cannot read it. On a static host without those routes it stays in `sessionStorage`, which scripts in the tab can read. Apps that share the shell's origin get weaker isolation, which the [sandbox post](/blog/how-shellui-isolates-apps-in-iframes/) covers. The [security docs](https://docs.shellui.com/features/security/) list every case, and [MDN](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Cookies) explains why HttpOnly and SameSite matter.

That is the whole app-side story. The rest of this post is about everything behind the shell.

## Sign in with the systems people already use

Most companies already have an identity provider, so Shellui does not ask for another password. The identity service supports 16 providers: Apple, Auth0, GitHub, GitLab, Google, Keycloak, Line, LinkedIn, Microsoft, Okta, Reddit, Shopify, Slack, Twitch, generic OpenID Connect and SAML 2.0. Passwordless email links work too. Each company turns on its own providers in admin and lists the origins allowed to receive a sign-in.

The browser flow is the [authorization code flow with PKCE](https://datatracker.ietf.org/doc/html/rfc7636). The browser never carries a token in the URL. It carries a one-time code that lasts 120 seconds and is worthless without the secret the shell kept back. Provider tokens are not stored, and an account is linked by email only when the provider proves the address is verified.

For accounts, companies can connect an identity provider over [SCIM 2.0](https://datatracker.ietf.org/doc/html/rfc7644). Users and groups are created and updated automatically. Removing someone disables their membership and revokes their sessions, and access ends within minutes, when the last access token expires. Details are in the [providers](https://docs.shellui.com/identity/oauth-providers) and [SCIM](https://docs.shellui.com/identity/scim) docs.

## Tokens any backend can verify

Here is the part CTOs tend to ask about. Shellui tokens are [JWTs](https://datatracker.ietf.org/doc/html/rfc7519) signed with RS256, an asymmetric algorithm. The private key never leaves the identity service. The public keys are published as a [JWKS](https://datatracker.ietf.org/doc/html/rfc7517) at `/.well-known/jwks.json`, which is public and can be cached for 15 minutes.

So your backend never calls Shellui to check a token and never holds a shared secret. It downloads the public keys once, finds the right one by the `kid` in the token header, and checks four things: the signature, that the token has not expired, that it came from the issuer you trust, and that it was meant for your audience. Our docs show it in Python and JavaScript, and a library such as [jose](https://github.com/panva/jose) does it in a few lines.

A few properties worth knowing:

- By default, access tokens last 5 minutes. Refresh tokens last 7 days and rotate on every use, and reusing an old one revokes the whole chain.
- A token is valid for one company only, and carries `company_id`, the user's id and email, and their groups. Your authorization logic can read groups directly.
- Key rotation overlaps. The old key stays in the JWKS until the tokens it signed have expired, so a rotation breaks nobody.
- Each Shellui identity server has its own issuer and its own keys. Trust the issuer you expect, not any Shellui token.

The full reference is in the [JWT and JWKS docs](https://docs.shellui.com/identity/jwks).

{% themedImage { light: "/img/blog/shellui-sign-in-verification-light.svg", dark: "/img/blog/shellui-sign-in-verification-dark.svg", mobileLight: "/img/blog/shellui-sign-in-verification-mobile-light.svg", mobileDark: "/img/blog/shellui-sign-in-verification-mobile-dark.svg", mobileWidth: 800, mobileHeight: 1300, width: 1200, height: 675, alt: "Five steps. 1: the person signs in to the shell. 2: a trusted app receives the access token. 3: the app sends the Shellui token to the backend. 4: the backend fetches the JWKS once and caches it, matches the kid, and checks the signature, expiry, issuer and audience. 5: row rules use the user id and company from the token." } %}

## A prototype: Supabase checking a Shellui token

We tested this with a prototype we built with an early partner: a read-only archive app, running as a child app inside a Shellui shell, with its data in Supabase. It is a prototype with fictional demo data, not a production deployment. Here is how it works.

1. The person signs in to the shell with an email link.
2. The archive app, which you marked as trusted, receives the access token.
3. The app calls a small function on the Supabase side and sends the Shellui token. The app holds no Supabase key.
4. The function checks the token against Shellui's published keys, the issuer, the audience, the expiry and the company.
5. The function then queries the database as the Postgres `authenticated` role and passes the Shellui user id and company id along. Row-level security policies use them to decide which rows exist for that person.

The access rules live in the database as policies, not in app code. The policies read the issuer, user id and company from the token, so the same database can tell people from different companies apart.

Supabase can also trust an outside provider directly, with no function in between. Its [third-party auth](https://supabase.com/docs/guides/auth/third-party/overview) feature accepts tokens from any provider that meets three conditions, listed in its [custom OIDC guide](https://supabase.com/docs/guides/auth/third-party/custom-oidc): an OpenID Connect discovery document, asymmetric signatures with a `kid`, and a `role` claim. Shellui meets the second one today. Regional identity servers do not publish a discovery document yet, and Shellui access tokens carry no `role` claim. They also identify the user with a `user_id` claim rather than the standard `sub` that Supabase's `auth.uid()` reads. That is why the prototype verifies the token itself first, and why we call it a prototype. If you build the same thing today, plan for that function, and read the user id from the token instead of using `auth.uid()`.

## Shellui as an OAuth 2.0 and OpenID Connect server

Shellui is a consumer of other people's sign-in systems, and it is also a provider. Two parts are live.

The global identity server is an [OpenID Connect](https://openid.net/specs/openid-connect-core-1_0.html) provider. It publishes a [discovery document](https://openid.net/specs/openid-connect-discovery-1_0.html) at `/.well-known/openid-configuration` and supports the authorization code flow with S256 PKCE, RS256 ID tokens, a userinfo endpoint and back-channel logout. Shellui's own services use it: the admin sign-in of each service and the account sign-in for the AI gateway both go through it. Clients are registered by whoever runs the server, so this is not yet a self-service "Sign in with Shellui" button for third-party sites.

For AI clients, the identity server also publishes OAuth 2.0 authorization server metadata ([RFC 8414](https://datatracker.ietf.org/doc/html/rfc8414)) at `/.well-known/oauth-authorization-server`. It advertises dynamic client registration, PKCE, resource indicators and the device grant. That is what lets an MCP client such as Claude or ChatGPT connect with a company URL, with no manual setup. The [MCP authorization spec](https://modelcontextprotocol.io/specification/2025-06-18/basic/authorization) describes the client side.

## Terminals and agents sign in with a device code

A terminal has no good way to host a login page, and you should not paste a token into one. Shellui uses the OAuth 2.0 device authorization grant ([RFC 8628](https://datatracker.ietf.org/doc/html/rfc8628)).

Run `shellui login`. The CLI prints a short code and a link, and opens the browser. You sign in on your company's identity page with whatever methods your company allows. The page shows the code, the time and the IP address of the request, and nothing happens until you choose Allow. The CLI polls in the background, and the code expires after ten minutes and works once. The result is an ordinary session, listed as `cli` among your sessions so it can be revoked like any other. The CLI stores it in the OS keychain, or in a file only your user can read when no keychain is available. `shellui auth status` shows who you are signed in as.

Agents use the same grant with a different client, and the difference is deliberate. An agent that connects through MCP gets its own identity tied to a company and to the person who approved it, not that person's session:

- **Scoped:** its token is for one company and one resource, and signed with the same keys, so your services can verify it like any other.
- **Limited:** the person picks read only, ask before changes, or full access. Destructive actions always need a separate human approval, however the agent was set up.
- **Revocable:** the connection lasts 90 days at most by default, can be revoked at any time, and the company can switch MCP off entirely.
- **Kept apart:** a CLI device code can never become an agent token, and staff accounts cannot connect agents.

The details are in the [CLI device login](https://docs.shellui.com/identity/cli-device-login), [MCP device login](https://docs.shellui.com/identity/mcp-device-flow) and [MCP and agents](https://docs.shellui.com/identity/mcp-and-agents) docs.

## What's next

We are planning two things for the people who sign in to your products: passkeys and two-factor authentication. Neither is available today, and we have no dates to share.

The honest state of play is this. Authenticator-app codes already protect one place, the admin sign-in for Shellui staff. There is no passkey or end-user two-factor support yet. Until then, the strength of your users' sign-in depends on the method you turn on. When people sign in through your identity provider, that provider's own multi-factor rules already apply.

## Try it

Open the [playground](https://playground.shellui.com) and sign in. The [authentication docs](https://docs.shellui.com/features/authentication/) cover the shell side, and the identity service docs, linked above, cover everything behind it. Shellui and its identity service are both open source (MIT) on [GitHub](https://github.com/shellui).
