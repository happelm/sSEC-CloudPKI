# Toolbox

PowerShell scripts for the PKI tasks that are tedious by hand and fatal when forgotten: certificates that expire without a successor, CRLs that run out, and the certificates Cloud PKI issued. You use them in [Lab 2.10](../Instructions/Labs/LAB_02_10_watch-your-pki-with-scripts.md) and [Lab 3.6](../Instructions/Labs/LAB_03_06_report-on-cloud-pki-with-graph.md) and can take them home afterwards.

> **Draft:** The scripts are new. The CRL parser was tested against CRLs with UTCTime and delta CRL indicator; the Graph property names were checked against a tenant with Cloud PKI. Run each script once in a test environment before you rely on it.

| Script | What it does | Changes something |
|---|---|---|
| [OnPrem/Get-CAExpiringCertificates.ps1](OnPrem/Get-CAExpiringCertificates.ps1) | Issued certificates of an AD CS CA that expire within `-Days`, marked *Renewed* when a newer certificate with the same template and name exists. CSV report, exit code 1 when something expires without a successor. | No |
| [OnPrem/Test-CrlHealth.ps1](OnPrem/Test-CrlHealth.ps1) | Reads CRLs from files, URLs or the CDPs of certificates, shows base/delta, issuer, next update and time left. Warning below `-WarnPercent` of the lifetime, exit code 1 for a scheduled task or monitoring. | No |
| [Cloud/Get-CloudPkiCertificateReport.ps1](Cloud/Get-CloudPkiCertificateReport.ps1) | All Microsoft Cloud PKI CAs of the tenant and every certificate they issued, with status, expiry and flags. Two CSV files. Microsoft Graph beta. | No |

## Run a script

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
Get-Help .\<script>.ps1 -Full
.\<script>.ps1 <parameters>
```

- The on-premises scripts need Windows PowerShell 5.1 or PowerShell 7. `Get-CAExpiringCertificates.ps1` uses `certutil` and read access to the CA database.
- The Cloud PKI script installs `Microsoft.Graph.Authentication` for your account if it's missing, signs in interactively (or unattended with `-TenantId -ClientId -CertificateThumbprint`) and connects only when the current session lacks the permission.
- CSV files use the delimiter `;` and UTF-8, so Excel with German regional settings opens them directly.
