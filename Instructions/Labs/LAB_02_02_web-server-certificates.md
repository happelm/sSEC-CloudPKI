---
title: 'Lab 2.2 – Web server certificates: self-signed, SAN, wildcard'
lab:
    title: 'Lab 2.2 – Web server certificates: self-signed, SAN, wildcard'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.2 – Web server certificates: self-signed, SAN, wildcard

**Estimated time:** 40 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `SRV1` serves HTTPS first with a self-signed certificate, then with a certificate from your PKI – for its FQDN, then for several names, then for a whole domain – and you know when to use which.

**Why:** Web server certificates are the most common certificates in every company and the ones most often renewed by hand, too late. The three variants differ in who is trusted, which names are covered and how much damage a stolen key does.

Requires Lab 2.1. Steps on **SRV1**, **CL1** and **DC1**.

### Part A – Self-signed

1. On **SRV1**: **Server Manager → Add roles and features → Web Server (IIS)** with the default role services.

2. **IIS Manager → SRV1 → Server Certificates → Create Self-Signed Certificate**, friendly name **SelfSigned**, store *Personal*.

3. **Sites → Default Web Site → Bindings → Add**: type **https**, port **443**, SSL certificate **SelfSigned**.

4. On SRV1, open Edge: `https://srv1.smart.etc`. Then do the same on **CL1** as `User1`.

   What do you see on SRV1, what on CL1 – and why is it different? *(Hint: where is the self-signed certificate trusted?)*

### Part B – A certificate from your PKI

5. On **SRV1**: open `certlm.msc` → **Personal → Certificates → All Tasks → Request New Certificate** → *Active Directory Enrollment Policy*. Only **Web Server v4** appears – the template SRV1 may enroll for (Lab 2.1).

6. Select **Web Server v4 → More information is required…**:
   - **Subject name**: Type *Common name*, value `srv1.smart.etc` → **Add**.
   - **Alternative name**: Type *DNS*, value `srv1.smart.etc` → **Add**.
   - **General**: friendly name **SSL Webserver**.

   **Enroll.**

   Why the name twice? Browsers ignore the *Common name* and check only the *Subject Alternative Name* (RFC 6125, enforced by Chrome and Edge since 2017). A certificate with the name only in the CN fails with `NET::ERR_CERT_COMMON_NAME_INVALID`.

7. In IIS, change the https binding to **SSL Webserver**. Test from SRV1 and CL1 again. What changed, and why does CL1 now trust the certificate without you doing anything on CL1?

### Part C – Several names: SAN certificate

8. On **DC1**: DNS console → zone `smart.etc` → **New Alias (CNAME)** `www` → `srv1.smart.etc`.

9. On **SRV1**: request another **Web Server v4** certificate as in step 6, with
   - Common name `www.smart.etc`,
   - DNS names `www.smart.etc`, `srv1.smart.etc` and `www` (the short name, for intranet users who type only that),
   - friendly name **SAN SSL**.

   Bind it to the Default Web Site and test `https://www.smart.etc`, `https://srv1.smart.etc` and `https://www` from CL1. All three must work without a warning.

### Part D – A whole domain: wildcard certificate

10. A wildcard certificate is easier to request with `certreq` than in the console. On **SRV1** create `C:\Certs\wildcard.inf`:

    ```ini
    [NewRequest]
    Subject = "CN=*.smart.etc"
    KeyLength = 2048
    KeySpec = 1
    KeyUsage = 0xA0
    MachineKeySet = TRUE
    ProviderName = "Microsoft Software Key Storage Provider"
    RequestType = PKCS10
    FriendlyName = "WildCard SSL"

    [Extensions]
    2.5.29.17 = "{text}"
    _continue_ = "dns=*.smart.etc"
    ```

11. Create the request, submit it with the template and install the result:

    ```cmd
    cd C:\Certs
    certreq -new wildcard.inf wildcard.req
    certreq -submit -attrib "CertificateTemplate:WebServerv4" -config "SUBCA.smart.etc\SubCA" wildcard.req wildcard.cer
    certreq -accept wildcard.cer
    ```

    `WebServerv4` is the template **name** (without spaces), not the display name.

12. Bind **WildCard SSL** to the Default Web Site, test `https://srv1.smart.etc` and `https://www.smart.etc` from CL1. Then try `https://www` – why does the short name fail now?

### Discussion

| | Self-signed | Single name / SAN | Wildcard |
|---|---|---|---|
| Trusted by | only the machine itself | every machine that trusts your root | every machine that trusts your root |
| Names | – | exactly the listed names | every name **one level** below `smart.etc` |
| A stolen key lets an attacker impersonate | one server | the listed names | **every** server in the domain |

Wildcards save requests, but one leaked key – from a load balancer, a backup, a forgotten test server – compromises every name in the domain. With automated issuance (ACME, Lab 2.11) there's little reason left for them.

### Checkpoint

- [ ] CL1 warns about the self-signed certificate but trusts the certificate from SubCA without any change on CL1
- [ ] The SAN certificate works for three names, including the short name
- [ ] The wildcard certificate works for `srv1` and `www`, but not for the short name

**Note:** The default binding is replaced each time. In real life one site has one certificate; here you switch between them to compare. Leave **SAN SSL** bound at the end – Lab 2.4 revokes it.
