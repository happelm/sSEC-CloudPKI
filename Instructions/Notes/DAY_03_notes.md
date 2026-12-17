---
title: 'Day 3 notes – Hybrid PKI with Intune and Entra ID'
---

# Day 3 notes – Hybrid PKI with Intune and Entra ID

> Summary of what was covered on Day 3, with sources – not a transcript. Recommendations marked "trainer recommendation" are field experience, not Microsoft documentation. Sources without a link are non-Microsoft references named on the slides.

## Key takeaways

- Most PKI outages are predictable weeks in advance: a certificate that expires without a successor, or a CRL that runs out. Watch both with a script.
- Microsoft Cloud PKI runs the issuing CA, the SCEP registration authority, the CRL and the AIA in the cloud. No NDES, no certificate connector, no reverse proxy.
- With **Bring your own CA** (BYOCA), the trust anchor stays yours: your root signs the Intune issuing CA, and everything that already trusts your root trusts the new certificates.
- Cloud PKI issues only through **SCEP** profiles to Intune-managed devices. The private key is created on the device and never leaves it.
- Add `{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}` as SAN URI to SCEP profiles for synchronized users – otherwise domain controllers reject the certificate.
- Entra certificate-based authentication needs three decisions: which CAs it trusts (with CRL), how it finds the user in the certificate (username binding), and how strong a certificate sign-in counts (authentication binding).
- Low-affinity binding trusts the name in the certificate – whoever controls a trusted CA controls every account. High affinity ties the account to one specific certificate, at the price of keeping the mapping current.
- Certificate lifetimes are getting shorter. Renewal has to be done by machines: autoenrollment, Intune, ACME.

## 1. Watch your PKI with scripts

A PKI rarely breaks because of an attack. It breaks because a web server certificate requested by hand two years ago expired, or because the root CA's CRL – published twice a year from a machine in a safe – ran out and every certificate below it failed revocation checking at once. Both are visible weeks in advance if somebody looks.

The Toolbox has two scripts for that: one lists certificates in the CA database that expire soon without a successor, the other checks every CRL in the hierarchy – can it be downloaded, is it signed correctly, when does it expire. One runs every morning as a scheduled task (Lab 2.10). `pkiview.msc` gives the same early warning interactively for the whole forest.

Sources: Learn – [Monitor AD CS publication health with Enterprise PKI](https://learn.microsoft.com/windows-server/identity/ad-cs/monitor-ad-cs-health-enterprise-pki) · [Toolbox](https://github.com/happelm/sSEC-CloudPKI/tree/main/Toolbox)

## 2. Connect the domain to Entra ID and Intune

Today the PKI reaches devices that never see a domain controller. For that, the users must exist in Entra ID – **synchronized** from Active Directory with Microsoft Entra Cloud Sync, so that their on-premises SID travels along – and the devices must be Entra joined and enrolled in Intune (Lab 3.1).

**Licensing:** Microsoft Cloud PKI is part of Microsoft 365 E5 and E7 since July 2026. Other plans need the Intune Suite or the Cloud PKI add-on. Check Intune admin center → Tenant administration → **Intune add-ons**.

Sources: Learn – [Tutorial – Integrate a single forest with a single Microsoft Entra tenant](https://learn.microsoft.com/entra/identity/hybrid/cloud-sync/tutorial-single-forest) · [Use Microsoft Intune Suite add-on capabilities](https://learn.microsoft.com/intune/fundamentals/advanced-capabilities)

## 3. Microsoft Cloud PKI

### Why

Before Cloud PKI, an Intune certificate deployment needed an on-premises CA, an NDES server, the Intune Certificate Connector and a way to publish NDES to the internet (typically through an application proxy). Each of these is a server to patch, a certificate to renew and a place where requests fail. Cloud PKI replaces the NDES, connector and proxy part – and, if you want, the CA as well.

![Classic SCEP through application proxy, NDES and connector compared with Cloud PKI](../../Media/ndes-vs-cloud-pki.svg)

### How it works

1. The admin creates the CAs and assigns a **trusted certificate profile** per CA and a **SCEP profile**.
2. The device checks in, receives the profiles and creates a key pair and a certificate request (CSR). The CSR and the SCEP challenge go to the Cloud PKI SCEP service – the SCEP URI from the profile.
3. The SCEP validation service checks the challenge: the request must come from an enrolled, managed device and match the profile. Any mismatch rejects the request.
4. The validated request is signed by the issuing CA, and the certificate is delivered to the device.

### What it offers

| Feature | Detail |
|---|---|
| CA types | Cloud PKI root CA, Cloud PKI issuing CA, BYOCA issuing CA – up to **three** CAs per tenant in total |
| Algorithms | RSA 2048, 3072 or 4096 with SHA-256, SHA-384 or SHA-512 |
| Keys | Azure Managed HSM for licensed CAs (no Azure subscription needed); CAs created during a trial keep software keys |
| Registration authority | One SCEP service per issuing CA |
| CRL | Hosted by Intune per CA, valid **7 days**, republished every 3.5 days and after every revocation |
| AIA | Hosted by Intune per issuing CA |
| Issuance | SCEP only, to Intune-enrolled Windows, macOS, iOS/iPadOS and Android devices |
| Lifecycle | Automatic and manual revocation; certificates removed on retire and wipe |
| Monitoring | Issued, revoked and expired certificates per CA; SCEP profile reports per device and user |

What it doesn't do: PKCS profiles, key archival, issuance to servers or anything that isn't Intune-managed. For those, the on-premises CA stays.

### Two deployment models

| | Cloud PKI root + issuing CA | BYOCA issuing CA |
|---|---|---|
| Trust anchor | A root in the cloud – new to every device, server and RADIUS | **Your** root – already trusted everywhere |
| Signing the issuing CA | Automatic | Your CA signs the CSR |
| Relying parties (Wi-Fi, VPN, web) | Must be given the cloud root | Already trust it |
| CRL and AIA of the issuing CA certificate | Hosted by Microsoft | Defined by **your** CA – must be reachable from where the certificates are validated |

Both models can coexist – for example one root with one issuing CA plus one BYOCA issuing CA, all within the limit of three.

### Creating the CAs

- **Root CA:** validity 5 to 25 years, EKUs, subject attributes, key size and hash. The root must exist before an Intune-anchored issuing CA.
- **Issuing CA:** validity 2 to 10 years and never longer than the root. Its EKUs can only be chosen from the EKUs of the root. *Any Purpose* (`2.5.29.37.0`) is deliberately not available.
- **BYOCA issuing CA:** choose **Bring your own root CA**, set EKUs, subject and key size – the validity comes from the CA that signs the request. Download the CSR, sign it with your CA (on an enterprise CA with the *Subordinate Certification Authority* template; on a standalone root by issuing the pending request), upload the signed certificate and the chain. The status changes to **Active**.

None of these settings can be edited after creation. An EKU you forgot means a new CA.

**Trainer recommendation:** before you sign a BYOCA request, make sure the CRL of the signing CA is published where the devices and relying parties can reach it. The CDP written into the Intune issuing CA certificate is your CA's CDP; you can't change it afterwards.

### Renewing a Cloud PKI CA

A CA can be renewed once it has reached half of its validity. Renewal always creates a **new key pair** and a **staged** CA with its own temporary SCEP URI for testing, available for up to 90 days. Activating it retires the old CA and switches the production SCEP URI to the new one, so existing SCEP profiles keep working. A staged CA that isn't activated becomes inactive after 90 days and is deleted after another 30.

Sources: Learn – [Overview of Microsoft Cloud PKI for Microsoft Intune](https://learn.microsoft.com/intune/cloud-pki/) · [Microsoft Cloud PKI fundamentals](https://learn.microsoft.com/intune/cloud-pki/fundamentals) · [Configure root and issuing CA for Microsoft Cloud PKI](https://learn.microsoft.com/intune/cloud-pki/configure-ca) · [Configure Microsoft Cloud PKI – Bring your own CA](https://learn.microsoft.com/intune/cloud-pki/configure-byoca) · [Renew a certificate authority in Cloud PKI](https://learn.microsoft.com/intune/cloud-pki/renew-ca)

## 4. Delivering certificates with Intune

A device outside the domain gets no trusted roots from Group Policy and no autoenrollment. Intune replaces both:

1. **Trusted certificate profiles** – one per CA certificate in the chain and per platform: your root, any intermediate CAs, and the Intune issuing CA.
2. **SCEP certificate profile** per platform, linked to the root's trusted certificate profile, with the **SCEP URI** copied from the issuing CA's properties. The placeholder `{% raw %}{{CloudPKIFQDN}}{% endraw %}` in that URI stays as it is – Intune resolves it.

Decisions in the SCEP profile:

| Setting | Course choice | Why |
|---|---|---|
| Certificate type | User | CBA signs in a user; a device certificate is the option for Wi-Fi before sign-in |
| Subject alternative name | UPN = `{% raw %}{{UserPrincipalName}}{% endraw %}`, URI = `{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}` | UPN for Entra ID, SID for domain controllers |
| Key storage provider | TPM | Key can't be exported – the basis for multifactor CBA |
| Key usage / EKU | Digital signature, key encipherment / Client Authentication | Key usage and EKU are separate settings |
| Validity | 1 year | Renewal is automatic through the profile |

`{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}` must be in the **URI** attribute. Intune writes it as `tag:microsoft.com,2022-09-14:sid:<SID>` into the SAN – the strong mapping from Day 2. It works for user certificates on Windows, macOS and iOS, and for device certificates only on Microsoft Entra hybrid joined Windows devices. The users must be synchronized from Active Directory.

**Demo – NDES vs. Cloud PKI:** the classic chain (application proxy → NDES → connector → CA) next to Cloud PKI. Which parts break most often in real deployments? Almost always the middle ones.

Sources: Learn – [Create and assign SCEP certificate profiles in Intune](https://learn.microsoft.com/intune/device-configuration/certificates/scep-profiles) · [Configure infrastructure to support SCEP with Intune](https://learn.microsoft.com/intune/fundamentals/certificates/scep-infrastructure)

## 5. Microsoft Entra certificate-based authentication

Entra CBA validates the certificate directly in Entra ID – no AD FS, no federation server – and is included in every Entra ID edition. The user enters the UPN, chooses **Use a certificate or smart card**, and Entra ID validates the chain, checks revocation and finds the user.

### Three decisions

| Setting | Question it answers |
|---|---|
| **Trust store** | Which CAs may issue sign-in certificates, and where is their CRL? Every CA in the chain must be in it. Entra ID checks revocation only where a CRL URL is set |
| **Username binding** | Which certificate field identifies the user, mapped to which user attribute |
| **Authentication binding** | Does a certificate count as single-factor or multifactor – tenant default, or per issuer, policy OID, or both |

The PKI-based trust store (**Public key infrastructure** in the Entra admin center) groups the CAs of one PKI in a container; the older flat list of certificate authorities still works.

### Username binding and affinity

| Certificate field | Maps to | Affinity |
|---|---|---|
| `PrincipalName` (SAN UPN) | `userPrincipalName`, `onPremisesUserPrincipalName`, `certificateUserIds` | Low |
| `RFC822Name` (SAN email) | same | Low |
| `IssuerAndSubject`, `Subject` | `certificateUserIds` | Low |
| `SKI`, `SHA1PublicKey`, `IssuerAndSerialNumber` | `certificateUserIds` | **High** |

By default Entra ID maps the SAN principal name to the UPN – low affinity. Low affinity accepts **any** trusted certificate with the right name. High affinity accepts only a certificate whose key identifier or issuer and serial number is stored in the user's `certificateUserIds`. The tenant default is low; it can be raised tenant-wide or per issuer or policy OID. Setting high affinity tenant-wide without populated `certificateUserIds` locks users out.

If several bindings are configured, CBA is only as strong as the weakest one. High affinity needs a process that updates `certificateUserIds` on every renewal – or, for hybrid users, strong mappings in `altSecurityIdentities` synchronized to Entra ID, so the same mapping serves the domain controller and Entra ID (Lab 3.5).

### Phishing-resistant

A certificate whose key sits in the TPM or on a smart card, unlocked with a PIN, is multifactor – and phishing-resistant, because the key never leaves the hardware. Entra ID can't tell this from the certificate alone: you set it per CA or per certificate policy in the authentication binding. A certificate bound as multifactor satisfies the built-in Conditional Access authentication strength **Phishing-resistant MFA**, together with FIDO2 security keys and Windows Hello for Business.

### Where CBA is used

- **Windows sign-in with a smart card or virtual smart card** on Microsoft Entra joined or hybrid joined devices, directly against Entra ID – no special client configuration. The user receives a primary refresh token; with a multifactor binding, it carries the MFA claim. Users must be on managed authentication (or Staged Rollout), not federated.
- **Mobile devices:** on Android, certificates delivered by Intune can be used for CBA in Microsoft apps and apps using current MSAL libraries. The slide scenario is frontline workers: enrollment with a Temporary Access Pass, a certificate from Cloud PKI, then only a PIN – and a stolen device is simply deleted.

Sources: Learn – [What is Microsoft Entra certificate-based authentication?](https://learn.microsoft.com/entra/identity/authentication/concept-certificate-based-authentication) · [Microsoft Entra certificate-based authentication technical concepts](https://learn.microsoft.com/entra/identity/authentication/concept-certificate-based-authentication-technical-deep-dive) · [Set up Microsoft Entra certificate-based authentication](https://learn.microsoft.com/entra/identity/authentication/how-to-certificate-based-authentication) · [Windows smart card sign-in using Microsoft Entra certificate-based authentication](https://learn.microsoft.com/entra/identity/authentication/concept-certificate-based-authentication-smartcard) · [Microsoft Entra certificate-based authentication on Android devices](https://learn.microsoft.com/entra/identity/authentication/concept-certificate-based-authentication-mobile-android)

## 6. Report on Cloud PKI with Microsoft Graph

On-premises you query the CA database. In the cloud there is no database to open – but every Cloud PKI CA and every certificate it issued is in Microsoft Graph (beta): `deviceManagement/cloudCertificationAuthority` lists the CAs with type, key platform, validity, SCEP URI and CRL URL; the leaf certificates of each CA hang below it. The Toolbox script turns this into one table – active, revoked, expired, and certificates that should have been renewed and weren't (Lab 3.6). Read access needs `DeviceManagementConfiguration.Read.All`.

Sources: [Toolbox – Get-CloudPkiCertificateReport](https://github.com/happelm/sSEC-CloudPKI/tree/main/Toolbox/Cloud)

## 7. What's changing

- **Shorter lifetimes:** the CA/Browser Forum decided in April 2025 to shorten the maximum lifetime of public TLS certificates to 200 days from March 15, 2026, 100 days from March 15, 2027 and 47 days from March 15, 2029. Internal certificates aren't bound by these rules, but renewal by hand doesn't scale to them.
- **ACME** (RFC 8555) is the protocol public CAs use for automatic issuance and renewal. Community projects add an ACME front end to AD CS, so internal web servers and appliances can renew the same way (Lab 2.11, optional).
- **Revocation in the public web PKI** is moving from OCSP back to CRLs plus short lifetimes.
- **Post-quantum:** ML-DSA is available in AD CS (Day 2). Inventory your certificates and keys, prefer automation and CNG, and plan for crypto agility.
- **Fewer smart cards:** Windows Hello for Business, FIDO2 security keys and passkeys cover many former smart card scenarios. Certificates remain where devices authenticate (Wi-Fi, VPN, 802.1X), for S/MIME, and where regulation requires them.

Sources: CA/Browser Forum ballot SC-081 (April 2025) · RFC 8555 · [ACME-Server-ADCS](https://glatzert.github.io/ACME-Server-ADCS/) (community) · [win-acme](https://www.win-acme.com/) (community)

## Labs of the day

- [Lab 2.10 – Watch your PKI with scripts](../Labs/LAB_02_10_watch-your-pki-with-scripts.html)
- [Lab 3.1 – Connect the domain to Entra ID and Intune](../Labs/LAB_03_01_connect-the-domain-to-entra-id-and-intune.html)
- [Lab 3.2 – Cloud PKI issuing CA under your root (BYOCA)](../Labs/LAB_03_02_cloud-pki-issuing-ca-under-your-root.html)
- [Lab 3.3 – Trusted certificate and SCEP profiles](../Labs/LAB_03_03_trusted-certificate-and-scep-profiles.html)
- [Lab 3.4 – Entra certificate-based authentication](../Labs/LAB_03_04_entra-certificate-based-authentication.html)
- [Lab 3.5 – Make CBA phishing-resistant](../Labs/LAB_03_05_make-cba-phishing-resistant.html)
- [Lab 3.6 – Report on Cloud PKI with Graph](../Labs/LAB_03_06_report-on-cloud-pki-with-graph.html)
- [Lab 2.11 – Automate web server certificates with ACME](../Labs/LAB_02_11_automate-web-server-certificates-with-acme.html) (optional)

After the course: delete the BYOCA issuing CA if the tenant is reused – it counts towards the three CAs per tenant.

Previous: [Day 2 notes](DAY_02_notes.html)
