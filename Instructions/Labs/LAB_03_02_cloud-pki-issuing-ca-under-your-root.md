---
title: 'Lab 3.2 – Cloud PKI issuing CA under your root (BYOCA)'
lab:
    title: 'Lab 3.2 – Cloud PKI issuing CA under your root (BYOCA)'
    module: 'Day 3 – Hybrid PKI with Intune and Entra ID'
---

# Lab 3.2 – Cloud PKI issuing CA under your root (BYOCA)

**Estimated time:** 40 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** Intune runs an issuing CA in the cloud – **Intune Issuing CA** – whose certificate is signed by **your** offline root CA. It sits next to `SubCA` in your hierarchy and issues certificates to Intune-managed devices through SCEP, without NDES and without a connector.

**Why:** Until Cloud PKI, Intune certificates needed an NDES server, the Intune Certificate Connector and a way to publish NDES to the internet – the most fragile part of many Intune deployments. With *Bring your own CA* (BYOCA), Microsoft runs the issuing CA, the SCEP service, the CRL and the AIA in the cloud – but the trust anchor stays yours. Every device and every server that already trusts `RootCA` trusts the new certificates too.

Follows [Configure Microsoft Cloud PKI – Bring your own CA](https://learn.microsoft.com/intune/cloud-pki/configure-byoca). Requires Lab 3.1. Steps in the Intune admin center and on **ROOTCA**.

```text
                 RootCA (offline, on-premises)
                  │
     ┌────────────┴─────────────┐
   SubCA (AD CS)            Intune Issuing CA (Cloud PKI, BYOCA)
   domain members:          Intune devices:
   autoenrollment           SCEP profiles, CRL and AIA hosted by Microsoft
```

### Part A – Create the issuing CA in Intune

1. Intune admin center → **Tenant administration → Cloud PKI → Create**:
   - **Name**: `Intune Issuing CA`
   - **CA type**: **Issuing CA**
   - **Root CA source**: **Bring your own root CA**
   - **Validity period**: not available – the CA that signs the request decides (step 5).
   - **Extended Key Usages**: **Client authentication**, **Server authentication**, **Email protection**, **Smartcard logon**.

     Choose only what the CA really issues – the EKUs of a CA limit every certificate below it, and you can't add one later without creating a new CA. *Any Purpose* isn't offered on purpose.
   - **Subject attributes**: Common name `Intune Issuing CA`, Organization `smart.etc`.
   - **Key size**: **RSA-4096**.

   **Review + create → Create.** These settings can't be edited afterwards.

2. Open the new CA: status **Signing required**. **Properties → Download CSR** – a file `Intune Issuing CA.req`. Copy it to **ROOTCA** (`C:\Cloud\`).

### Part B – Sign the request with your root

3. On **ROOTCA**, look at the request before you sign it – a CA signs what it has checked:

   ```cmd
   certutil -dump "C:\Cloud\Intune Issuing CA.req"
   ```

   Subject `CN=Intune Issuing CA, O=smart.etc`, a 4096-bit RSA key, and the requested extensions.

4. The root issues certificates for 15 years (Lab 1.1). Cloud PKI issuing CAs are offered with at most 10 years – set the root to 10 years for this signature:

   ```cmd
   certutil -setreg CA\ValidityPeriodUnits 10
   net stop certsvc && net start certsvc
   ```

5. Submit the request. The standalone root keeps it pending, you issue it, then you retrieve the certificate:

   ```cmd
   certreq -submit -config "ROOTCA\RootCA" "C:\Cloud\Intune Issuing CA.req" "C:\Cloud\IntuneIssuingCA.cer"
   ```

   Note the **RequestId** from the output, then:

   ```cmd
   certutil -resubmit <RequestId>
   certreq -retrieve -config "ROOTCA\RootCA" <RequestId> "C:\Cloud\IntuneIssuingCA.cer"
   ```

   Or in the CA console: **Pending Requests → Issue**, then **Issued Certificates → Open → Copy to File**.

6. Check the signed certificate: `certutil -dump C:\Cloud\IntuneIssuingCA.cer` – issuer `CN=RootCA`, *Basic Constraints: Subject Type=CA*, valid for 10 years, and the **CDP and AIA of the root** – `http://subca.smart.etc/CertEnroll/…`.

7. Set the root back to 15 years for the next SubCA renewal:

   ```cmd
   certutil -setreg CA\ValidityPeriodUnits 15
   net stop certsvc && net start certsvc
   ```

### Part C – Activate the issuing CA

8. Copy `IntuneIssuingCA.cer` and the root certificate `C:\Windows\System32\CertSrv\CertEnroll\ROOTCA_RootCA.crt` to the machine with the Intune admin center.

9. Intune admin center → **Cloud PKI → Intune Issuing CA → Properties → Upload signed certificate**:
   - **Signed certificate**: `IntuneIssuingCA.cer`
   - **Chain of trust certificates**: `ROOTCA_RootCA.crt`

   **Save.** After a few minutes, **Refresh**: status **Active**, root common name **External root CA**.

10. Open the CA → **Properties** and note what Microsoft now hosts for you:
    - **SCEP URI** – the registration authority, used in the SCEP profile (Lab 3.3).
    - **CRL distribution point URI** – the CRL for certificates the Intune CA issues, valid for seven days, refreshed every three and a half days and after every revocation.
    - **AIA URI** – for BYOCA, the AIA defined by **your** root.

    **Download** the CA certificate (`Intune Issuing CA.cer`) – Lab 3.3 and Lab 3.4 need it.

### The catch in this design

The Intune Issuing CA certificate carries the **root's** CDP: `http://subca.smart.etc/CertEnroll/RootCA.crl`. Intune devices on the internet – and Entra ID – can't reach that URL. In the lab we accept it; in production, publish the root's CRL and certificate on a URL that is reachable from the internet **before** you sign a BYOCA CA, and include that URL in the root's CDP and AIA (Lab 1.1, Part D). The root CRL contains no secrets – it's signed and public by design.

### Checkpoint

- [ ] The Intune Issuing CA is **Active** with root common name *External root CA*
- [ ] Its certificate was issued by `RootCA`, for 10 years, with 4096-bit RSA
- [ ] You downloaded the CA certificate and know the SCEP URI and the CRL URI

**Note:** A tenant can have up to three Cloud PKI CAs, and BYOCA issuing CAs count towards this limit. Keys of licensed Cloud PKI CAs live in an Azure Managed HSM; CAs created during a trial use software keys and keep them – check **Key platform** in the CA properties.
