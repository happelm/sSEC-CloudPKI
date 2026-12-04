---
title: 'Lab 3.1 – Connect the domain to Entra ID and Intune'
lab:
    title: 'Lab 3.1 – Connect the domain to Entra ID and Intune'
    module: 'Day 3 – Hybrid PKI with Intune and Entra ID'
---

# Lab 3.1 – Connect the domain to Entra ID and Intune

**Estimated time:** 45 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `User1` and `User2` exist in your Microsoft Entra tenant as synchronized users, and two new Windows 11 machines – `WinAP1` and `WinAP2` – are joined to Entra ID and enrolled in Intune.

**Why:** Today the PKI reaches devices that never see a domain controller. Intune will deliver certificates from a Cloud PKI issuing CA that hangs below **your** root CA, and Entra ID will accept those certificates for sign-in. For that, the users must exist in Entra ID – synchronized from Active Directory, so that their on-premises SID travels along (Lab 3.3 needs it) – and the devices must be managed by Intune.

Cloud services change often. These steps summarize the configuration; the linked Microsoft Learn articles have the current screens.

Requires Day 1 and 2. Steps on **DC1**, the Hyper-V host and the new VMs. You need the Microsoft 365 tenant credentials from your trainer.

### Part A – Synchronize the users with Cloud Sync

1. On **DC1**, sign in to the Microsoft Entra admin center with the tenant admin. Follow [Tutorial – Integrate a single forest with a single Microsoft Entra tenant](https://learn.microsoft.com/entra/identity/hybrid/cloud-sync/tutorial-single-forest):
   - **Entra ID → Entra Connect → Cloud sync → Agents → Download on-premises agent** and install it on DC1 (in production: on a dedicated member server, at least two agents).
   - When the agent asks for Active Directory credentials, use **`smart\administrator`**. The agent creates its own group managed service account for the synchronization.

2. **Cloud sync → New configuration → AD to Microsoft Entra ID sync** for `smart.etc`:
   - **Scoping filters → Selected organizational units** → `OU=Cloud,DC=smart,DC=etc`. Only the users of this OU are synchronized.
   - **Password hash sync**: enabled.
   - **Save**, then **Enable** the configuration.

3. After a few minutes: **Entra ID → Users** – `User1` and `User2` appear with **On-premises sync enabled: Yes**. Open `User1` → **Properties**: **On-premises security identifier** shows the SID from Active Directory.

   The UPN suffix of the users is `smart.etc` – a domain that isn't verified in the tenant. Entra ID replaces it with the `onmicrosoft.com` domain. Note the resulting UPN; Lab 3.4 needs it.

4. **Licenses**: assign `User1` and `User2` a license that includes Intune and Microsoft Cloud PKI – in the course tenant **Microsoft 365 E5**. Since July 2026, Cloud PKI is part of Microsoft 365 E5; without E5 it needs the Intune Suite or the Cloud PKI add-on.

### Part B – Automatic enrollment in Intune

5. Intune admin center → **Devices → Device onboarding → Enrollment → Windows → Automatic Enrollment** (in some tenants: **Entra ID → Mobility (MDM and WIP) → Microsoft Intune**): **MDM user scope: All**.

   Every user who joins a Windows device to Entra ID now enrolls it in Intune automatically.

### Part C – Two cloud-only clients

6. On the **Hyper-V host**, open `C:\Files\AP-Templates\CreateAPVMs.ps1` in the PowerShell ISE. Select **lines 1 to 26 only** and run them with **F8** (*Run Selection*). The script creates the VMs `WinAP1` and `WinAP2` from a Windows 11 template.

7. Start both VMs. In the out-of-box experience:
   - Name the computers `WinAP1` and `WinAP2`.
   - **Set up for work or school** → sign in with `User1` on WinAP1 and `User2` on WinAP2 (the UPN from step 3, password from Active Directory – password hash sync).
   - Register MFA with the Microsoft Authenticator app on your phone when asked.

8. On **WinAP1**: **Settings → Accounts → Access work or school** → the account shows *Connected to … Microsoft Entra ID* → **Info**: the device is managed by Intune. In the Intune admin center: **Devices → Windows** – both devices appear.

   These devices are **not** in the domain `smart.etc`. They can't reach `SUBCA`, they get no Group Policy and no autoenrollment. Everything they get from the PKI today comes through Intune.

### Checkpoint

- [ ] `User1` and `User2` are synchronized, with their on-premises SID
- [ ] Both users have a license with Intune and Cloud PKI
- [ ] `WinAP1` and `WinAP2` are Entra joined and enrolled in Intune

**Note:** Cloud Sync and Entra Connect are two tools for the same job. Cloud Sync uses a light agent and keeps the configuration in the cloud; Entra Connect is a full sync server with more options. Either one synchronizes the on-premises SID that Intune certificates need for strong mapping.
