---
title: 'Lab 3.6 – Report on Cloud PKI with Graph'
lab:
    title: 'Lab 3.6 – Report on Cloud PKI with Graph'
    module: 'Day 3 – Hybrid PKI with Intune and Entra ID'
---

# Lab 3.6 – Report on Cloud PKI with Graph

**Estimated time:** 25 minutes

> **Draft:** This lab guide and the script are new. If a step behaves differently, tell the trainer.

**Goal:** One script lists every Cloud PKI CA of the tenant and every certificate they issued – active, revoked, expired, and the ones that should have been renewed and weren't. The same data you query once by hand in Graph Explorer.

**Why:** On-premises you watch the CA database (Lab 2.10). In the cloud there is no database you can open – but there is Microsoft Graph. Intune shows certificates CA by CA, page by page; for an audit, for a renewal check before a CA expires, or to find devices that stopped checking in, you want everything in one table.

Requires Labs 3.2 to 3.4. Steps on **WinAP1** or any machine with PowerShell and internet. The script is in the [Toolbox](https://github.com/happelm/sSEC-CloudPKI/tree/main/Toolbox/Cloud).

### Part A – Look at the raw data

1. Open [Graph Explorer](https://aka.ms/ge), sign in with the tenant admin, **Modify permissions** → consent to `DeviceManagementConfiguration.Read.All`. Method **GET**, version **beta**:

   ```text
   https://graph.microsoft.com/beta/deviceManagement/cloudCertificationAuthority
   ```

   One object per CA. Find **Intune Issuing CA**: `cloudCertificationAuthorityType` *issuingCertificationAuthority*, `rootCertificateCommonName` = your root, `keyPlatform`, `validityEndDateTime`, `scepServerUrl`, `certificateRevocationListUrl`. Copy its `id`.

2. The certificates of this CA:

   ```text
   https://graph.microsoft.com/beta/deviceManagement/cloudCertificationAuthority/{id}/cloudCertificationAuthorityLeafCertificate
   ```

   Each certificate shows `certificateStatus` (*active*, *revoked*, *expired*), `validityEndDateTime`, `serialNumber`, `revocationDateTime` – and, depending on the certificate, `userPrincipalName`, `deviceName` and `devicePlatform`. User2's revoked certificate from Lab 3.4 is there with its revocation time.

   These are **beta** endpoints: they work and are documented, but may change. Like the list in the admin center, they can take up to 24 hours to show a new certificate.

### Part B – The report

3. In Windows PowerShell (not elevated):

   ```powershell
   New-Item C:\Toolbox -ItemType Directory -Force | Out-Null
   Invoke-WebRequest https://github.com/happelm/sSEC-CloudPKI/archive/refs/heads/main.zip -OutFile "$env:TEMP\pki.zip"
   Expand-Archive "$env:TEMP\pki.zip" -DestinationPath "$env:TEMP\pki" -Force
   Copy-Item "$env:TEMP\pki\sSEC-CloudPKI-main\Toolbox\*" C:\Toolbox -Recurse -Force
   Set-ExecutionPolicy -Scope Process Bypass -Force
   Set-Location C:\Toolbox\Cloud
   .\Get-CloudPkiCertificateReport.ps1 -Days 400
   ```

   Sign in with the tenant admin. `-Days 400` marks every active certificate as *Expires soon*, so you see the flag.

4. Open the two CSV files:
   - **CloudPKI-CAs-…csv**: your BYOCA issuing CA with anchor `RootCA`, key platform, expiry. The flag *CA expires soon* appears one year before the CA expires – time to plan the renewal (for BYOCA: a new CSR, signed by your root).
   - **CloudPKI-Certificates-…csv**: every certificate with status and flags.

5. Run it without `-Days` (default 30 days). In the lab nothing expires soon. In production, an **active** certificate that is close to expiry means the device didn't renew it at the renewal threshold – typically a device that is lost, broken or no longer checks in with Intune.

### Part C – Who did what

6. **Tenant administration → Audit logs** in the Intune admin center, filter **Category: Cloud PKI** (or search for *CloudCertificationAuthority*): creation of the CA, the upload of the signed certificate, the revocation of User2's certificate – each with the admin who did it.

   The same in Graph:

   ```text
   https://graph.microsoft.com/beta/deviceManagement/auditEvents?$filter=activityType eq 'RevokeLeafCertAsync CloudCertificationAuthorityLeafCertificate'
   ```

### Checkpoint

- [ ] You read the CAs and the issued certificates in Graph Explorer
- [ ] The report lists both Cloud PKI files with your BYOCA CA and the certificates of User1 and User2
- [ ] The audit log shows who revoked User2's certificate

**Note:** For an unattended run, give an app registration the application permission `DeviceManagementConfiguration.Read.All` and start the script with `-TenantId -ClientId -CertificateThumbprint` – with a certificate from your own PKI, of course. The safest place is an Azure Automation runbook with a managed identity, which needs no certificate at all.
