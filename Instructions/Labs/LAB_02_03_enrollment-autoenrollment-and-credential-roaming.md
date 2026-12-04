---
title: 'Lab 2.3 – Enrollment, autoenrollment and credential roaming'
lab:
    title: 'Lab 2.3 – Enrollment, autoenrollment and credential roaming'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.3 – Enrollment, autoenrollment and credential roaming

**Estimated time:** 40 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `User1` requests a certificate by hand once, then gets it automatically on every sign-in – and the **same** certificate with the **same** private key follows him from `CL1` to `CL2`.

**Why:** Manual enrollment doesn't scale and is forgotten at renewal. Autoenrollment solves both. But autoenrollment gives every machine its **own** key pair – fine for authentication, a problem for encryption: an S/MIME mail encrypted for User1's key on CL1 can't be read on CL2 with a different key. Credential roaming keeps one key for the user on every domain-joined machine.

Requires Lab 2.1. Steps on **CL1**, **CL2** and **DC1**.

### Part A – Manual enrollment

1. Sign in to **CL1** as `User1`. Open `certmgr.msc` (current user) → **Personal → Certificates → All Tasks → Request New Certificate** → *Active Directory Enrollment Policy*.

2. Select **Show all templates**. Which templates are listed as unavailable, and what reason does Windows give for each? *(Hint: the reason is the template's security or the subject name.)*

3. Select **User VPN** → **Enroll**. Open the new certificate and check:
   - **Certification Path**: User1 → SubCA → RootCA, all without warning.
   - **Details**: *CRL Distribution Points*, *Authority Information Access*, *Subject Alternative Name* with email and UPN.
   - **Valid to**: two years.

4. Delete the certificate. What would that mean if User1 had already encrypted files or received encrypted mail with it? Keep the answer in mind for Lab 2.6.

### Part B – Autoenrollment

5. On **DC1**: **Group Policy Management** → create a GPO **`PKI Autoenrollment`**, link it to the OU **`Cloud`** and to the OU of the client computers.

6. Edit the GPO:
   - **Computer Configuration → Policies → Windows Settings → Security Settings → Public Key Policies → Certificate Services Client – Auto-Enrollment**: **Enabled**, select **Renew expired certificates, update pending certificates, and remove revoked certificates** and **Update certificates that use certificate templates**.
   - **User Configuration →** same path: the same settings.

7. On **CL1**: `gpupdate /force`, sign out and in again as `User1`. Check:
   - `certmgr.msc` (user): a **User VPN** certificate.
   - `certlm.msc` (computer): a **Computer VPN** certificate.

   Autoenrollment runs at sign-in and every eight hours. To trigger it immediately: `certutil -pulse` (computer) and `certutil -pulse -user` (user).

8. Write down the **serial number** of User1's User VPN certificate on CL1.

### Part C – Credential roaming for S/MIME

9. Sign in to **CL2** as `User1` (without credential roaming). Autoenrollment issues a User VPN certificate there too. Compare its serial number with step 8 – it's a **different** certificate with a **different** private key.

   For signing and authentication that's exactly right. For encryption it isn't: a colleague who encrypts a mail to User1 uses the certificate published in Active Directory – Outlook on the other machine has a different key and can't decrypt it.

10. On **DC1**, edit the GPO **PKI Autoenrollment** → **User Configuration → Policies → Windows Settings → Security Settings → Public Key Policies → Certificate Services Client – Credential Roaming** → **Enabled**. Keep the defaults.

11. On **CL1** as `User1`: `gpupdate /force`, sign out. Signing out uploads the user's certificates and keys, encrypted, into the user object in Active Directory (`msPKIAccountCredentials`).

12. On **CL2**: sign out, `gpupdate /force` as administrator, sign in again as `User1`. Open `certmgr.msc` → **Personal**. The certificate from CL1 with the serial number from step 8 is now there, **with** its private key (key symbol on the icon).

13. On **DC1** (Active Directory Users and Computers, **View → Advanced Features**) → `User1` → **Attribute Editor** → `msPKIAccountCredentials`: the roamed credentials, encrypted.

### When to use what

| Scenario | Solution |
|---|---|
| Authentication (VPN, Wi-Fi, CBA) | Autoenrollment, Intune SCEP – **one key per device**, never roam |
| S/MIME or EFS on several **domain-joined** Windows machines | **Credential roaming** |
| S/MIME on Intune-managed devices (Windows, iOS, Android) | Intune **PKCS imported certificate** profile – the same certificate and key delivered to every device |
| S/MIME across everything, highest assurance | Smart card or security key (PIV) – the key travels physically with the user |
| Lost key, user left, legal request | **Key archival** on the CA (Lab 2.6) – recovery by an admin, not daily use |

### Checkpoint

- [ ] You explained why some templates are unavailable to User1
- [ ] Autoenrollment issued a User VPN and a Computer VPN certificate without a click
- [ ] Without roaming, CL2 had a different certificate; with roaming, CL2 has the certificate from CL1 with its key

**Note:** Credential roaming works only for Active Directory accounts on domain-joined machines – not for Microsoft Entra joined devices. The credentials in AD are protected with the user's DPAPI keys; protect the attribute like a password.
