---
title: 'Lab 2.7 – Virtual smart card logon'
lab:
    title: 'Lab 2.7 – Virtual smart card logon'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.7 – Virtual smart card logon

**Estimated time:** 40 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `User1` signs in to `CL1` with a certificate stored in a TPM-based virtual smart card and a PIN – no password.

**Why:** A smart card logon shows everything a certificate-based sign-in needs: a key that can't leave the hardware, a PIN instead of a password, a domain controller with its own certificate, and a CA listed in NTAuth. Windows Hello for Business and FIDO2 keys work on the same principles today – once you have seen a smart card behave, they are easy to understand. The same certificate logic returns on Day 3, when Entra ID accepts certificates.

Requires Labs 1.2 and 2.1. Steps on **SUBCA**, **DC1** and **CL1**. The virtual machine CL1 needs a virtual TPM (Hyper-V: **Settings → Security → Enable Trusted Platform Module**).

### Part A – Certificates for the domain controller

A domain controller only accepts smart card logons if it has a certificate itself – the client checks it the same way the DC checks the user.

1. On **SUBCA**: template console → duplicate **Kerberos Authentication** → name **`Kerberos Authentication v4`**:
   - **Compatibility**: Windows Server 2016 / Windows 10.
   - **Cryptography**: Key Storage Provider, minimum 2048.
   - **Security**: **Domain Controllers** – Read, **Enroll**, **Autoenroll**.

   *Kerberos Authentication* includes the **KDC Authentication** EKU and the domain name in the subject alternative name – what modern clients expect from a KDC certificate. The old *Domain Controller* template is version 1.

2. Publish **Kerberos Authentication v4** on the CA.

3. On **DC1**: `certlm.msc` → **Personal → Request New Certificate** → **Kerberos Authentication v4** → **Enroll**. Check that it was issued by **SubCA** – not by the second CA *SmartPKI* in the environment. A DC certificate from the wrong CA is a classic reason for failing smart card logons.

### Part B – The smart card template

4. Duplicate **Smartcard Logon** → name **`TPM Smart Card Logon`**:
   - **Compatibility**: Windows Server 2016 / Windows 10.
   - **Request Handling**: purpose **Signature and smartcard logon**.
   - **Cryptography**: Provider category **Key Storage Provider**, **Requests must use one of the following providers** → **Microsoft Smart Card Key Storage Provider** only.
   - **Subject Name**: Build from Active Directory, *Fully distinguished name*, alternate name **User principal name (UPN)**.
   - **Security**: **CloudUsers** – Read, **Enroll**.

5. Publish **TPM Smart Card Logon** on the CA.

### Part C – Create the virtual smart card

6. On **CL1**, sign in as `smart\administrator`. Check the TPM: `tpm.msc` – *The TPM is ready for use*, specification version 2.0.

7. In an elevated command prompt:

   ```cmd
   TpmVscMgr create /name MyVSC /pin default /adminkey random /generate
   ```

   `/pin default` sets the PIN **12345678**. `/adminkey random` creates an admin key nobody knows – the card can't be reset, only deleted and recreated.

8. **Device Manager → Smart card readers**: a new reader *Microsoft Virtual Smart Card*. **Smart cards**: the card in it.

### Part D – Enroll and sign in

9. Sign out. Sign in to **CL1** as `User1` **at the console** (Hyper-V connection, not a Remote Desktop session – a virtual smart card isn't redirected through RDP).

10. `certmgr.msc` → **Personal → Request New Certificate** → **TPM Smart Card Logon** → **Enroll**. Windows asks for the PIN of the smart card: **12345678**.

11. Open the certificate: **Details → Enhanced Key Usage** contains *Smart Card Logon* and *Client Authentication*; the **Subject Alternative Name** contains the UPN `user1@smart.etc`. Also note the extension **1.3.6.1.4.1.311.25.2** – Lab 2.9 needs it.

12. Sign out. On the sign-in screen, select **Sign-in options** → the smart card symbol → enter the PIN. User1 is signed in **without a password**.

13. Enter a wrong PIN several times on purpose. A physical card blocks after a few tries; the virtual card answers with growing delays – the TPM's anti-hammering protection.

### Checkpoint

- [ ] DC1 has a certificate from SubCA with the KDC Authentication EKU
- [ ] The smart card certificate's key is in the virtual smart card (Microsoft Smart Card Key Storage Provider)
- [ ] User1 signed in with PIN and smart card

**Note:** For new deployments, Windows Hello for Business or FIDO2 security keys usually replace virtual smart cards – they need no certificate template for every user and work with Microsoft Entra ID directly. The principle is the same: a private key bound to hardware, unlocked by a PIN or biometrics. Where certificates are mandatory – government, regulated industries, the same card for building access – smart cards remain, and Entra ID accepts them through certificate-based authentication (Day 3).
