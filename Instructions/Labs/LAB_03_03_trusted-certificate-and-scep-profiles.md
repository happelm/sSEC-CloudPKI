---
title: 'Lab 3.3 – Trusted certificate and SCEP profiles'
lab:
    title: 'Lab 3.3 – Trusted certificate and SCEP profiles'
    module: 'Day 3 – Hybrid PKI with Intune and Entra ID'
---

# Lab 3.3 – Trusted certificate and SCEP profiles

**Estimated time:** 40 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `WinAP1` and `WinAP2` trust your root CA and the Intune Issuing CA, and each user receives a client authentication certificate from the Intune Issuing CA – including the on-premises SID for strong mapping.

**Why:** A device that's not in the domain gets no trusted roots from Group Policy and no autoenrollment. Intune replaces both: a **trusted certificate profile** delivers the CA certificates, a **SCEP profile** makes the device create a key pair, send a request to the Cloud PKI SCEP service and install the issued certificate. The private key is created on the device and never leaves it.

Requires Lab 3.2. Steps in the Intune admin center and on **WinAP1** and **WinAP2**.

### Part A – Trust the CAs

1. Create a group **`PKI-Devices`** in Entra ID with `WinAP1` and `WinAP2` as members (or use a dynamic device group).

2. Intune admin center → **Devices → Windows → Configuration → Create → New policy** → platform **Windows 10 and later**, profile type **Templates → Trusted certificate**:
   - Name: `Trusted Root – RootCA`
   - Certificate file: `ROOTCA_RootCA.crt` (Lab 3.2, step 8)
   - Destination store: **Computer certificate store – Root**
   - Assignment: `PKI-Devices`

3. A second trusted certificate profile:
   - Name: `Trusted Intermediate – Intune Issuing CA`
   - Certificate file: `Intune Issuing CA.cer` (Lab 3.2, step 10)
   - Destination store: **Computer certificate store – Intermediate**
   - Assignment: `PKI-Devices`

4. On **WinAP1**: **Settings → Accounts → Access work or school → Info → Sync**. Then `certlm.msc`: **RootCA** under *Trusted Root Certification Authorities*, **Intune Issuing CA** under *Intermediate Certification Authorities*.

   The root profile is the anchor of everything that follows: the SCEP profile in Part B refers to it, and a certificate is only installed if its chain ends at that root.

### Part B – The SCEP profile

5. Copy the SCEP URI: **Tenant administration → Cloud PKI → Intune Issuing CA → Properties → SCEP URI → Copy to clipboard**. Leave the placeholder `{% raw %}{{CloudPKIFQDN}}{% endraw %}` in the URI as it is – Intune replaces it on the device.

6. **Devices → Windows → Configuration → Create → New policy** → **Windows 10 and later**, **Templates → SCEP certificate**:

   | Setting | Value |
   |---|---|
   | Name | `SCEP – User – Intune Issuing CA` |
   | Certificate type | **User** |
   | Subject name format | `CN={% raw %}{{UserName}}{% endraw %},E={% raw %}{{EmailAddress}}{% endraw %}` |
   | Subject alternative name | **User principal name (UPN)** = `{% raw %}{{UserPrincipalName}}{% endraw %}` |
   | | **URI** = `{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}` |
   | Certificate validity period | **1 year** |
   | Key storage provider (KSP) | **Enroll to Trusted Platform Module (TPM) KSP if present, otherwise Software KSP** |
   | Key usage | **Digital signature**, **Key encipherment** |
   | Key size (bits) | **2048** |
   | Hash algorithm | **SHA-2** |
   | Root Certificate | the profile **Trusted Root – RootCA** |
   | Extended key usage | **Client Authentication** (1.3.6.1.5.5.7.3.2), **Secure Email** (1.3.6.1.5.5.7.3.4) |
   | Renewal threshold (%) | **20** |
   | SCEP Server URLs | the SCEP URI from step 5 |

   Assignment: **`PKI-Devices`** – a user certificate profile assigned to a device group issues a certificate for the user who signs in on that device.

   The settings in detail:
   - **Key usage** describes what the key may do (sign, encrypt keys); **extended key usage** describes what the certificate is for (client authentication, mail). They are two different extensions – don't mix them up.
   - **`{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}`** puts the user's on-premises SID into the SAN as `tag:microsoft.com,2022-09-14:sid:<SID>`. That's the **strong mapping** from Lab 2.9: without it, a domain controller rejects this certificate for Wi-Fi, VPN or any other logon against Active Directory. Entra ID doesn't need it – but you don't want two profiles.
   - **TPM KSP** keeps the key in the TPM of the device. The virtual machines have a virtual TPM.
   - Every EKU in the profile must also be in the EKUs of the issuing CA (Lab 3.2, step 1), otherwise no certificate is issued.

7. Optional: a second profile with **Certificate type Device**, subject `CN={% raw %}{{AAD_Device_ID}}{% endraw %}`, SAN **DNS** = `{% raw %}{{DeviceName}}{% endraw %}`, EKU **Client Authentication** – the typical machine certificate for Wi-Fi and VPN before the user signs in.

### Part C – Check the result

8. On **WinAP1** as `User1`: sync again (**Access work or school → Info → Sync**), wait a few minutes. Open `certmgr.msc` (current user) → **Personal → Certificates**: a certificate for `User1`, issued by **Intune Issuing CA**.

9. Open it:
   - **Certification Path**: User1 → Intune Issuing CA → RootCA.
   - **Subject Alternative Name**: the UPN and a URL `tag:microsoft.com,2022-09-14:sid:S-1-5-21-…` – compare the SID with the one of `User1` in Active Directory.
   - **Details → CRL Distribution Points**: a Microsoft-hosted URL (`…pki.azure.net…`).

   Then on the command line:

   ```cmd
   certutil -user -store My
   ```

   The line *Provider = Microsoft Platform Crypto Provider* means the key is in the TPM.

10. Intune admin center → **Cloud PKI → Intune Issuing CA → View all certificates**: the certificates for User1 and User2 with status, validity and the device. The report can take up to 24 hours to show a newly issued certificate – if the list is still empty, continue and look again later. Here you can also **revoke** a single certificate – the next CRL contains it within minutes.

11. **Devices → Monitor → Certificates** (or the SCEP profile → **Device status**) shows the deployment status per device and user. A SCEP profile that stays *Pending* usually means one of three things: the root profile isn't applied yet, a variable in the subject is empty (a user without email address), or an EKU that the CA doesn't have.

### Checkpoint

- [ ] Both devices trust RootCA and the Intune Issuing CA
- [ ] User1 and User2 have a certificate from the Intune Issuing CA with UPN and SID in the SAN
- [ ] The private key is in the TPM
- [ ] The certificates are listed in the Cloud PKI CA in Intune

**Note:** Intune renews a SCEP certificate automatically when the remaining validity falls below the renewal threshold – here 20 % of a year, about 73 days before expiry. A device that is offline longer than that loses its certificate when it expires. The report script in Lab 3.6 finds such devices.
