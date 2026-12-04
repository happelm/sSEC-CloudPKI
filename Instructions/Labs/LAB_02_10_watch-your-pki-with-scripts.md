---
title: 'Lab 2.10 – Watch your PKI with scripts'
lab:
    title: 'Lab 2.10 – Watch your PKI with scripts'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.10 – Watch your PKI with scripts

**Estimated time:** 30 minutes

> **Draft:** This lab guide and the scripts are new. If a step behaves differently, tell the trainer.

**Goal:** Two scripts watch what most PKIs fail on: certificates that expire without a successor, and CRLs that run out. One of them runs every morning as a scheduled task.

**Why:** A PKI rarely breaks because of an attack. It breaks on a Monday morning because a web server certificate expired that somebody requested by hand two years ago, or because the root CA's CRL – published twice a year from a machine in a safe – ran out and every certificate in the company failed revocation checking at once. Both are predictable weeks in advance, if somebody looks. The scripts look for you.

Requires Labs 1.2 to 2.5. Steps on **SUBCA**. The scripts are in the [Toolbox](https://github.com/happelm/sSEC-CloudPKI/tree/main/Toolbox) of this course.

### Part A – Get the scripts

1. On **SUBCA**, in Windows PowerShell as administrator:

   ```powershell
   New-Item C:\Toolbox -ItemType Directory -Force | Out-Null
   Invoke-WebRequest https://github.com/happelm/sSEC-CloudPKI/archive/refs/heads/main.zip -OutFile "$env:TEMP\pki.zip"
   Expand-Archive "$env:TEMP\pki.zip" -DestinationPath "$env:TEMP\pki" -Force
   Copy-Item "$env:TEMP\pki\sSEC-CloudPKI-main\Toolbox\*" C:\Toolbox -Recurse -Force
   Set-ExecutionPolicy -Scope Process Bypass -Force
   Set-Location C:\Toolbox\OnPrem
   ```

   No internet in your lab? Your trainer has the files on the course share.

### Part B – Expiring certificates

2. Run the report with a long window, so the certificates of this week count as *expiring*:

   ```powershell
   .\Get-CAExpiringCertificates.ps1 -Days 800
   ```

   The script reads the CA database (`certutil -view`) and lists every issued, unrevoked certificate that expires within the window:
   - **Renewed** – a newer certificate with the same template and name exists. Typically autoenrollment: nothing to do.
   - **Expires soon** – no successor. That's your list.

   Which of your certificates are *Renewed*, which *Expires soon*? Why are the web server certificates of Lab 2.2 in the second group, and the User VPN certificates in the first?

3. Narrow it down to what is requested by hand:

   ```powershell
   .\Get-CAExpiringCertificates.ps1 -Days 800 -Template WebServerv4
   ```

### Part C – CRL health

4. Check the CRL files the CA publishes:

   ```powershell
   .\Test-CrlHealth.ps1
   ```

   Without parameters the script reads every `.crl` in `CertSrv\CertEnroll` and shows, for each, the type (base or delta), the issuer, the next update and the time left. Note how different the numbers are: six months for the root, eight days for SubCA's base CRL, three hours for the delta CRL.

5. Check what clients really see – the CRLs over HTTP, through the CDPs of a real certificate chain:

   ```powershell
   .\Test-CrlHealth.ps1 -CertificatePath C:\Windows\System32\CertSrv\CertEnroll\SUBCA.smart.etc_SubCA.crt
   .\Test-CrlHealth.ps1 -Url http://subca.smart.etc/CertEnroll/SubCA.crl, http://subca.smart.etc/CertEnroll/SubCA+.crl
   ```

   The first command follows the CDP inside the SubCA certificate – that's the **root's** CRL.

6. Break it on purpose. Stop the website: `Stop-Website 'Default Web Site'`, run step 5 again – **Error** for every URL. Start it again: `Start-Website 'Default Web Site'`.

   The status is **Warning** when less than 20 % of a CRL's lifetime is left (`-WarnPercent`). For the root that's about five weeks before expiry – enough time to start the offline root, publish a new CRL and copy it to the web server.

### Part D – Every morning

7. Create a scheduled task that runs the CRL check daily and writes to a log:

   ```powershell
   $arguments = '-NoProfile -ExecutionPolicy Bypass -Command "& C:\Toolbox\OnPrem\Test-CrlHealth.ps1 -CertificatePath C:\Windows\System32\CertSrv\CertEnroll\SUBCA.smart.etc_SubCA.crt *>> C:\Toolbox\crl-health.log; exit $LASTEXITCODE"'
   $action  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arguments
   $trigger = New-ScheduledTaskTrigger -Daily -At 7am
   Register-ScheduledTask -TaskName 'PKI CRL health' -Action $action -Trigger $trigger -User 'SYSTEM' -RunLevel Highest | Out-Null
   Start-ScheduledTask -TaskName 'PKI CRL health'
   ```

8. After a few seconds: `Get-Content C:\Toolbox\crl-health.log` and `Get-ScheduledTaskInfo 'PKI CRL health'` – **LastTaskResult 0** means all CRLs OK, **1** means at least one needs attention. Monitoring tools can watch exactly this exit code.

### Checkpoint

- [ ] The expiry report separates renewed certificates from those without a successor
- [ ] The CRL check shows the different lifetimes of root, base and delta CRL
- [ ] With the website stopped, the HTTP check reported errors
- [ ] The scheduled task ran with result 0

**Note:** In production, send the result where somebody reads it: a mail from the scheduled task, a monitoring agent that evaluates the exit code, or the log collected by your SIEM. Clean up in the lab: `Unregister-ScheduledTask 'PKI CRL health' -Confirm:$false`.
