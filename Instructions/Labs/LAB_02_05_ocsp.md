---
title: 'Lab 2.5 – OCSP'
lab:
    title: 'Lab 2.5 – OCSP'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.5 – OCSP

**Estimated time:** 35 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `SUBCA` runs an Online Responder. New certificates carry its URL, and clients ask it about one certificate instead of downloading the whole CRL.

**Why:** A CRL grows with every revocation and is downloaded in full by every client. OCSP answers one question – *is serial number X revoked?* – with a small signed response. It's faster for clients and the standard for TLS on the internet. The responder itself still reads the CA's CRL: OCSP doesn't make revocation faster than the CRL it's built on, unless the responder refreshes often.

Requires Lab 2.4. Steps on **SUBCA**, **SRV1** and **CL2**.

### Part A – Install the Online Responder

1. On **SUBCA**: **Server Manager → Add roles and features → Active Directory Certificate Services** → add the role service **Online Responder**. Then **Configure Active Directory Certificate Services on the destination server** → **Online Responder** → **Configure**.

2. The responder signs its answers with its own certificate. In the template console, open **OCSP Response Signing** → **Security** → add the computer **SUBCA$** with Read and **Enroll**. Publish the template on the CA (**Certificate Template to Issue**).

   This is the one default template we publish unchanged: it's a version 3 template, issued only to the responder, with its own short validity and the *OCSP No Check* extension. It has none of the problems of version 1 templates (Lab 2.1).

### Part B – The revocation configuration

3. Open **Online Responder Management** (`ocsp.msc`) → **Revocation Configuration → Add Revocation Configuration**:
   - Name: **SmartOCSP**
   - CA certificate: **Select a certificate for an existing enterprise CA** → browse → **SubCA**
   - Signing certificate: **Automatically select a signing certificate**, **Auto-Enroll for an OCSP signing certificate**, template **OCSP Response Signing**
   - Revocation provider → **Provider**: the base and delta CRL URLs of SubCA are filled in. Select **Refresh CRLs based on their validity periods** and set **Update CRLs at this refresh interval** to **5** minutes.

4. **Array Configuration → SUBCA**: the revocation configuration shows status **Working**. If it shows *Bad signing certificate*, the template permission from step 2 is missing – fix it, then **Assign Signing Certificate**.

### Part C – Tell the clients where to ask

5. CA console → **SubCA → Properties → Extensions → Authority Information Access (AIA) → Add**:

   ```text
   http://subca.smart.etc/ocsp
   ```

   Select **Include in the online certificate status protocol (OCSP) extension**. **Apply**, restart the CA service.

6. Run `pkiview.msc`. The SubCA now shows an **OCSP Location #1** with status OK. If pkiview reports an error for the *CA Exchange* certificate, revoke the current CA Exchange certificate in **Issued Certificates** and restart the service – after about a minute the CA issues itself a new one, and pkiview is clean again.

### Part D – OCSP in action

7. Only **new** certificates contain the OCSP URL. On **SRV1**, request a new **Web Server v4** certificate for `www.smart.etc` and `srv1.smart.etc` (as in Lab 2.2), friendly name **OCSP SSL**, bind it to the Default Web Site. In **Details → Authority Information Access** you see two entries: *Certification Authority Issuer* and *On-line Certificate Status Protocol*.

8. Export it to `C:\Temp\ocsp.cer` and check it:

   ```cmd
   certutil -urlfetch -verify C:\Temp\ocsp.cer
   ```

   In the output, the leaf certificate now shows an `OCSP` line with `Verified` – Windows asked the responder first and only fell back to the CRL if necessary.

9. On **CL2**, turn on the CAPI2 log: **Event Viewer → Applications and Services Logs → Microsoft → Windows → CAPI2 → Operational → Enable Log**.

10. On **SUBCA**: revoke the **OCSP SSL** certificate, **Publish → Delta CRL only**. Wait at least five minutes – the responder's refresh interval.

11. On **CL2**: close all Edge windows, open `https://www.smart.etc` – **NET::ERR_CERT_REVOKED**. In the CAPI2 log, find the events *Retrieve Object from Network* with the OCSP URL and *Verify Revocation* with the result.

12. On **SRV1**, bind a valid certificate again (request a new **Web Server v4** certificate).

### Checkpoint

- [ ] The revocation configuration SmartOCSP is *Working*
- [ ] New certificates contain the OCSP URL in the AIA extension
- [ ] After revocation, the CAPI2 log shows the OCSP request and the revoked result

**Note:** On the internet, OCSP is being phased out – the CA/Browser Forum made it optional for public CAs, and Let's Encrypt, the largest public CA, shut its OCSP service down in 2025 for privacy and cost reasons and relies on CRLs again. For an internal PKI with many clients and frequent revocations, an Online Responder is still useful.
