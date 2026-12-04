---
title: 'Lab 2.1 – Certificate templates done right'
lab:
    title: 'Lab 2.1 – Certificate templates done right'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.1 – Certificate templates done right

**Estimated time:** 35 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `SubCA` publishes exactly the templates this course needs – each one a modern duplicate with its own name, the right key provider and enrollment rights for exactly the group that needs it.

**Why:** A template decides **who** may request **what** certificate with **which** content. Almost every known attack on AD CS (ESC1 to ESC16, Lab 2.8) is a template or a CA setting that allows one of these three too much. The rules in this lab look strict, but each one closes an attack path.

Requires Lab 1.2. Steps on **DC1** and **SUBCA**.

### Rules for every template in this course

- **Never publish a default template.** Duplicate it, give it a name, publish the duplicate. Default templates are version 1: their settings can't be changed, and version 1 templates with *Supply in the request* are vulnerable to ESC15 (CVE-2024-49019).
- **Compatibility:** Certification Authority **Windows Server 2016**, Certificate recipient **Windows 10 / Windows Server 2016** – this makes the duplicate a version 4 template with Key Storage Provider support.
- **Enroll rights for a group, never for *Authenticated Users* or *Domain Users*** – unless every account really needs the certificate.
- **Subject name from Active Directory** (*Build from this Active Directory information*) for every template that can authenticate a user or computer. *Supply in the request* only where the requester must choose the name – web servers – and never together with the *Client Authentication* EKU.

### Part A – Prepare the users

1. On **DC1**: give `User1` and `User2` in the OU `Cloud` an email address – `user1@smart.etc` and `user2@smart.etc` (**Properties → General → E-mail**). User templates that include the email address fail for accounts without one.

### Part B – Create the templates

2. On **SUBCA**: CA console → **Certificate Templates** is empty (`LoadDefaultTemplates=0`, Lab 1.2). Right-click **Certificate Templates → Manage** to open the template console.

3. Duplicate **Computer** → name **`Computer VPN`**:
   - **Compatibility**: Windows Server 2016 / Windows 10.
   - **Cryptography**: Provider category **Key Storage Provider**, minimum key size **2048**, algorithm **RSA**.
   - **Subject Name**: Build from Active Directory, *DNS name*.
   - **Security**: **Domain Computers** – Read, **Enroll**, **Autoenroll**. Remove *Enroll* for every other group except the admin groups.

4. Duplicate **User** → name **`User VPN`**:
   - **Compatibility**: Windows Server 2016 / Windows 10.
   - **General**: validity **2 years**, **Publish certificate in Active Directory** selected.
   - **Request Handling**: purpose **Signature and encryption**.
   - **Cryptography**: Key Storage Provider, minimum key size 2048.
   - **Subject Name**: Build from Active Directory, *Fully distinguished name*, *Include e-mail name in subject name*, alternate name **E-mail name** and **User principal name (UPN)**.
   - **Security**: **CloudUsers** – Read, **Enroll**, **Autoenroll**. Remove *Enroll* for *Domain Users*.

   This template has *Client Authentication*, *Secure Email* and *Encrypting File System* – Lab 2.6 uses it for EFS and key archival, Lab 2.3 for S/MIME with credential roaming.

5. Duplicate **Web Server** → name **`Web Server v4`**:
   - **Compatibility**: Windows Server 2016 / Windows 10.
   - **General**: validity **1 year**.
   - **Cryptography**: Key Storage Provider, minimum key size 2048.
   - **Subject Name**: **Supply in the request** (a web server chooses its DNS names). The EKU is *Server Authentication* only – no client authentication.
   - **Security**: remove *Enroll* for everybody except the admin groups. Add **SRV1$** (computer object) with Read and **Enroll**.

6. Back in the CA console: **Certificate Templates → New → Certificate Template to Issue** → select **Computer VPN**, **User VPN**, **Web Server v4**.

### Part C – Why not the default *Web Server* template?

7. In the template console, open the default **Web Server** template. The tabs *Compatibility*, *Cryptography* and *Extensions* show that it's a **version 1** template: you can't change its key provider or its application policies, and it uses the old CryptoAPI providers.

   ESC15 abuses exactly this: in a version 1 template with *Supply in the request*, the requester can add **application policies** to the request, and the CA copies them into the certificate – a web server certificate suddenly carries *Client Authentication*. Microsoft fixed the CA behaviour in November 2024, but the clean answer is never to publish version 1 templates.

### Part D – Check what you published

8. On **SUBCA** list the published templates and the enrollment rights:

   ```cmd
   certutil -CATemplates
   certutil -v -dsTemplate "User VPN" | findstr /i "msPKI-Certificate-Name-Flag msPKI-Template-Schema-Version"
   ```

   `msPKI-Template-Schema-Version` is **4**. In `msPKI-Certificate-Name-Flag`, `CT_FLAG_ENROLLEE_SUPPLIES_SUBJECT` must **not** appear for `User VPN` – it does appear for `Web Server v4`, and that's fine there.

### Checkpoint

- [ ] The CA publishes exactly three templates: Computer VPN, User VPN, Web Server v4
- [ ] All three are version 4 templates with a Key Storage Provider
- [ ] Only `Web Server v4` lets the requester supply the subject, and it has no client authentication EKU
- [ ] Enrollment rights: Domain Computers, CloudUsers, SRV1 – nobody else

**Note:** *Autoenroll* only works together with *Read* and *Enroll*. Missing *Read* is the most common reason why autoenrollment silently does nothing.
