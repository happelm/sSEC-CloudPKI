---
title: 'Lab 1.1 – Install the offline root CA'
lab:
    title: 'Lab 1.1 – Install the offline root CA'
    module: 'Day 1 – Build the CA hierarchy'
---

# Lab 1.1 – Install the offline root CA

**Estimated time:** 40 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `RootCA` is a standalone root CA with a 4096-bit key, valid for 25 years, which publishes its CRL every six months to a URL that clients can reach over HTTP.

**Why:** The root CA is the trust anchor of everything you build this week. Every decision you make here – key length, validity, where the CRL lives – is written into every certificate below it and can only be changed by issuing new certificates. That's why the root is planned first and then switched off.

Do this lab on **ROOTCA**.

### Part A – Prepare CAPolicy.inf

1. Copy `CAPolicy-Root.inf` from the course folder (or from [Labfiles](https://github.com/happelm/sSEC-CloudPKI/tree/main/Labfiles)) to `C:\Windows` and rename it to **`CAPolicy.inf`**. The setup reads this file **while** it creates the CA – a CAPolicy.inf copied afterwards has no effect.

   ```ini
   [Version]
   Signature="$Windows NT$"

   [certsrv_server]
   RenewalKeyLength=4096
   RenewalValidityPeriodUnits=25
   RenewalValidityPeriod=years
   CRLPeriod=months
   CRLPeriodUnits=6
   CRLDeltaPeriodUnits=0
   CRLDeltaPeriod=years
   CRLOverlapPeriod=hours
   CRLOverlapUnits=3
   AlternateSignatureAlgorithm=0

   [CRLDistributionPoint]
   Empty=True

   [AuthorityInformationAccess]
   Empty=True
   ```

   What each part does:
   - `CRLPeriodUnits=6` months: the root CA only revokes subordinate CAs, which almost never happens – a long CRL period means you start the offline root twice a year.
   - `CRLDeltaPeriodUnits=0`: no delta CRLs for the root.
   - `Empty=True` for CDP and AIA: the **root certificate itself** gets no CRL and no AIA extension. Nothing can revoke a root – it is trusted because it's in the trust store, not because a CRL says so.
   - `AlternateSignatureAlgorithm=0`: classic PKCS#1 v1.5 signatures. Some devices and network components can't verify the alternative RSASSA-PSS format.

   Check in **File Explorer → View → Show → File name extensions** that the file isn't called `CAPolicy.inf.txt`.

### Part B – Install the CA

2. **Server Manager → Add roles and features → Active Directory Certificate Services**, role service **Certification Authority** only.

3. After the installation, select **Configure Active Directory Certificate Services on the destination server**:

   | Setting | Value |
   |---|---|
   | Role services | Certification Authority |
   | Setup type | **Standalone CA** (the server isn't domain-joined) |
   | CA type | **Root CA** |
   | Private key | Create a new private key |
   | Cryptographic provider | **RSA#Microsoft Software Key Storage Provider** |
   | Key length | **4096** |
   | Hash algorithm | **SHA512** |
   | Common name | **RootCA** – delete the suggested distinguished name suffix |
   | Validity period | **25 years** |

   In production the key belongs in a hardware security module (HSM). The provider name is the place where you would choose it.

4. Open the CA console (`certsrv.msc`) → **RootCA → Properties → View Certificate**. Check:
   - **Valid from … to …**: 25 years.
   - **Details**: no *CRL Distribution Points* and no *Authority Information Access* field.

5. **Revoked Certificates → Properties**: CRL publication interval **6 Months**, **Publish Delta CRLs** cleared – the values from CAPolicy.inf.

### Part C – Validity of issued certificates

6. A standalone CA issues certificates for one year by default. The subordinate CA needs much longer:

   ```cmd
   certutil -setreg CA\ValidityPeriodUnits 15
   certutil -setreg CA\ValidityPeriod "Years"
   net stop certsvc && net start certsvc
   ```

   A CA never issues a certificate that lives longer than its own – 15 years for the subordinate CA fits into the 25 years of the root.

### Part D – CDP and AIA for the certificates the root issues

The root certificate has no CDP and AIA, but the certificates it **issues** – the subordinate CA – must say where to find the root's CRL and certificate. Both are published on the web server of `SUBCA` in Lab 1.2.

7. **RootCA → Properties → Extensions**, extension **CRL Distribution Point (CDP)**:
   - Remove the `ldap://` and `http://` entries. Keep the local `C:\Windows\system32\CertSrv\CertEnroll\…` entry – that's where the CA writes the CRL file.
   - Clear all check boxes on the `file://` entry if there is one.
   - **Add** the HTTP location. Build it with the **variables from the drop-down list** – typed variable names don't work:

     ```text
     http://subca.smart.etc/CertEnroll/<CaName><CRLNameSuffix><DeltaCRLAllowed>.crl
     ```

   - On the new entry, select **Include in CRLs. Clients use this to find Delta CRL locations** and **Include in the CDP extension of issued certificates**.

8. Same tab, extension **Authority Information Access (AIA)**:
   - Remove the `ldap://` and `http://` entries, clear the check boxes on `file://`.
   - **Add**:

     ```text
     http://subca.smart.etc/CertEnroll/<ServerDNSName>_<CaName><CertificateName>.crt
     ```

   - Select **Include in the AIA extension of issued certificates**.

   **Apply** and allow the service to restart.

9. Check the result on the command line – it's faster to read than the dialog:

   ```cmd
   certutil -getreg CA\CRLPublicationURLs
   certutil -getreg CA\CACertPublicationURLs
   ```

10. Publish a new CRL so it contains the new CDP settings:

    ```cmd
    certutil -crl
    ```

### Part E – Hand the root certificate over

11. Copy the root certificate and its CRL from `C:\Windows\System32\CertSrv\CertEnroll` to `\\SUBCA\C$\` (sign in with `smart\administrator` when asked). Keep the file names – they must match the AIA and CDP URLs:
    - `ROOTCA_RootCA.crt` – the root certificate
    - `RootCA.crl` – the root's CRL

### Checkpoint

- [ ] The root certificate is valid for 25 years and has no CDP and no AIA extension
- [ ] The CRL interval is six months, without delta CRLs
- [ ] `certutil -getreg CA\CRLPublicationURLs` shows the HTTP URL on `subca.smart.etc` with the flags for the CDP extension
- [ ] `ROOTCA_RootCA.crt` and `RootCA.crl` are on `SUBCA`

**Note:** If the CDP or AIA URL is wrong, every certificate the root issues carries the wrong URL. You can fix the URL here, but you must then issue the subordinate CA certificate again – Lab 1.2, *Troubleshooting*.
