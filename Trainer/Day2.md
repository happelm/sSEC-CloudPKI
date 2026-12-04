---
title: 'Trainer – Day 2'
---

# Day 2 – Certificate lifecycle and security

[← Day 1](Day1.html) · [Trainer playbook](Playbook.html) · [Day 3 →](Day3.html)

**Flow:** templates (2.1) → web server certificates (2.2) → enrollment, autoenrollment, credential roaming (2.3) → revocation (2.4) → OCSP (2.5) → key archival (2.6) → virtual smart card (2.7) → AD CS attack paths (slides, Demo 1) → audit and harden (2.8) → strong mapping (2.9).

The security block in the afternoon is the part participants talk about afterwards. If time is short, shorten 2.5 and 2.6, not 2.8.

## Demos

### Demo 1 – ESC1 and ESC8 from the attacker's side

Trainer only, in the isolated course environment, after the slides *AD CS attack paths*. Follow `sSEC-CloudPKI ESC-Ergaenzungsblatt.docx` in the course folder: misconfiguration → attack → detection → fix. Reset everything afterwards and let the participants find the same misconfiguration with Locksmith in Lab 2.8, Part B.

**Message:** one checkbox in a template, and an ordinary user becomes domain admin – without a password and without MFA. That's why the CA is Tier 0.

### Demo 2 – Post-quantum cryptography in AD CS

Slides *Post-Quantum Cryptography in AD CS*. No lab – the point is crypto agility: knowing where RSA and SHA are configured (CAPolicy.inf, templates, CSP) so they can be changed.

## Known issues

- **Templates not visible in the enrollment wizard:** missing *Read* in addition to *Enroll*, or the template isn't published on the CA (2.1). *Show all templates* tells why.
- **Edge doesn't show the revoked certificate** without `RequireOnlineRevocationChecksForLocalAnchors` – by design (2.4). Close **all** Edge processes after setting the policy.
- **`certutil -urlfetch -verify` still says *passed* after revocation:** cached CRL – clear it as in 2.4, step 9. The Word lab guide's "run it twice" worked for the same reason.
- **OCSP status *Bad signing certificate*:** SUBCA$ lacks *Enroll* on *OCSP Response Signing* (2.5).
- **pkiview error on the CA Exchange certificate** after adding OCSP: revoke the CA Exchange certificate, restart the service (2.5, step 6).
- **Virtual smart card:** needs a vTPM in the VM; sign in at the console, not through RDP (2.7). A DC certificate from the second CA *SmartPKI* breaks the logon – check the issuer.
- **Locksmith needs the PowerShell Gallery** (2.8). Without internet, copy the module from the trainer machine.
- **Lab 2.9 is partly untested:** the PowerShell for the issuer-and-serial mapping string and the Kdcsvc events. Verify in the first run.

[← Day 1](Day1.html) · [Trainer playbook](Playbook.html) · [Day 3 →](Day3.html)
