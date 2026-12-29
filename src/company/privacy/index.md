---
layout: layouts/page.njk
title: "Privacy policy | Shellui website"
description: "What personal data shellui.com handles, why, where it goes, how long it stays, and how to use your rights under the GDPR and the Swiss FADP."
heading: Privacy policy
lede: How shellui.com handles your personal data.
---

Last updated: 2026-12-29

This policy covers the website shellui.com, the presentation site of Shellui, a free and open-source project under the MIT License.

It follows the information duties of the EU General Data Protection Regulation (GDPR, Articles 13 and 14) and the Swiss Federal Act on Data Protection (FADP, Article 19). The Playground at playground.shellui.com has [its own privacy policy](https://playground.shellui.com/legal/privacy-policy).

## 1. Who is responsible

The controller is Sébastien Barbier, a private individual based in Switzerland.

Write to [privacy@shellui.com](mailto:privacy@shellui.com) for any privacy question or request.

There is no EU representative and no data protection officer.

## 2. What data we process and why

### 2.1 Visiting the site

shellui.com is a static site served by GitHub Pages. When you load a page, GitHub receives your IP address, browser details, the page you asked for and the time, as technical server logs. We do not see or keep these logs.

- Purpose: deliver the site and protect it from abuse.
- Legal basis: legitimate interest in running a working, secure website (GDPR Art. 6(1)(f)).

The site loads no analytics, no advertising, no tracking pixels and no third-party fonts. Fonts come from shellui.com. Pages with a waitlist, newsletter, or demo form load Cloudflare Turnstile when bot protection is enabled. See section 2.4.

### 2.2 Waitlist and newsletter

When you join the waitlist for the hosted version or subscribe to the newsletter, you give us your email address. We send a confirmation email first. Your address is only added once you click the link in it.

- Data: email address, chosen language, sign-up date, confirmation date.
- Purpose: send you an invite when a spot opens (waitlist), or send you Shellui news (newsletter).
- Legal basis: your consent (GDPR Art. 6(1)(a)). You can withdraw it at any time with the unsubscribe link in every email, or by writing to privacy@shellui.com.

### 2.3 Demo requests

When you request a demo, you give us your email address and, if you want, your name, company, role, team size, what you are building and a message. You confirm your address first, then we reply by email to pick a time.

- Purpose: answer your request and prepare the demo.
- Legal basis: steps you ask for before any agreement (GDPR Art. 6(1)(b)), and your consent for the optional fields (Art. 6(1)(a)).

### 2.4 Spam and abuse protection

To stop abuse, sign-up forms are rate limited. Your IP address is turned into a one-way code, used only to count requests for about one hour, and is not stored with your sign-up.

- Legal basis: legitimate interest in security (GDPR Art. 6(1)(f)).

When Cloudflare Turnstile is enabled, the waitlist, newsletter, and demo forms load a Turnstile widget from Cloudflare. Cloudflare checks the browser and may ask you to complete a challenge. The form sends a token with the sign-up. The Shellui email service checks that token with Cloudflare before it accepts the request. Cloudflare receives your IP address, browser details, and the challenge result for that check.

- Purpose: stop automated sign-ups.
- Legal basis: legitimate interest in security (GDPR Art. 6(1)(f)).

### 2.5 Emails you send us

If you write to contact@shellui.com, privacy@shellui.com or another shellui.com address, we receive your address and message through Fastmail. We use them only to answer you.

- Legal basis: legitimate interest in answering you (GDPR Art. 6(1)(f)), or steps you ask for (Art. 6(1)(b)).

We do not sell your data, do not use it for advertising and do not profile you.

## 3. Who receives your data

| Provider | Role | Data | Location |
| --- | --- | --- | --- |
| GitHub, Inc. | Website hosting | IP address, technical logs | United States |
| OVH SAS (OVHcloud) | Server hosting for the Shellui email service, which stores form sign-ups | Form data | France (Gravelines) |
| Resend (Plus Five Five, Inc.) | Sends confirmation emails and newsletters | Email address, email content, delivery status | United States |
| Fastmail Pty Ltd | Mailbox for messages you send us | Your email and message | Australia |
| Functional Software, Inc. (Sentry) | Error reports from the Shellui email service | Technical error data, which may include an email address | United States |
| Cloudflare, Inc. | Bot protection on waitlist, newsletter, and demo forms (Turnstile) | IP address, browser details, challenge result | United States |


All providers act on our behalf as processors. We may disclose data to authorities when the law requires it.

## 4. Transfers outside Switzerland and the EU

- France: covered by Switzerland's and the EU's own rules. No extra safeguard needed.
- United States: where the provider is certified under the EU-US Data Privacy Framework and its Swiss-US extension, the transfer relies on the adequacy decision of the European Commission and Switzerland's recognition of the Swiss-US framework (FADP Art. 16(1)). Otherwise it relies on the European Commission's Standard Contractual Clauses, adapted for Swiss law (GDPR Art. 46, FADP Art. 16(2)).
- Australia: Standard Contractual Clauses in Fastmail's data processing agreement (GDPR Art. 46, FADP Art. 16(2)).

You can ask for a copy of these safeguards at privacy@shellui.com.

## 5. How long we keep data

| Data | Retention |
| --- | --- |
| Unconfirmed sign-up | Deleted after 7 days |
| Waitlist or newsletter subscription | Until you unsubscribe. Your address, name and form details are then erased after 7 days. A one-way code of your address is kept so we do not add you again by mistake |
| Demo request | Until the demo is done, then 12 months |
| Sent email records in the email service | 30 days |
| Emails you send us | As long as needed to answer, then 12 months |
| GitHub server logs | Set by GitHub, see the [GitHub Privacy Statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) |

Email addresses are stored encrypted in the email service.

## 6. Your rights

Under the GDPR and the FADP you can:

- access the data we hold about you and get a copy;
- correct inaccurate data;
- have your data deleted;
- restrict or object to processing based on legitimate interest;
- receive your data in a portable format;
- withdraw your consent at any time, without affecting earlier processing.

Write to [privacy@shellui.com](mailto:privacy@shellui.com). We answer within 30 days and may ask you to confirm your identity.

## 7. Complaints

You can complain to a supervisory authority:

- Switzerland: Federal Data Protection and Information Commissioner (FDPIC), Feldeggweg 1, 3003 Bern, [edoeb.admin.ch](https://www.edoeb.admin.ch)
- EU: the authority of the country where you live or work, or where the issue happened. The list is on [edpb.europa.eu](https://www.edpb.europa.eu).

We would like to hear from you first, so we can try to fix it.

## 8. Automated decisions

We make no decisions about you based only on automated processing.

## 9. Cookies and browser storage

shellui.com sets no cookies of its own.

It stores one item in your browser: `theme` in local storage, which remembers whether you picked light or dark mode. It stays until you clear it and never leaves your device. Because it only does what you asked for, it needs no consent.

When Turnstile is enabled, Cloudflare may store a cookie or similar value in your browser to complete the bot check on a form. That value is used for security, not for advertising.

## 10. Security

The site and forms use HTTPS only. Form addresses are encrypted at rest. Read the [security page](/security/) to report a vulnerability.

If a data breach is likely to put you at risk, we notify the competent authority (EU: within 72 hours, Switzerland: as soon as possible) and tell you when the law requires it.

## 11. Changes

We may update this policy. The date at the top shows the latest version.
