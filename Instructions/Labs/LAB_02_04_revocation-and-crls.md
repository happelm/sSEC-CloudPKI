---
title: 'Lab 2.4 – Revocation and CRLs'
lab:
    title: 'Lab 2.4 – Revocation and CRLs'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.4 – Revocation and CRLs

**Estimated time:** 35 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** You revoke a web server certificate and a user certificate and see when – and whether – the clients notice: in the browser, on the command line, with and without cache.

**Why:** Revoking a certificate in the CA console changes nothing on any client. The client only learns about it when it downloads a **new** CRL – and it keeps the old one in its cache until the old one expires. Browsers don't even check every certificate. Knowing these delays is the difference between "revoked" and "actually blocked".

Requires Labs 2.2 and 2.3. Steps on **SUBCA**, **CL1**, **CL2**.

### Part A – The CRL settings

1. On **SUBCA**: CA console → **Revoked Certificates → Properties**:
   - **CRL publication interval**: 8 days
   - **Publish Delta CRLs**: every 3 hours

   **View CRLs** → *Base CRL* and *Delta CRL*: note **Next update** and **Next CRL publish**. A client that downloaded the base CRL this morning won't download it again for eight days – only the delta CRL, every three hours.

### Part B – Revoke the web server certificate

2. **Issued Certificates** → the certificate for `www.smart.etc` (**SAN SSL**, Lab 2.2) → **All Tasks → Revoke Certificate** → reason **Key Compromise** → **Yes**.

3. **Revoked Certificates → All Tasks → Publish → Delta CRL only**. The revocation is now in the delta CRL; the base CRL stays the same until its next publication.

4. On **CL2**: close all Edge windows, open `https://www.smart.etc`. The page opens **without** a warning.

   Chromium-based browsers – Edge and Chrome – don't download CRLs for certificates that chain to a **private** root. For public certificates they rely on their own revocation lists; for your PKI they don't check at all.

5. Turn on online revocation checks for private roots. On **CL2**, in an elevated command prompt (one line):

   ```cmd
   reg add HKLM\SOFTWARE\Policies\Microsoft\Edge /v RequireOnlineRevocationChecksForLocalAnchors /t REG_DWORD /d 1 /f
   ```

   In production you deploy this setting by Group Policy or Intune (**Edge → RequireOnlineRevocationChecksForLocalAnchors**).

6. Close **all** Edge windows (also in the system tray), open `https://www.smart.etc` again. Now: **NET::ERR_CERT_REVOKED**. Check `edge://policy` – the policy is listed as applied.

   With this policy, Edge **fails closed**: if the CRL can't be downloaded, the page doesn't open either. Your CDP must therefore be highly available.

### Part C – Revoke a user certificate

7. On **CL1** as `User1`: export the **User VPN** certificate (without private key) to `C:\Temp\user1.cer` and check it:

   ```cmd
   certutil -urlfetch -verify C:\Temp\user1.cer
   ```

   At the end: `Leaf certificate revocation check passed`.

8. On **SUBCA**: revoke the User1 certificate (reason **Superseded**), then **Publish → New CRL** (base CRL).

9. On **CL1**, run the command from step 7 again. It may still say *passed*: the CRL from step 7 is cached until its *Next update*. Clear the cache and run it once more:

   ```cmd
   certutil -urlcache crl delete
   certutil -setreg chain\ChainCacheResyncFiletime @now
   certutil -urlfetch -verify C:\Temp\user1.cer
   ```

   Now: `Certificate is REVOKED`, with the reason and the time.

10. Sign out and in as `User1`. Autoenrollment removes the revoked certificate and requests a new one (option *remove revoked certificates* in the GPO, Lab 2.3).

### Discussion

| Question | Answer |
|---|---|
| How fast does a revocation reach a client? | At the earliest at the next **delta CRL** download (here up to 3 hours), at the latest when the cached CRL expires (here up to 8 days) |
| Why not publish the base CRL every hour? | Every client downloads the full list every hour – in a large company that's a lot of traffic |
| What if the CDP is down? | Most clients fail closed – **every** certificate becomes invalid, not just revoked ones |
| What helps in real time? | OCSP (Lab 2.5) – one small answer per certificate instead of a full list |

### Checkpoint

- [ ] Edge showed the revoked web server certificate only after the policy was set
- [ ] `certutil` reported the user certificate as revoked after the cache was cleared
- [ ] Autoenrollment replaced the revoked user certificate

**Note:** Leave the revoked **SAN SSL** certificate bound for now. Lab 2.5 shows the same revocation through OCSP. Afterwards, bind a valid certificate again.
