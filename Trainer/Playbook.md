---
title: 'Trainer playbook'
---

# sSEC-CloudPKI trainer playbook

How this course is run: the flow of each day, the demos, and what has cost time before. Participants may read this too – knowing the traps is part of the skill.

> Before every run: run every lab marked *draft* once in the course environment, check the Cloud PKI and Entra CBA documentation for changes, and update the Word-era notes below as labs are tested.

## The course in one picture

| Day | Agenda | Labs | Core message |
|---|---|---|---|
| [Day 1](Day1.html) | Cryptography and PKI fundamentals | 0.1, 1.1–1.3 (+ 2.1 if time) | Trust is a chain you can read – key identifiers, signatures, CDP and AIA |
| [Day 2](Day2.html) | Building and operating an on-prem PKI | 2.1–2.9 | A PKI is Tier 0: every template is an access decision, every CRL a dependency |
| [Day 3](Day3.html) | Certificate distribution and cloud integration | 2.10, 3.1–3.6 (2.11 optional) | Same root, new issuing CA: Intune delivers, Entra ID verifies |

## Timing

Day 2 is the heavy day: 2.1–2.9 add up to about six hours of lab time. Options when the group is slow:

- Do 2.1 at the end of Day 1 – it needs only the running SubCA.
- Show 2.5 (OCSP) as a demo; the concept matters more than the clicks.
- Move 2.9 (strong mapping) to the start of Day 3 – it leads directly into the SCEP profile with `{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}` in 3.3.
- 2.10 (scripts) fits on Day 3 morning while Cloud Sync synchronizes (3.1).
- 2.11 (ACME) is optional; show it if the group runs Linux or appliances.

## What changed against the Word lab guide (version 2.0, May 2024)

| Area | Change | Why |
|---|---|---|
| Format | GitHub Pages, English, text instead of screenshots | Easier to keep current; Cloud steps link to Microsoft Learn |
| Machines | Windows Server 2025 / Windows 11 (same image as MDDMI) | – |
| Key sizes | SubCA RSA 4096 (was 2048) | Matches root and Cloud PKI CA |
| Templates | All duplicates, compatibility Windows Server 2016 / Windows 10 (version 4); default *Computer* and *Webserver* no longer published; *Web Server v4* duplicate | ESC15 on version 1 templates; KSP support |
| Enrollment rights | Groups instead of *Authenticated Users* | Least privilege, ESC1 |
| Web server | Domain certificate requested with `certlm.msc` (the IIS *Create Domain Certificate* uses the default *WebServer* template); wildcard with `certreq` | Default template no longer published |
| Revocation | Edge policy explained first, IE removed | IE is gone; Edge doesn't check private roots without the policy |
| Credential roaming | Kept, with S/MIME as the reason | The on-premises answer to one encryption key on several domain machines |
| Smart card | DC certificate from *Kerberos Authentication v4* instead of *Domain Controller* (v1) | KDC Authentication EKU, v4 |
| New | 1.3 Read a certificate, 2.8 Audit and harden (Locksmith, ESC1 shown defensively, ESC8 fixed), 2.9 Strong mapping, 2.10 Scripts, 2.11 ACME, 3.5 Phishing-resistant CBA and affinity, 3.6 Graph report | Topics of the updated slides now have labs |
| SCEP profile | `{% raw %}{{OnPremisesSecurityIdentifier}}{% endraw %}` as SAN URI; key usage and EKU separated; TPM KSP | KB5014754 enforcement 2025 |
| Licensing | Cloud PKI included in Microsoft 365 E5 since July 2026 | Was Intune Suite |

## Material outside the repo

- **ESC1/ESC8 attack demo:** `sSEC-CloudPKI ESC-Ergaenzungsblatt.docx` in the course folder – trainer demo in the isolated course environment only, with the fix afterwards. The repo covers the defender's side (Lab 2.8).
- **Slides:** `sSEC-CloudPKI.pptx`, `ADCS-ESC1-ESC15-Attack-Paths.pptx`, `PKI-PQC-ADCS-Session.pptx`.
- **Historical cryptography:** *Die geheime Nachricht* (PDF) and the c't article on RSA for Day 1.
