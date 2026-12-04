---
title: 'Appendix – Environment, objects, error codes'
---

# Appendix – Environment, objects, error codes

## Conventions

- Domain **`smart.etc`**, administrator **`smart\administrator`**. Test users **User1** and **User2** in the OU **Cloud**, group **CloudUsers**.
- `certlm.msc` = certificates of the **computer**, `certmgr.msc` = certificates of the **current user**, `certsrv.msc` = CA console, `certtmpl.msc` = template console, `pkiview.msc` = Enterprise PKI health.
- Template **display names** have spaces (*Web Server v4*), template **names** don't (`WebServerv4`). `certreq -attrib "CertificateTemplate:…"` needs the name.
- Values in `<angle brackets>` or `{braces}` are placeholders.

## Machines

| VM | Role | Joined to |
|---|---|---|
| DC1 | Domain controller, DNS | `smart.etc` |
| ROOTCA | Standalone offline root CA `RootCA` | Workgroup |
| SUBCA | Enterprise issuing CA `SubCA`, IIS (`CertEnroll`, web enrollment), Online Responder | `smart.etc` |
| SRV1 | Web server for tests | `smart.etc` |
| CL1, CL2 | Windows 11 clients | `smart.etc` |
| PKI | Second CA *SmartPKI* – not used in the labs | `smart.etc` |
| WinAP1, WinAP2 | Windows 11, created on Day 3 | Microsoft Entra ID, Intune |

## Objects created in the labs

| Object | Type | Lab | Used again in |
|---|---|---|---|
| `RootCA` | Standalone root CA | 1.1 | 1.2, 3.2, 3.3, 3.4 |
| `SubCA` | Enterprise subordinate CA | 1.2 | all of Day 2 |
| `http://subca.smart.etc/CertEnroll/` | CDP/AIA location for both CAs | 1.1, 1.2 | 2.4, 2.10 |
| `Computer VPN`, `User VPN`, `Web Server v4` | Certificate templates (v4) | 2.1 | 2.2, 2.3, 2.5, 2.6, 2.8 |
| `PKI Autoenrollment` | GPO: autoenrollment, credential roaming | 2.3 | 2.4, 2.6 |
| `SmartOCSP` | Online Responder revocation configuration | 2.5 | – |
| `Key Recovery Agent` | Default template, published | 2.6 | – |
| `Kerberos Authentication v4`, `TPM Smart Card Logon` | Certificate templates | 2.7 | 2.9 |
| `MyVSC` on CL1 | TPM virtual smart card | 2.7 | 2.9 |
| `altSecurityIdentities` on User1 | Explicit strong mapping | 2.9 | – |
| `C:\Toolbox`, task `PKI CRL health` on SUBCA | Scripts, scheduled task | 2.10 | – |
| `ACME Web Server` | Certificate template (optional) | 2.11 | – |
| Cloud Sync configuration for `OU=Cloud` | Sync to Entra ID | 3.1 | 3.3, 3.4 |
| `Intune Issuing CA` | Cloud PKI BYOCA issuing CA | 3.2 | 3.3–3.6 |
| `PKI-Devices` | Entra group (WinAP1, WinAP2) | 3.3 | – |
| `Trusted Root – RootCA`, `Trusted Intermediate – Intune Issuing CA`, `SCEP – User – Intune Issuing CA` | Intune profiles | 3.3 | 3.4, 3.5 |
| `smart.etc PKI` | Entra PKI trust store container | 3.4 | 3.5 |
| `PKI – User1 – Phishing-resistant MFA` | Conditional Access policy | 3.5 | – |

## Error codes you will meet

| Code | Name | Usual cause |
|---|---|---|
| `0x80092013` | CRYPT_E_REVOCATION_OFFLINE | The CRL can't be downloaded – wrong CDP, web server down, expired CRL |
| `0x80092012` | CRYPT_E_NO_REVOCATION_CHECK | The certificate has no usable CDP |
| `0x80092010` | CRYPT_E_REVOKED | The certificate is revoked |
| `0x800B0109` | CERT_E_UNTRUSTEDROOT | The root isn't in the trusted root store |
| `0x800B0101` | CERT_E_EXPIRED | A certificate in the chain is expired |
| `0x800B010F` | CERT_E_CN_NO_MATCH | The name isn't in the subject alternative name |
| `0x80094012` | CERTSRV_E_TEMPLATE_DENIED | No *Enroll* permission on the template |
| `0x80094800` | CERTSRV_E_UNSUPPORTED_CERT_TYPE | The template isn't published on this CA |
| Kdcsvc 39 / 40 / 41 | Event on the DC | Certificate can't be strongly mapped (Lab 2.9) |
| CA events 4886 / 4887 | Security log on the CA | Request received / certificate issued (Lab 2.8) |

`certutil -error <code>` translates any code.

## Useful commands

```cmd
certutil -verify -urlfetch <file.cer>         :: build and check the chain, download everything
certutil -url <file.cer>                      :: the same with a GUI (URL Retrieval Tool)
certutil -dump <file>                         :: show a certificate, CRL or request
certutil -CATemplates                         :: templates published on the CA
certutil -getreg CA\CRLPublicationURLs        :: CDP configuration of the CA
certutil -crl                                 :: publish a new CRL
certutil -pulse   /   certutil -pulse -user   :: trigger autoenrollment
certutil -urlcache * delete                   :: empty the URL cache (CRLs, AIA)
certutil -setreg chain\ChainCacheResyncFiletime @now   :: discard cached CRLs
```

## Clean up the tenant

1. Delete the Conditional Access policy `PKI – User1 – Phishing-resistant MFA`.
2. Entra ID → Certificate-based authentication: disable; delete the PKI container `smart.etc PKI`.
3. Intune: delete the SCEP and trusted certificate profiles first – otherwise devices request new certificates. Then **Cloud PKI → Intune Issuing CA → Pause**, revoke its active certificates, **Revoke** the CA and **Delete** it. Revoking and deleting can't be undone. Until deleted, the CA counts towards the limit of three per tenant.
4. Cloud Sync: disable the configuration, uninstall the agent.
