---
title: 'Lab 1.2 – Install the enterprise subordinate CA'
lab:
    title: 'Lab 1.2 – Install the enterprise subordinate CA'
    module: 'Day 1 – Build the CA hierarchy'
---

# Lab 1.2 – Install the enterprise subordinate CA

**Estimated time:** 50 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `SubCA` is an enterprise CA, signed by `RootCA`, which publishes its CRLs and its certificate over HTTP – and `pkiview.msc` shows no errors for the whole hierarchy.

**Why:** The issuing CA is the CA that works every day: it is integrated with Active Directory, uses certificate templates and serves autoenrollment. The root only signs it once. Most real-world PKI problems are CDP and AIA problems – a client can't download a CRL, so it rejects a perfectly good certificate. This lab makes them visible before they hurt.

Requires Lab 1.1. Most steps on **SUBCA**, some on **ROOTCA**.

### Part A – Trust the root in the domain

1. On **SUBCA**: publish the root certificate in Active Directory – once into the store of trusted roots, once into **NTAuth**, the store of CAs that may issue certificates for Windows logon (smart cards, Lab 2.7):

   ```cmd
   certutil -dspublish -f C:\ROOTCA_RootCA.crt RootCA
   certutil -dspublish -f C:\ROOTCA_RootCA.crt NTAuthCA
   ```

   Every domain member now receives the root certificate through Group Policy. On SUBCA, speed it up and check:

   ```cmd
   gpupdate /force
   certutil -verifystore Root RootCA
   ```

2. Copy `CAPolicy-Sub.inf` to `C:\Windows` and rename it to **`CAPolicy.inf`**:

   ```ini
   [Version]
   Signature="$Windows NT$"

   [certsrv_server]
   RenewalKeyLength=4096
   RenewalValidityPeriodUnits=15
   RenewalValidityPeriod=years
   CRLPeriod=days
   CRLPeriodUnits=8
   CRLDeltaPeriod=hours
   CRLDeltaPeriodUnits=3
   CRLOverlapPeriod=hours
   CRLOverlapUnits=3
   LoadDefaultTemplates=0
   AlternateSignatureAlgorithm=0
   ```

   `LoadDefaultTemplates=0` stops the CA from publishing a dozen default templates during setup – you publish exactly the templates you need in Lab 2.1. An enterprise CA that issues *User*, *Computer*, *Web Server* and more to everybody from day one is a common audit finding.

   The issuing CA publishes a full CRL every 8 days and a delta CRL every 3 hours: revocations reach the clients within hours, without downloading the full list every time.

### Part B – Install the CA and request its certificate

3. **Server Manager → Add roles and features → Active Directory Certificate Services**, role services **Certification Authority** and **Certification Authority Web Enrollment**. Web Enrollment brings IIS with the virtual directory `CertEnroll`, which publishes the CRLs and CA certificates over HTTP. In Lab 2.8 you check why the web enrollment pages themselves are a risk.

4. **Configure Active Directory Certificate Services**:

   | Setting | Value |
   |---|---|
   | Credentials | `smart\administrator` (Enterprise Admins is required for an enterprise CA) |
   | Role services | Certification Authority, Certification Authority Web Enrollment |
   | Setup type | **Enterprise CA** |
   | CA type | **Subordinate CA** |
   | Private key | Create a new private key |
   | Cryptographic provider | **RSA#Microsoft Software Key Storage Provider** |
   | Key length | **4096** |
   | Hash algorithm | **SHA256** |
   | Common name | **SubCA** |
   | Certificate request | **Save a certificate request to file**, accept the suggested file name (`C:\SUBCA.smart.etc_SubCA.req`) |

   The wizard ends with a warning that the setup is incomplete – correct, the CA has no certificate yet.

5. Copy the `.req` file to `ROOTCA` (for example `C:\`).

6. On **ROOTCA**: CA console → **RootCA → All Tasks → Submit new request** → select the `.req` file. A standalone CA doesn't issue automatically: **Pending Requests** → the request → **All Tasks → Issue**.

7. **Issued Certificates** → open the certificate → **Details**. Check:
   - **CRL Distribution Points**: `http://subca.smart.etc/CertEnroll/RootCA.crl`
   - **Authority Information Access**: `http://subca.smart.etc/CertEnroll/ROOTCA_RootCA.crt`
   - **Valid to**: 15 years from today

   If one of them is wrong, stop here – see *Troubleshooting* below.

8. **Copy to File** → **Cryptographic Message Syntax Standard – PKCS #7 (.P7B)** → **Include all certificates in the certification path** → save as `\\SUBCA\C$\SubCA.p7b`. The P7B contains the SubCA certificate **and** the root, so the installation in step 10 can build the chain.

### Part C – Publish the root files over HTTP

9. On **SUBCA**: copy `C:\ROOTCA_RootCA.crt` and `C:\RootCA.crl` into `C:\Windows\System32\CertSrv\CertEnroll`. IIS publishes this folder as `http://subca.smart.etc/CertEnroll/` – the URLs the root wrote into the SubCA certificate now work.

   Test it in a browser on SUBCA:

   ```text
   http://subca.smart.etc/CertEnroll/RootCA.crl
   http://subca.smart.etc/CertEnroll/ROOTCA_RootCA.crt
   ```

   Both must download. If they don't, the SubCA certificate in the next step can't be validated.

### Part D – Start the subordinate CA

10. CA console (`certsrv.msc`) → **SubCA → All Tasks → Install CA Certificate** → select `C:\SubCA.p7b`. Then **All Tasks → Start Service**.

    If the installation reports that the revocation status can't be checked, the CRL from step 9 isn't reachable – fix that first, don't work around it.

11. **SubCA → Properties → Extensions**, extension **CRL Distribution Point (CDP)**. Configure it the same way as on the root, with the SubCA's own name through the variables:
    - Keep the local `C:\Windows\system32\CertSrv\CertEnroll\…` entry – the CA writes base and delta CRLs there.
    - Keep the `ldap://` entry with **Include in all CRLs**, **Include in CRLs** and **Include in the CDP extension of issued certificates** – domain members find the CRL in Active Directory.
    - Replace the `http://` entry by:

      ```text
      http://subca.smart.etc/CertEnroll/<CaName><CRLNameSuffix><DeltaCRLAllowed>.crl
      ```

      with **Include in CRLs. Clients use this to find Delta CRL locations** and **Include in the CDP extension of issued certificates**.
    - Clear the check boxes on `file://`.

12. Extension **Authority Information Access (AIA)**: keep `ldap://` with **Include in the AIA extension of issued certificates**, replace `http://` by:

    ```text
    http://subca.smart.etc/CertEnroll/<ServerDNSName>_<CaName><CertificateName>.crt
    ```

    with **Include in the AIA extension of issued certificates**. **Apply**, restart the service.

13. Delta CRLs have a `+` in their file name (`SubCA+.crl`). IIS blocks such URLs by default as *double escaping*. Allow it for the virtual directory:

    ```cmd
    %windir%\system32\inetsrv\appcmd set config "Default Web Site/CertEnroll" -section:system.webServer/security/requestFiltering /allowDoubleEscaping:true
    ```

14. Publish the CRLs with the new settings:

    ```cmd
    certutil -crl
    ```

### Part E – Check the whole hierarchy

15. Run `pkiview.msc` (**Enterprise PKI**) on SUBCA. Both CAs, every CDP and every AIA location must show **OK**. Red or yellow entries mean a URL can't be reached or a file is expired.

16. The same check on the command line – it downloads every URL in the chain, without cache:

    ```cmd
    certutil -verify -urlfetch C:\SubCA.p7b
    ```

    Look for `Verified "Certificate (0)"` and `Verified "Base CRL (…)"` lines, and for `CERT_TRUST_NO_ERROR` at the end of the chain.

### Troubleshooting

- **Wrong CDP or AIA in the SubCA certificate:** fix the URL on the root (Lab 1.1, Part D), run `certutil -crl` on ROOTCA, request a **new** SubCA certificate (**SubCA → All Tasks → Renew CA Certificate**, without new key), sign it on the root and install it. A certificate can't be edited, only replaced.
- **Delta CRL shows an error in pkiview:** step 13 is missing.
- **Root not trusted on SUBCA:** `gpupdate /force`, then check **Trusted Root Certification Authorities** in `certlm.msc`.

### Checkpoint

- [ ] The SubCA certificate carries the root's HTTP CDP and AIA and is valid for 15 years
- [ ] The SubCA service runs, and its CDP and AIA point to `http://subca.smart.etc/CertEnroll/`
- [ ] `pkiview.msc` shows OK for both CAs, including the delta CRL
- [ ] `certutil -verify -urlfetch` builds the chain to the root without errors

**Note:** After this lab, the root CA would be shut down and stored safely. It is needed again only to publish a new root CRL (every six months – before the old one expires) and to renew the SubCA certificate. A forgotten root CRL is one of the most common causes of a PKI outage: after six months every certificate in the company fails revocation checking at the same time.
