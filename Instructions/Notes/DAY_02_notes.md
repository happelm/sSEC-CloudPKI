---
title: 'Day 2 notes – Certificate lifecycle and security'
---

# Day 2 notes – Certificate lifecycle and security

> Summary of what was covered on Day 2, with sources – not a transcript. Recommendations marked "trainer recommendation" are field experience, not Microsoft documentation. Sources without a link are non-Microsoft references named on the slides.

## Key takeaways

- A certificate template is an access decision: **who** may request **which** certificate with **what** content. Almost every AD CS attack path is a template or CA setting that allows one of these three too much.
- Duplicate templates with the highest compatibility all your CAs and clients support, build the subject from Active Directory, and grant Enroll and Autoenroll to groups – never to *Authenticated Users* or *Domain Users* by default.
- Autoenrollment runs at sign-in, at Group Policy refresh and every eight hours. It enrolls, renews and replaces superseded certificates without anybody touching them.
- Revoking a certificate changes nothing on a client until the client downloads a newer CRL – and it keeps the cached one until that one expires. OCSP answers faster, but only as fresh as the CRL behind it.
- A lost encryption key is data loss; key archival is the insurance, and the Key Recovery Agent is a new Tier 0 role.
- The CA is Tier 0. ESC1 (requester-supplied subject) and ESC8 (NTLM relay to web enrollment) take over a domain without a password and without MFA, and both are fixed with configuration, not with a project.
- Since February 2025, domain controllers accept certificate logon only with **strong mapping** – the SID extension or a strong explicit mapping.

## 1. Certificate templates

Templates live in the configuration partition of Active Directory. They define the format and content of a certificate, who may enroll, and how (manual or autoenrollment). An enterprise CA issues only templates that are published on it.

| Version | Comes from | Notes |
|---|---|---|
| 1 | Default templates such as *User*, *Web Server*, *Domain Controller* | Can't be edited; legacy. With *Supply in the request*: ESC15 |
| 2 | Duplicate with compatibility Windows Server 2003 | Fully customizable, autoenrollment, key archival |
| 3 | Compatibility Windows Server 2008 | CNG key storage providers |
| 4 | Compatibility Windows Server 2012 and later | Renewal with the same key, TPM-based key storage providers |

When you duplicate, choose the highest compatibility that all your CAs and certificate recipients support. The newest values the console offers are **Windows Server 2016** for the CA and **Windows 10 / Windows Server 2016** for the recipient – there is no Windows Server 2025 value.

Settings that matter:

- **General:** validity and renewal period. *Publish certificate in Active Directory* writes it to the user's `userCertificate` attribute (needed for S/MIME lookups).
- **Request Handling:** purpose (signature, encryption or both), *Allow private key to be exported*, *Archive subject's encryption private key*.
- **Subject Name:** *Build from this Active Directory information* for everything that authenticates a user or computer. *Supply in the request* only for web servers – never together with a client authentication EKU and broad enrollment rights (ESC1). If *E-mail name* is selected, the user needs a mail attribute in AD, otherwise the request fails.
- **Server (v3 and later):** *Do not store certificates and requests in the CA database* and *Do not include revocation information* – for very short-lived, high-volume certificates only.
- **Security:** *Read* plus *Enroll* for manual enrollment, *Read* plus *Enroll* plus *Autoenroll* for autoenrollment – granted to the group that needs the certificate.

Sources: Learn – [Manage AD CS certificate templates on an enterprise CA](https://learn.microsoft.com/windows-server/identity/ad-cs/manage-certificate-templates)

## 2. Enrollment

### Ways to get a certificate

| Method | Use |
|---|---|
| Certificates console (`certmgr.msc`, `certlm.msc`) | Manual enrollment, custom requests, enroll on behalf of another user |
| Autoenrollment (Group Policy) | Users and computers in the domain – the default for everything that renews |
| `certreq.exe` | Scripted and offline requests from an `.inf` file: `-new`, `-submit`, `-retrieve`, `-accept` |
| `Get-Certificate` (PowerShell) | Scripted enrollment against an enrollment policy server |
| Certificate Enrollment Policy and Enrollment Web Services (CEP/CES) | Clients without direct access to the CA or a DC – other forests, the internet |
| Web enrollment (`/certsrv`) | Legacy: no v3 or v4 templates and no CNG; and a relay target for ESC8 |
| SCEP, ACME | Mobile devices, network equipment, automated server certificates |
| Intune with Microsoft Cloud PKI | Cloud-managed devices – Day 3 |

A **custom request** creates a PKCS #10 or CMC request file in Base64 or binary – useful when the requester and the CA can't talk to each other. **Enroll on behalf of** requires an enrollment agent certificate; the agent signs a request for another user (ESC3 if that template is open to everybody).

### Autoenrollment

The old *Automatic Certificate Request Settings* only distribute version 1 computer templates and are kept for compatibility. Autoenrollment needs version 2 or higher templates and the Group Policy *Certificate Services Client – Auto-Enrollment* in the computer and the user part. It enrolls, renews, replaces superseded certificates and removes revoked ones.

The client runs autoenrollment at sign-in or startup, at Group Policy refresh, and every eight hours. Renewal starts when the certificate has completed 80% of its validity **and** is inside the renewal period – so keep the renewal period below 20% of the validity. `certutil -pulse` triggers autoenrollment immediately.

**Credential roaming** solves what autoenrollment creates: each machine gets its own key pair, so a mail encrypted for User1's key on CL1 can't be opened on CL2. Credential roaming stores the user's keys and certificates in Active Directory and brings the same key to every domain-joined machine (Lab 2.3).

Sources: Learn – [Approval required for certificate renewals when certificate autoenrollment configured](https://learn.microsoft.com/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/approval-required-certificate-renewals-autoenrollment) · [Configure auto-enrollment of certificates for Network Policy Server](https://learn.microsoft.com/windows-server/networking/core-network-guide/cncg/server-certs/configure-server-certificate-auto-enrollment)

### Web server certificates

Three variants, different trust and risk: a **self-signed** certificate (trusted by nobody unless you distribute it), a certificate for the **FQDN** from your CA, and a certificate for **several names** (SAN) or a **wildcard** for a whole domain. A wildcard is convenient – and a stolen wildcard key impersonates every host in the domain. The IIS dialog *Create Domain Certificate* uses the default *Web Server* template; when that isn't published, request through `certlm.msc` or `certreq` with an `.inf` file (Lab 2.2).

## 3. Certificate stores and private keys

| Store | Contains |
|---|---|
| Personal | Certificates with a private key that belong to this user or computer |
| Trusted Root Certification Authorities | Trust anchors |
| Intermediate Certification Authorities | CA certificates for chain building, including those downloaded through AIA |
| Enterprise Trust | Certificate trust lists |
| Trusted People / Other People | Explicitly trusted end-entity certificates; certificates of Outlook contacts |
| Untrusted Certificates | Explicitly distrusted certificates |

By default, Windows software providers protect private keys with **DPAPI**, ultimately with the user's credentials. Stronger: a hardware-backed key storage provider – the **Microsoft Platform Crypto Provider** (TPM 2.0) makes keys non-exportable and protects the PIN against guessing; smart cards, virtual smart cards and HSM providers do the same for their keys. Templates can require such a provider.

## 4. Revocation

A **CRL** is a signed list of the serial numbers a CA has revoked, with date and reason. Clients download it from the CDP (HTTP, LDAP or FILE), **cache it until it expires**, and only then look for a new one – no matter whether the CA has published a newer one in the meantime. CRLs grow over time and must be republished before they expire, from a location that is always available.

A **delta CRL** contains only the revocations since the last base CRL. It is small and can be published often (every 3 hours on SubCA), shortening the window in which a revoked certificate is still accepted.

| Value | Meaning |
|---|---|
| This update | When the CRL was published |
| Next update | When it expires – clients cache it until then |
| Overlap | Publish the next CRL before *Next update*, so clients never hold an expired one |

### OCSP

The Online Certificate Status Protocol answers one question – *is serial number X revoked?* – with a small signed response, instead of the whole CRL. The traffic per request stays constant, but the number of requests to the responder grows with every validation. The Microsoft **Online Responder** is an AD CS role service; it reads the CA's CRLs, so it is only as current as the CRL it was given. The CA must allow the responder to enroll for the *OCSP Response Signing* template, and the OCSP URL goes into the AIA extension of new certificates (Lab 2.5).

| Environment | Recommended distribution points |
|---|---|
| Domain members only | LDAP, HTTP, OCSP |
| Non-domain clients, other operating systems | Highly available HTTP, OCSP |
| Certificates validated from the internet | Highly available HTTP reachable from outside, OCSP |

**Edge and private roots:** Edge doesn't check revocation for certificates that chain to a locally installed root unless the policy `RequireOnlineRevocationChecksForLocalAnchors` is set – by design (Lab 2.4).

### Key archival and recovery

When a template has *Archive subject's encryption private key*, the client sends the private key to the CA, encrypted for the CA's exchange certificate, and the CA stores it encrypted for one or more **Key Recovery Agents** (KRA). Recovery is a two-step process: a CA manager extracts the encrypted blob (`certutil -getkey`), a KRA decrypts it into a PFX (`certutil -recoverkey`). Whoever holds a KRA certificate can read every archived key – treat it like a domain admin account (Lab 2.6).

Sources: Learn – [Secure, delegate, and audit certification authority administration](https://learn.microsoft.com/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority)

## 5. Virtual smart cards and Windows Hello for Business

A **virtual smart card** uses the TPM: keys are generated inside it, can't be exported, and the TPM's anti-hammering protects the PIN. Windows and applications see it as a smart card that is always inserted. A smart card logon to the domain needs a user certificate with the *Smart Card Logon* EKU, a domain controller certificate with *KDC Authentication*, and the issuing CA in **NTAuth** (Lab 2.7).

Microsoft now recommends Windows Hello for Business or FIDO2 security keys instead of virtual smart cards for new deployments. Virtual smart cards remain a bridge for applications that only accept a smart card.

**Windows Hello for Business** replaces the password with a key pair, ideally in the TPM, unlocked by a PIN or biometrics. Trust types: **cloud Kerberos trust** (Microsoft's recommended model for hybrid – no PKI needed for it), **key trust** (needs domain controller certificates) and **certificate trust** (issues user certificates through AD CS, requires AD FS). Together with FIDO2 security keys and passkeys it covers many former smart card scenarios; certificates remain where devices authenticate (Wi-Fi, VPN, 802.1X), for S/MIME and where regulation requires them.

Sources: Learn – [Virtual Smart Card Overview](https://learn.microsoft.com/windows/security/identity-protection/virtual-smart-cards/virtual-smart-card-overview) · [Smart Card Technical Reference](https://learn.microsoft.com/windows/security/identity-protection/smart-cards/smart-card-windows-smart-card-technical-reference) · [Plan a Windows Hello for Business deployment](https://learn.microsoft.com/windows/security/identity-protection/hello-for-business/deploy/)

## 6. AD CS attack paths and hardening

### Why AD CS is a prime target

A certificate that authenticates as a domain admin is worth as much as the password – and stays valid after the password changes, until the certificate expires. Whoever controls an issuing CA controls the identities of the forest: the CA is a **Tier 0** asset. Most attack paths are misconfigurations, not software bugs, so patching alone doesn't close them. SpecterOps catalogued them in *Certified Pre-Owned* (2021) as ESC1 onwards; the list has grown since. The tools are public and reliable – Certipy, Certify, PSPKIAudit, Locksmith – and ransomware operators use these paths for privilege escalation and persistence (MITRE ATT&CK T1649).

### The paths in one table

| | What is wrong | Defence |
|---|---|---|
| ESC1 | Template: requester supplies the subject + client authentication EKU + broad enrollment rights | Subject from AD, or CA manager approval |
| ESC2 | *Any Purpose* EKU or no EKU | A specific, minimal EKU on every template |
| ESC3 | Enrollment agent template open to everybody | Restrict agents and the templates they may request |
| ESC4 | Write permissions on a template object | Only PKI admins write; monitor template changes |
| ESC5 | Weak ACLs on the CA host, CA objects in AD, or NTAuth | Tier 0 administration; review ACLs |
| ESC6 | CA flag `EDITF_ATTRIBUTESUBJECTALTNAME2` – every template accepts a SAN | Remove the flag, restart `certsvc` |
| ESC7 | *Manage CA* or *Manage Certificates* held by untrusted accounts | Grant only to PKI admins |
| ESC8 | NTLM relay of coerced authentication (PetitPotam) to HTTP web enrollment | Remove web enrollment, or HTTPS with Extended Protection and no NTLM |
| ESC9, ESC10, ESC14 | Weak certificate mapping | Strong mapping (next section) |
| ESC11 | RPC enrollment without enforced encryption | Enforce encryption on the RPC interface |
| ESC13 | Issuance policy OID linked to a privileged group | Review OID-to-group links |
| ESC15 | Version 1 template with requester-supplied subject (CVE-2024-49019) | No v1 templates; November 2024 update |

ESC1 and ESC8 dominate in practice: neither needs special preconditions, and each ends in a domain takeover.

### Hardening priorities

| Action | Closes | Effort |
|---|---|---|
| Remove web enrollment, or enforce HTTPS + Extended Protection | ESC8, ESC11 | Low |
| Remove *Supply in the request* from authentication templates | ESC1, ESC2 | Low |
| Remove `EDITF_ATTRIBUTESUBJECTALTNAME2` | ESC6 | Very low |
| Harden template ACLs and CA roles | ESC4, ESC5, ESC7 | Medium |
| Strong mapping on all domain controllers | ESC9, ESC10, ESC14 | Medium |
| Retire v1 templates, install the November 2024 update | ESC15 | Medium |

Beyond that: remove *Enroll* from *Domain Users* and *Domain Computers*, publish only templates that are used, manager approval for authentication templates that need a custom subject, the CA key in an HSM, separate administration for CA and enrollment servers, TPM key attestation for device certificates, and a machine account quota of 0 where possible.

**Trainer recommendation:** run the audit as a routine – one half-day per issuing CA with Locksmith or Certipy, `certutil` and PSPKI – and finish with an action list with severity, owner and due date (Lab 2.8).

### Audit and detect

AD CS auditing needs two switches: the CA's audit filter (`certutil -setreg CA\AuditFilter 127`, then restart `certsvc`) **and** the advanced audit policy *Object Access → Audit Certification Services* (Success and Failure). Neither alone produces the events.

| Event | Meaning |
|---|---|
| 4886 | Certificate request received |
| 4887 | Request approved, certificate issued |
| 4888 | Request denied |
| 4889 | Request set to pending |
| 4870 | Certificate revoked |
| 4882, 4885, 4890, 4892 | Security permissions, audit filter, certificate manager settings or a CA property changed |

Microsoft has enriched 4886 to 4889 with more detail about the requester and the request (slides *Post-Quantum Cryptography in AD CS*). Alerts worth building: a subject in the request that doesn't match the requester, an unexpected authentication service (NTLM where you expect Kerberos), unusual requests for authentication templates, template and ACL changes. On the domain controllers, watch certificate logons and the Kdcsvc mapping events (next section). Revocation alone doesn't end an attack – a ticket-granting ticket obtained with the certificate stays valid; after a CA compromise, the CA key must be replaced.

Sources: Learn – [Secure, delegate, and audit certification authority administration](https://learn.microsoft.com/windows-server/identity/ad-cs/secure-delegate-audit-certification-authority) · [Appendix L: Events to monitor](https://learn.microsoft.com/windows-server/identity/ad-ds/plan/appendix-l--events-to-monitor) · [Security assessment: Edit vulnerable Certificate Authority setting (ESC6)](https://learn.microsoft.com/defender-for-identity/security-assessment-edit-vulnerable-ca-setting) · SpecterOps *Certified Pre-Owned* (2021)

## 7. Strong certificate mapping

Until 2022, a domain controller mapped a certificate to an account by UPN or DNS name. If an attacker obtained a certificate with somebody else's name – or renamed an account – the DC accepted it (CVE-2022-26923, "Certifried"). Since the May 2022 update (KB5014754), an enterprise CA writes the requester's SID into every certificate built from Active Directory, in the extension `1.3.6.1.4.1.311.25.2`.

| Mapping | Strong? |
|---|---|
| SID extension in the certificate | Strong |
| `altSecurityIdentities`: `X509IssuerSerialNumber` (recommended), `X509SKI`, `X509SHA1PublicKey` | Strong |
| `altSecurityIdentities`: `X509IssuerSubject`, `X509SubjectOnly`, `X509RFC822` | Weak |
| UPN or DNS name alone | Weak |

Timeline: domain controllers moved to **Full Enforcement** with the February 11, 2025 update. Until the September 9, 2025 update, the registry value `StrongCertificateBindingEnforcement` could still switch back to Compatibility mode; after that update the value is no longer supported. Kdcsvc events in the System log show mapping problems: **39** – no strong mapping and no SID extension, **40** – weakly mapped certificate older than the account, **41** – the SID in the certificate doesn't match the user.

For certificates a CA can't stamp with the SID – a non-Microsoft CA, an offline request – map them explicitly in `altSecurityIdentities` with issuer and serial number (Lab 2.9). Intune adds the SID to SCEP certificates with `{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}` – Day 3.

Sources: [KB5014754: Certificate-based authentication changes on Windows domain controllers](https://support.microsoft.com/topic/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers-ad2c23b0-15d8-4340-a468-4d4f3b188f16)

## 8. Post-quantum cryptography in AD CS

AD CS supports **ML-DSA** (FIPS 204) for signatures, in all three parameter sets (ML-DSA-44, -65 and -87) and in pure mode. A CA can sign its CA certificates, issued certificates and CRLs with ML-DSA – root, subordinate, enterprise and standalone. Templates can issue ML-DSA certificates for code signing, TLS and user or computer authentication, and the Online Responder can sign OCSP responses with ML-DSA. ML-DSA is signature-only: no encryption, no key exchange.

| Requirement | Minimum |
|---|---|
| CA servers | Windows Server 2025 with the 2026-05 security update (KB5087539) |
| Clients | Windows 11 24H2 or 25H2 with the 2025-10 non-security update (KB5067036) |

Existing CAs can't be migrated in place – an ML-DSA hierarchy is built new, in parallel to the RSA hierarchy. Enrollment works through the Certificates console and `certreq.exe`, not through NDES. Keys and signatures are much larger than RSA or ECC (an ML-DSA-65 signature is 3,309 bytes), so plan for bandwidth and storage.

Microsoft's own roadmap names composite certificates (a classical and a post-quantum signature in one certificate) and ML-KEM as the next phase. What you can do now: move templates and applications from legacy CSPs to CNG, keep Windows and Windows Server current, use TLS 1.3, inventory where certificates and keys are used, and test ML-DSA in a lab hierarchy – being able to change algorithms without rebuilding everything is called *crypto agility*.

Sources: Learn – [What is ML-DSA support in AD CS?](https://learn.microsoft.com/windows-server/identity/ad-cs/ml-dsa-overview) · [Post-Quantum Cryptography in AD CS overview](https://learn.microsoft.com/windows-server/identity/ad-cs/post-quantum-cryptography-overview) · [Configure a certification authority to use ML-DSA](https://learn.microsoft.com/windows-server/identity/ad-cs/configure-ml-dsa-certification-authority)

## Labs of the day

- [Lab 2.1 – Certificate templates done right](../Labs/LAB_02_01_certificate-templates-done-right.html)
- [Lab 2.2 – Web server certificates: self-signed, SAN, wildcard](../Labs/LAB_02_02_web-server-certificates.html)
- [Lab 2.3 – Enrollment, autoenrollment and credential roaming](../Labs/LAB_02_03_enrollment-autoenrollment-and-credential-roaming.html)
- [Lab 2.4 – Revocation and CRLs](../Labs/LAB_02_04_revocation-and-crls.html)
- [Lab 2.5 – OCSP](../Labs/LAB_02_05_ocsp.html)
- [Lab 2.6 – Key archival and recovery](../Labs/LAB_02_06_key-archival-and-recovery.html)
- [Lab 2.7 – Virtual smart card logon](../Labs/LAB_02_07_virtual-smart-card-logon.html)
- [Lab 2.8 – Audit and harden your PKI](../Labs/LAB_02_08_audit-and-harden-your-pki.html)
- [Lab 2.9 – Strong certificate mapping](../Labs/LAB_02_09_strong-certificate-mapping.html)

Previous: [Day 1 notes](DAY_01_notes.html) · Next: [Day 3 notes](DAY_03_notes.html)
