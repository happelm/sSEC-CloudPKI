---
title: 'Trainer – Day 3'
---

# Day 3 – Hybrid PKI with Intune and Entra ID

[← Day 2](Day2.html) · [Trainer playbook](Playbook.html)

**Flow:** start Cloud Sync first thing (3.1) → scripts while it synchronizes (2.10) → enrollment of WinAP1/2 → Cloud PKI concepts (slides) → BYOCA issuing CA (3.2) → trusted certificate and SCEP profiles (3.3) → Entra CBA (3.4) → phishing-resistant CBA and affinity (3.5) → Graph report (3.6) → outlook: shorter lifetimes, ACME (2.11), PQC.

## Demos

### Demo 1 – Windows smart card sign-in with Entra CBA

Slides *Use-Case: Windows Smart Card Sign-in using Entra CBA*. On an Entra-joined device, the same certificate signs in to Windows – no domain controller involved.

### Demo 2 – NDES vs. Cloud PKI

Show the classic Intune SCEP chain next to Cloud PKI – or draw it on the whiteboard step by step. Ask first: which parts break most often? (Application proxy, NDES, the connector.)

![Classic SCEP through application proxy, NDES and connector compared with Cloud PKI](../Media/ndes-vs-cloud-pki.svg)

## Known issues

- **Cloud Sync takes a few minutes** for the first cycle – start it before anything else (3.1).
- **UPN suffix `smart.etc`** isn't verified in the tenant – the users get an `onmicrosoft.com` UPN. The SCEP profile uses `{% raw %}{{UserPrincipalName}}{% endraw %}` from Entra ID, so CBA works with that UPN.
- **MFA registration on WinAP1/2** needs the participants' phones (Authenticator).
- **The root's CDP isn't reachable from the internet** – the Intune Issuing CA certificate carries `http://subca.smart.etc/…`. Accepted in the lab; in Entra ID the root is uploaded without CRL URL (3.2, 3.4). In production, publish the root CRL externally **before** signing the BYOCA CSR.
- **Root validity for the BYOCA signature:** 10 years, then back to 15 (3.2, steps 4 and 7).
- **SCEP profile stays *Pending*:** root trusted certificate profile not applied yet, an empty variable (user without email), or an EKU the CA doesn't have (3.3).
- **Cloud PKI certificate list** can take up to 24 hours to show new certificates – in the admin center and in Graph (3.3, 3.6).
- **Revoked certificate comes back:** with the SCEP profile still assigned, the device requests a new certificate at the next check-in (3.4).
- **High affinity locks User1 out** – that's the point of 3.5, step 8. Set it back to low.
- **Cloud PKI CAs count towards three per tenant** – delete the BYOCA CA after the course if the tenant is reused (Appendix).

[← Day 2](Day2.html) · [Trainer playbook](Playbook.html)
