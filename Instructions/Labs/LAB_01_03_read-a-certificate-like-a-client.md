---
title: 'Lab 1.3 – Read a certificate like a client'
lab:
    title: 'Lab 1.3 – Read a certificate like a client'
    module: 'Day 1 – Build the CA hierarchy'
---

# Lab 1.3 – Read a certificate like a client

**Estimated time:** 25 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** You follow the chain from the SubCA certificate to the root by hand – through the key identifiers, the signature and the extensions – the same way Windows does it before it trusts a certificate.

**Why:** The certificate dialog shows a green tick or a red cross. When it's red, the reason is one of a handful of fields. If you know which field the client checks in which order, you find the cause in minutes instead of guessing. This lab is the practical side of the theory block *X.509 certificates*.

Requires Lab 1.2. Do this lab on **SUBCA**.

### Part A – The fields that build the chain

1. Dump the SubCA certificate:

   ```cmd
   certutil -dump C:\Windows\System32\CertSrv\CertEnroll\SUBCA.smart.etc_SubCA.crt
   ```

   Find these values and write them down:

   | Field | What the client does with it |
   |---|---|
   | `Issuer` | Looks for a CA certificate with this **Subject** |
   | `Authority Key Identifier` – `KeyID=` | Looks for the CA certificate whose **Subject Key Identifier** has this value – more exact than the name |
   | `Subject Key Identifier` | The ID of **this** key – the next certificate down refers to it |
   | `Basic Constraints` – `Subject Type=CA` | Only a CA certificate may sign other certificates |
   | `Certificate Policies`, `Application Policies` | Restrictions the CA passes on (empty here) |
   | `Authority Information Access` | Where to download the issuer's certificate if it's missing locally |
   | `CRL Distribution Points` | Where to download the CRL that says whether **this** certificate is revoked |

2. Dump the root certificate (`C:\ROOTCA_RootCA.crt`) and compare:
   - The root's `Subject Key Identifier` equals the SubCA's `Authority Key Identifier`. That's the link.
   - The root's `Issuer` equals its own `Subject` – self-signed.
   - The root has no CDP and no AIA (Lab 1.1).

3. Find the signature algorithm in both certificates: `sha512RSA` on the root (its own signature), `sha512RSA` on the SubCA certificate too – the **root** signed it with its algorithm. The SHA256 you chose in Lab 1.2 shows up only in certificates the SubCA issues.

### Part B – Chain building, step by step

4. Let Windows build and verify the chain with every download:

   ```cmd
   certutil -verify -urlfetch C:\Windows\System32\CertSrv\CertEnroll\SUBCA.smart.etc_SubCA.crt
   ```

   Read the output from top to bottom: for each certificate `certutil` shows where it found the issuer (`AIA`), which CRL it downloaded (`CDP`), and whether the CRL verified. The last block is the summary: `CERT_TRUST_NO_ERROR` means the chain is complete, trusted and not revoked.

5. Make the client fail on purpose. On SUBCA, rename `C:\Windows\System32\CertSrv\CertEnroll\RootCA.crl` to `RootCA.crl.bak` and run step 4 again.

   You see `CRYPT_E_REVOCATION_OFFLINE` (0x80092013) – *the revocation function was unable to check revocation because the revocation server was offline*. Nothing is wrong with the certificate; the client just can't prove that it's **not** revoked. Most clients treat this as a failure.

6. Rename the file back to `RootCA.crl`. Run step 4 once more – it works again. If it still fails, the client cached the failure: `certutil -urlcache * delete` empties the URL cache.

### Part C – Where Windows stores trust

7. Open `certlm.msc` (local computer certificates) and find:
   - **Trusted Root Certification Authorities**: `RootCA` – delivered by Group Policy from Active Directory (Lab 1.2, step 1).
   - **Intermediate Certification Authorities**: `SubCA`.

8. Show the containers in Active Directory where these come from:

   ```cmd
   certutil -viewstore "ldap:///CN=Certification Authorities,CN=Public Key Services,CN=Services,CN=Configuration,DC=smart,DC=etc?cACertificate"
   certutil -viewstore "ldap:///CN=NTAuthCertificates,CN=Public Key Services,CN=Services,CN=Configuration,DC=smart,DC=etc?cACertificate"
   ```

   The first is the root store of the forest, the second is **NTAuth** – only CAs listed there may issue certificates for Windows logon (Lab 2.7) and for Kerberos PKINIT. Both are Tier 0: whoever can write there can make the whole forest trust their CA.

### Checkpoint

- [ ] You matched the SubCA's Authority Key Identifier with the root's Subject Key Identifier
- [ ] `certutil -verify -urlfetch` showed `CERT_TRUST_NO_ERROR`, and `CRYPT_E_REVOCATION_OFFLINE` while the root CRL was missing
- [ ] You found the root in the computer's trust store and in the two AD containers

**Note:** `certutil -verify -urlfetch` is the most useful PKI troubleshooting command you will learn this week. It downloads everything without cache and tells you exactly which URL failed. Use it before you look at any dialog.
