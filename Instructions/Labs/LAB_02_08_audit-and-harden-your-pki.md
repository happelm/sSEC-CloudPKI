---
title: 'Lab 2.8 – Audit and harden your PKI'
lab:
    title: 'Lab 2.8 – Audit and harden your PKI'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.8 – Audit and harden your PKI

**Estimated time:** 45 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** You scan the PKI you built for the known AD CS misconfigurations, see one finding appear when you weaken a template on purpose, and close the findings that remain: web enrollment over HTTP with NTLM, and missing CA auditing.

**Why:** AD CS is Tier 0. A CA that issues a certificate for *administrator@smart.etc* to the wrong person has handed over the domain – no password, no MFA, and the certificate stays valid after the admin changes his password. The attack paths are documented as **ESC1 to ESC16**; free tools find them in minutes – for attackers and for you. The slides *AD CS attack paths and hardening* explain each one; this lab is the defender's side.

Requires Labs 1.2 to 2.7. Steps on **SUBCA**. The lab needs internet access to the PowerShell Gallery.

### Part A – Scan

1. On **SUBCA**, in an elevated PowerShell:

   ```powershell
   Install-Module -Name Locksmith -Scope CurrentUser -Force
   Invoke-Locksmith -Mode 0
   ```

   **Locksmith** is an open-source audit tool for AD CS. Mode 0 only reads and shows findings – it changes nothing. It checks templates, CA settings, the permissions on the PKI objects in Active Directory, and auditing.

2. Write down every finding with its **technique** (ESC number) and **risk**. With the PKI as you built it, you expect at least:
   - **ESC8** – web enrollment (`/certsrv`) reachable over **HTTP** and with **NTLM**. An attacker who can make any machine authenticate to him can relay that authentication to the CA and request a certificate in the machine's name.
   - **Auditing** – the CA doesn't log certificate requests and issuances.

   If you see a finding for a template, check whether it's one of yours or a default template from the second CA *SmartPKI*.

3. Show the explanation and a suggested fix for each finding:

   ```powershell
   Invoke-Locksmith -Mode 1
   ```

### Part B – Weaken a template on purpose

4. Template console → **User VPN → Subject Name** → **Supply in the request** → confirm the warning → **OK**.

   This one setting combines three conditions: an EKU that allows authentication (*Client Authentication*), enrollment by ordinary users (*CloudUsers*), and the subject chosen by the requester. That's **ESC1** – any member of CloudUsers can request a certificate with the UPN of a domain admin.

5. Scan again: `Invoke-Locksmith -Mode 0`. `User VPN` is now listed as **ESC1** with risk *Critical*.

6. Undo it: **User VPN → Subject Name → Build from this Active Directory information** (fully distinguished name, email, UPN – as in Lab 2.1). Scan again – the finding is gone.

   Why does this happen in real life? An application team needs a certificate with a special name, somebody ticks *Supply in the request* on the existing user template "for a moment", and nobody removes it again.

### Part C – Close ESC8: HTTPS and Extended Protection for web enrollment

7. SUBCA needs a certificate for its own HTTPS binding. Template console → **Web Server v4 → Security** → add **SUBCA$** with Read and **Enroll**. On SUBCA: `certlm.msc` → **Request New Certificate** → **Web Server v4**, common name and DNS name `subca.smart.etc`.

8. **IIS Manager → Default Web Site → Bindings → Add**: **https**, port 443, the new certificate.

9. **Default Web Site → CertSrv**:
   - **SSL Settings**: **Require SSL** → **Apply**.
   - **Authentication → Windows Authentication → Advanced Settings**: **Extended Protection: Required**.
   - **Authentication → Windows Authentication → Providers**: remove **NTLM**, keep **Negotiate:Kerberos** only.

   Extended Protection binds the Windows authentication to the TLS channel – a relayed authentication from another connection no longer fits. This is the mitigation Microsoft describes for this attack class (KB5005413).

   Leave the virtual directory **CertEnroll** as it is: it publishes the CRLs and CA certificates over **HTTP** on purpose. CRLs and CA certificates are signed and public; clients must be able to download them without authentication, and many clients can't check revocation over HTTPS.

10. `iisreset`, then scan again. The ESC8 finding is gone. Test `https://subca.smart.etc/certsrv` from CL1 – it still works with Kerberos.

    Even better: if you don't need the web enrollment pages at all, uninstall the role service **Certification Authority Web Enrollment**. In this course you request everything with the console, `certreq` and Intune.

### Part D – Turn on CA auditing

11. On **SUBCA**:

    ```cmd
    certutil -setreg CA\AuditFilter 127
    auditpol /set /subcategory:"Certification Services" /success:enable /failure:enable
    net stop certsvc && net start certsvc
    ```

    `127` logs every CA event category: start and stop, backup, requests and issuance, revocation, CA configuration, CA security settings and Key Recovery Agent use.

12. Request any certificate (for example `certutil -pulse` on CL1), then open **Event Viewer → Security** on SUBCA: event **4886** (*Certificate Services received a certificate request*) and **4887** (*approved and issued*). Event **4899** appears when a template changes, **4900** when its security changes – the trace Part B would have left.

13. Scan a last time. Note what's left and decide for each finding: fix, accept with a reason, or out of scope for the lab.

### Checkpoint

- [ ] The first scan showed ESC8 and missing auditing
- [ ] Weakening User VPN produced an ESC1 finding, and fixing it removed the finding
- [ ] `/certsrv` requires HTTPS with Extended Protection and Kerberos
- [ ] The CA logs requests and issuances (events 4886, 4887)

**Note:** Scan every PKI you touch – before and after every change. `Invoke-Locksmith -Mode 2` writes the findings to CSV files for a report. Microsoft Defender for Identity runs similar checks continuously when its sensor is installed on the CA, and raises alerts for suspicious certificate requests. The slide *In practice: a half-morning of work* in the course deck lists the order in which to fix a real PKI.
