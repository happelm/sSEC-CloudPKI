---
title: 'Lab 2.11 – Automate web server certificates with ACME (optional)'
lab:
    title: 'Lab 2.11 – Automate web server certificates with ACME (optional)'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.11 – Automate web server certificates with ACME (optional)

**Estimated time:** 45 minutes

> **Draft – not yet tested in the course environment.** This lab follows the documentation of the open-source projects it uses. Expect details to differ; the trainer decides whether to run it or show it.

**Goal:** `SRV1` requests and renews its web server certificate from your PKI without anybody touching it – through the **ACME** protocol, the same way public web servers get their certificates from Let's Encrypt.

**Why:** In April 2025 the CA/Browser Forum decided to shorten the lifetime of public TLS certificates step by step – to 200 days from March 2026, 100 days from March 2027 and 47 days from March 2029. Internal certificates aren't bound by these rules, but the direction is clear: a certificate is renewed by a machine, not by a person with a reminder in the calendar. ACME (RFC 8555) is the standard protocol for this. AD CS doesn't speak ACME itself – an ACME server in front of it translates.

Requires Labs 2.1 and 2.2. Internet access on the lab machines for the downloads.

### How it fits together

```text
SRV1 (ACME client)            ACME server (IIS app)                SubCA (AD CS)
win-acme ──── ACME (HTTPS) ──▶ ACME-Server-ADCS ─── DCOM request ──▶ template "ACME Web Server"
   │  proves control of          │  checks the challenge               issues the certificate
   │  srv1.smart.etc (http-01)   │  submits a CSR as its service account
   ◀──────────── certificate ────┘
```

The ACME client proves that it controls the DNS name – for example by placing a token on its own web server (*http-01*). The ACME server checks it and requests the certificate from the CA with its own account. The CA trusts the ACME server, not the web server.

### Part A – The template for the ACME server

1. On **SUBCA**: duplicate **Web Server v4** → name **`ACME Web Server`**:
   - **Subject Name**: Supply in the request.
   - **Cryptography**: allow RSA and ECDSA keys (Key Storage Provider, algorithm *Determined by CSP*) – ACME clients often use ECDSA.
   - **Security**: only the service account of the ACME server (a group managed service account, see Part B) – Read, **Enroll**. Nobody else.
   - **General**: validity **90 days** – short on purpose; renewal is automatic.

2. Publish the template on the CA.

   This template lets one account request certificates for **any** name. That account is now as sensitive as a CA operator: it lives only on the ACME server, its policy (which names, which clients) must be restricted in the ACME server's configuration, and the template allows server authentication only.

### Part B – The ACME server

3. Install the ACME server on a domain member – in the lab on **SRV1** itself or on another member server – following the project documentation: [ACME-Server-ADCS – prerequisites and setup](https://glatzert.github.io/ACME-Server-ADCS/). In short, according to the documentation:
   - IIS with the **ASP.NET Core Hosting Bundle** (.NET 8 or 10 LTS),
   - an application pool with *No Managed Code*, running as a **group managed service account**,
   - the configuration names the CA (`SUBCA.smart.etc\SubCA`) and the template (`ACME Web Server`), and restricts the allowed DNS names to `*.smart.etc`.

4. Bind a certificate to the ACME server's HTTPS site (request a **Web Server v4** certificate as in Lab 2.2). Open the directory URL of the server in a browser – it returns a JSON document listing `newAccount`, `newOrder` and the other ACME endpoints.

### Part C – The client

5. On **SRV1**, download the ACME client **win-acme** ([win-acme.com](https://www.win-acme.com/)) and run it against your server instead of Let's Encrypt:

   ```cmd
   wacs.exe --baseuri https://<acme server>/directory --source iis --siteid 1 --host srv1.smart.etc --validation selfhosting
   ```

   win-acme creates an account, places the http-01 token, receives the certificate, binds it to the Default Web Site and creates a **scheduled task** that renews it before it expires.

6. Check the certificate in the IIS binding: issuer **SubCA**, template **ACME Web Server**, valid for 90 days. In the CA console you find the request – the requester is the ACME server's service account, not SRV1.

7. Force a renewal: `wacs.exe --renew --force`. A new certificate replaces the old one in the binding, without a click in IIS.

### Checkpoint

- [ ] The ACME server answers with its directory document
- [ ] win-acme got a certificate from SubCA through ACME and bound it in IIS
- [ ] A forced renewal replaced the certificate, and a scheduled task will do it automatically

**Note:** The alternative to an ACME server for Windows machines is what you already have: **autoenrollment** with a computer certificate template renews by itself too. ACME matters for everything that isn't a domain-joined Windows machine – Linux servers, appliances, load balancers, containers – which is exactly where most manually renewed certificates live.
