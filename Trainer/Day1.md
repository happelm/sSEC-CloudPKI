---
title: 'Trainer – Day 1'
---

# Day 1 – Cryptography and the CA hierarchy

[Trainer playbook](Playbook.html) · [Day 2 →](Day2.html)

**Flow:** history of cryptography (Caesar, substitution, Vigenère, Enigma) → symmetric vs. asymmetric → hash functions → digital signatures → X.509 and OIDs → hierarchy design → Lab 0.1 → Lab 1.1 → Lab 1.2 → Lab 1.3 → (Lab 2.1 if time).

The morning is theory; the labs start after lunch. Start the VMs (Lab 0.1) before the lunch break so they are up.

## Demos

### Demo 1 – A signature by hand

1. On any machine: `"Hello" | Out-File a.txt`, then `certutil -hashfile a.txt SHA256`. Change one character, hash again – a completely different value.
2. Sign with a self-signed certificate (`New-SelfSignedCertificate -Type CodeSigningCert`) and `Set-AuthenticodeSignature` on a small script; change one character and show `Get-AuthenticodeSignature` → *HashMismatch*.

**Message:** a signature is a hash encrypted with the private key – change anything, the hash doesn't match.

### Demo 2 – Read a public certificate chain

1. Open any public website in Edge → padlock → certificate → *Details*: Subject Alternative Name, EKU, CDP, AIA, *Authority Key Identifier*.
2. Compare the AKI with the SKI of the intermediate.

**Message:** the same fields the participants will configure this afternoon.

## Known issues

- **CAPolicy.inf** saved as `CAPolicy.inf.txt` by Notepad – the setup silently ignores it. Show *file name extensions* before Lab 1.1.
- **CDP/AIA typed by hand** instead of taken from the drop-down variables – the URL in the certificate is wrong. The only fix is a new SubCA certificate (Lab 1.2, *Troubleshooting*).
- **Delta CRL error in pkiview:** `allowDoubleEscaping` for `CertEnroll` (Lab 1.2, step 13) – the `+` in `SubCA+.crl`.
- **Root not trusted on SUBCA right after `-dspublish`:** Group Policy hasn't run yet – `gpupdate /force`.
- **`certutil -verify -urlfetch` still fails after a fix:** cached failure – `certutil -urlcache * delete`.

[Trainer playbook](Playbook.html) · [Day 2 →](Day2.html)
