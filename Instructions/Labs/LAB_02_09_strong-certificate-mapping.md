---
title: 'Lab 2.9 – Strong certificate mapping'
lab:
    title: 'Lab 2.9 – Strong certificate mapping'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.9 – Strong certificate mapping

**Estimated time:** 30 minutes

> **Draft:** This lab guide is new and partly untested. If a step behaves differently, tell the trainer.

**Goal:** You find the SID extension in User1's smart card certificate, understand why the domain controller insists on it, and map a certificate to a user explicitly for the case where a CA can't add the SID.

**Why:** Until 2022 a domain controller mapped a certificate to a user by its UPN or DNS name alone. If an attacker could get a certificate with somebody else's name – through a misconfigured template, or after renaming an account – the DC accepted it (CVE-2022-26923, "Certifried"). Since the May 2022 update, AD CS writes the user's **SID** into every certificate built from Active Directory, and since 2025 domain controllers **require** a strong mapping. Certificates without one are rejected – and this hits certificates from every CA that isn't an enterprise AD CS: Intune SCEP and PKCS, Cloud PKI, third-party CAs, offline requests.

Requires Lab 2.7. Steps on **CL1** and **DC1**.

### Part A – The SID in the certificate

1. On **CL1** as `User1`, find the smart card certificate from Lab 2.7 and dump it:

   ```powershell
   $c = Get-ChildItem Cert:\CurrentUser\My | Where-Object { $_.EnhancedKeyUsageList.FriendlyName -contains 'Smart Card Logon' } | Select-Object -First 1
   certutil -user -store My $c.Thumbprint
   whoami /user
   ```

   In the dump, find the extension **1.3.6.1.4.1.311.25.2** (*szOID_NTDS_CA_SECURITY_EXT*). It contains a SID – the same SID `whoami /user` shows for User1. If certutil shows it only as hex bytes, read them as ASCII: `53 2d 31 2d 35 2d 32 31` is `S-1-5-21`. The enterprise CA added it because the template builds the subject from Active Directory.

2. Ask yourself: which certificates in **your** environment don't have this extension?
   - Certificates from templates with *Supply in the request* (the CA can't know whose SID to add).
   - Certificates from Intune SCEP or PKCS profiles – unless the profile adds the SID (Lab 3.3).
   - Certificates from a non-Microsoft CA or from Cloud PKI.

   For **authentication to Active Directory** – smart card logon, Wi-Fi and VPN with NPS, anything that ends at the KDC – each of these needs another strong mapping.

### Part B – The alternative: explicit strong mapping

A user object can name the certificates that belong to it in the attribute **altSecurityIdentities**. Three formats are *strong* because they identify exactly one certificate or key:

| Format | Example |
|---|---|
| Issuer and serial number | `X509:<I>DC=etc,DC=smart,CN=SubCA<SR>1200000000ac11000000002b` |
| Subject Key Identifier | `X509:<SKI>123456789abcdef123456789abcdef123456789a` |
| SHA1 hash of the public key | `X509:<SHA1-PUKEY>123456789abcdef123456789abcdef123456789a` |

Mappings by subject, by issuer and subject, or by RFC822 name are **weak** and no longer accepted on their own.

3. On **CL1**, build the issuer-and-serial string for User1's smart card certificate. Both parts are **reversed**: the issuer from the top of the hierarchy down, the serial number byte by byte:

   ```powershell
   $issuer = ($c.Issuer -split ', ')[-1..-(($c.Issuer -split ', ').Count)] -join ','
   $bytes  = $c.SerialNumber -split '(..)' | Where-Object { $_ }
   $serial = ($bytes[-1..-($bytes.Count)]) -join ''
   "X509:<I>$issuer<SR>$serial".ToLower()
   ```

   Copy the output.

4. On **DC1** (Active Directory Users and Computers, **View → Advanced Features**) → `User1` → **Attribute Editor** → **altSecurityIdentities** → add the value. Or in PowerShell:

   ```powershell
   Set-ADUser User1 -Add @{ altSecurityIdentities = '<the string from step 3>' }
   ```

   This certificate is now mapped twice – by SID and explicitly. For a certificate from another CA, the explicit mapping is the only way. Note that the issuer must also be in **NTAuth** (Lab 1.2) for smart card logon.

### Part C – How the domain controller reports problems

5. On **DC1**: **Event Viewer → Windows Logs → System**, filter on source **Kdcsvc**. Look for events **39**, **40** and **41**:

   | Event | Meaning |
   |---|---|
   | 39 | A valid certificate couldn't be strongly mapped to the user |
   | 40 | The certificate was issued **before** the user object existed |
   | 41 | The SID in the certificate doesn't match the user |

   After User1's smart card logon in Lab 2.7 there should be none – the certificate has the SID. When a Wi-Fi or VPN logon with an Intune certificate fails after the 2025 enforcement, these events are the first place to look.

### Checkpoint

- [ ] You found User1's SID in the extension 1.3.6.1.4.1.311.25.2 of his smart card certificate
- [ ] You can name three kinds of certificates that don't get this extension
- [ ] You created a strong explicit mapping in altSecurityIdentities
- [ ] You know which DC events point to mapping problems

**Note:** The registry value `StrongCertificateBindingEnforcement` on the domain controllers no longer switches anything back: compatibility mode ended in September 2025. The only fix for an old certificate is a new one with the SID, or an explicit strong mapping. See [KB5014754](https://support.microsoft.com/topic/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers-ad2c23b0-15d8-4340-a468-4d4f3b188f16).
