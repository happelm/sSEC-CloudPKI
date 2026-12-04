---
title: 'Concepts'
---

# Concepts

The ideas behind the labs on one page – for the evening after a lab day and for the day you need it in a project.

## The hierarchy of this course

```text
RootCA          offline, standalone, RSA 4096, 25 years, CRL every 6 months
 ├── SubCA      enterprise CA in smart.etc, CRL every 8 days, delta every 3 hours, OCSP
 │    └── users, computers, web servers, domain controllers, smart cards
 └── Intune Issuing CA   Cloud PKI (BYOCA), CRL every 7 days / after each revocation, hosted by Microsoft
      └── Intune devices through SCEP – user and device certificates
```

**Why two tiers:** The root signs only CAs. Kept offline, its key is out of reach of malware and admins' mistakes. If an issuing CA is compromised, the root revokes it and signs a new one – every client keeps its trust anchor. A third tier (policy CA) adds separation for very large or regulated PKIs, and complexity for everybody else.

## What a client checks

When a client validates a certificate, it walks up the chain:

1. **Build the chain:** for each certificate find the issuer – by *Authority Key Identifier* → *Subject Key Identifier*, from the local stores or by downloading it from the **AIA** URL.
2. **Trust anchor:** the top of the chain must be in *Trusted Root Certification Authorities*.
3. **Each certificate:** valid now, signature correct, CA certificates have *Basic Constraints: CA*, the EKU fits the purpose (*Server Authentication* for a web server).
4. **Revocation:** for each certificate below the root, download the CRL from the **CDP** (or ask **OCSP**) and check that the serial number isn't listed. If the CRL can't be downloaded, most clients **fail**.

`certutil -verify -urlfetch <file>` does exactly this, without cache, and shows which step fails (Lab 1.3).

## CRL timing

| Value | Meaning |
|---|---|
| **This update** | When the CRL was published |
| **Next update** | When it expires – clients cache it until then |
| **Overlap** | The CA publishes the next CRL a little **before** *Next update*, so clients never hold an expired one |
| **Delta CRL** | Only the revocations since the last base CRL – small, published often |

A revocation reaches a client at the earliest with the next CRL (or delta) it downloads, at the latest when its cached CRL expires. An expired CRL breaks every certificate below that CA – the most common PKI outage, and why Lab 2.10 watches the CRLs.

## Templates

| Version | Created by | Key provider | Notes |
|---|---|---|---|
| 1 | Default templates (*User*, *Web Server*, *Domain Controller* …) | CryptoAPI only | Can't be changed. With *Supply in the request*: ESC15 |
| 2 | Duplicate, compatibility Windows Server 2003 | CryptoAPI | Autoenrollment, key archival |
| 3 | Compatibility Windows Server 2008 | CNG / Key Storage Provider | |
| 4 | Compatibility Windows Server 2012 and later | KSP, renewal with the same key, TPM | Use this for everything new |

**Key usage** (what the key may do: sign, encrypt keys) and **extended key usage** (what the certificate is for: client authentication, server authentication, smart card logon, secure email) are two separate extensions.

**Subject name:** *Build from Active Directory* for everything that authenticates a user or computer. *Supply in the request* only for web servers – and never together with an authentication EKU and broad enrollment rights (ESC1).

## AD CS attack paths in one table

| | What is wrong | Defence |
|---|---|---|
| ESC1 | Template: requester supplies the subject + authentication EKU + broad enrollment | Subject from AD, or manager approval |
| ESC2, ESC3 | *Any purpose* or no EKU; enrollment agent templates for everybody | Specific EKUs; restrict enrollment agents |
| ESC4, ESC5, ESC7 | Write permissions on templates, PKI objects in AD or the CA | Only Tier-0 admins write; audit ACLs |
| ESC6 | CA flag `EDITF_ATTRIBUTESUBJECTALTNAME2` | Remove the flag |
| ESC8, ESC11 | NTLM relay to web enrollment (HTTP) or RPC enrollment without encryption | HTTPS + Extended Protection, no NTLM; enforce RPC encryption |
| ESC9, ESC10, ESC14 | Weak certificate mapping | Strong mapping (SID extension or strong explicit mapping) |
| ESC13 | Issuance policy linked to a privileged group | Review OID group links |
| ESC15 | Version 1 template with supplied subject | Never publish v1 templates; November 2024 update |

Details per path: slides *AD CS attack paths ESC1 to ESC15*. Find them in your own PKI with Locksmith (Lab 2.8).

## Strong certificate mapping

Since 2025, domain controllers accept a certificate for logon only if it is mapped to the user **strongly**:

- the **SID extension** (1.3.6.1.4.1.311.25.2) – added by an enterprise CA to every certificate built from AD, and by Intune with `{{OnPremisesSecurityIdentifier}}` (as SAN URL `tag:microsoft.com,2022-09-14:sid:<SID>`), or
- an explicit mapping in `altSecurityIdentities` by **issuer and serial number**, **SKI** or **SHA1 public key**.

UPN or subject alone is no longer enough. Affects smart cards, Wi-Fi and VPN with NPS, and every logon that ends at the KDC (Lab 2.9).

## Cloud PKI

| | Cloud PKI root + issuing CA | BYOCA issuing CA |
|---|---|---|
| Trust anchor | Root in the cloud – new to every device and server | **Your** root – already trusted everywhere |
| Signing of the issuing CA | Automatic | Your CA signs the CSR |
| Relying parties (RADIUS, VPN, web) | Need the cloud root | Already trust it |
| CRL / AIA of the issuing CA's own certificate | Hosted by Microsoft | Defined by **your** root – must be reachable from where devices are |

Both issue only through **SCEP** profiles to Intune-managed devices, with the CRL hosted by Microsoft (7 days, refreshed every 3.5 days and after each revocation). No NDES, no connector, no PKCS, no key archival. Up to three CAs per tenant. License: Microsoft 365 E5/E7 since July 2026, otherwise Intune Suite or the Cloud PKI add-on.

## Entra certificate-based authentication

| Setting | Question it answers |
|---|---|
| **Trust store** (PKI container) | Which CAs may issue sign-in certificates? With which CRL? |
| **Username binding** | How does Entra ID find the user in the certificate? *PrincipalName → UPN* (low affinity) … *SKI / Issuer+Serial → certificateUserIds* (high affinity) |
| **Authentication binding** | Does a certificate count as single-factor or multifactor – per issuer or policy OID? |
| **Affinity** | Low: any trusted certificate with the right name. High: only the certificate registered for this user |

Multifactor CBA satisfies the built-in authentication strength *Phishing-resistant MFA* (Lab 3.5).

## What's changing

- **Shorter lifetimes:** public TLS certificates: 200 days from March 2026, 100 days from March 2027, 47 days from March 2029 (CA/Browser Forum, April 2025). Renewal becomes automatic – autoenrollment, Intune, ACME (Lab 2.11).
- **Post-quantum cryptography:** NIST standards ML-KEM and ML-DSA (2024). AD CS gets PQC support in phases; plan for *crypto agility* – being able to change algorithms without rebuilding everything. Slides *Post-Quantum Cryptography in AD CS*.
- **Fewer passwords, fewer smart cards:** Windows Hello for Business and passkeys cover many former smart card scenarios without a template per user. Certificates remain where devices authenticate (Wi-Fi, VPN, 802.1X), for S/MIME, and where regulation requires them.
