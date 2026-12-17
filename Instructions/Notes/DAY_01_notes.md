---
title: 'Day 1 notes – Cryptography and the CA hierarchy'
---

# Day 1 notes – Cryptography and the CA hierarchy

> Summary of what was covered on Day 1, with sources – not a transcript. Recommendations marked "trainer recommendation" are field experience, not Microsoft documentation. Sources without a link are non-Microsoft references named on the slides.

## Key takeaways

- Cryptography serves four goals: confidentiality, integrity, non-repudiation and authentication. A PKI uses all four, but most of its daily work is authentication and integrity.
- Symmetric encryption is fast and handles the data; asymmetric encryption solves the key distribution problem and makes signatures possible. Real protocols such as TLS combine both.
- A digital signature is a hash of the data, encrypted with the private key. Change one bit and the hash no longer matches.
- A certificate binds a public key to a name, signed by a CA. Everything a client needs to validate it – who issued it, where to get the issuer's certificate (AIA), where to check revocation (CDP), what it may be used for (EKU) – is written into the certificate itself.
- Two tiers are enough for almost every organization: an offline root that only signs CAs, and an enterprise issuing CA that works every day.
- Every URL you configure on a CA ends up in every certificate it issues. Plan CDP and AIA before you install the first CA – fixing them later means reissuing certificates.
- Quantum computers will break RSA and ECC, not AES and SHA-2. Long-lived trust anchors such as a root CA with 25 years of validity are exactly what "harvest now, decrypt later" and forged signatures aim at.

## 1. Crypto basics

Cryptography transforms data so that only the intended recipient can read it. Classical methods use two operations: **transposition** changes the position of characters without changing them (the Spartan scytale), **substitution** changes the characters but keeps their position (Atbash, Caesar). Steganography hides that a message exists at all – it isn't cryptography in the strict sense.

The terms you will meet all week:

| Term | Meaning |
|---|---|
| Plaintext / ciphertext | The readable message / the message after encryption |
| Algorithm | How plaintext becomes ciphertext and back |
| Key | The value that controls the algorithm – the algorithm is public, the key is secret |
| Initialization vector, salt | Random values that prevent identical plaintext from producing identical ciphertext |
| Cryptosystem | Algorithm plus keys plus the key management around them |

### Why the classical ciphers failed

- **Caesar** shifts every letter by three: `MICROSOFT` becomes `PLFURVRIW`. With 26 possible keys, trying all of them takes minutes by hand.
- A **monoalphabetic substitution** maps every letter to a random other letter: 26! ≈ 4 × 10²⁶ keys, far too many to try. It still falls quickly, because languages aren't random – in English, E and T are much more frequent than Q or Z, and frequency tables reveal the mapping.
- **Vigenère** (described by Bellaso in 1553) uses a keyword to switch between several Caesar alphabets. The same plaintext letter becomes different ciphertext letters, which hides the frequencies – until the key length is found.
- **Enigma** implemented a polyalphabetic substitution with rotors (26³ = 17,576 rotor positions with three rotors) plus code books for the daily keys.

The lesson for a PKI: the security must sit in the key, not in the secrecy of the method, and the key space must be too large to search.

Sources: Course material *Die geheime Nachricht – historische Kryptographie* (PDF, course folder) · c't article on RSA (course folder)

## 2. Symmetric and asymmetric encryption, hash functions

### Symmetric

One key encrypts and decrypts. It is fast and suitable for large amounts of data: BitLocker, EFS, the record layer of TLS 1.3. Current algorithms are AES-GCM, AES-XTS and ChaCha20-Poly1305 (authenticated encryption, which detects tampering as well). DES, 3DES and RC4 are legacy.

The problem is distribution: sender and receiver both need the same key, and it must reach them without anybody else seeing it. Block ciphers encrypt one block at a time with the same key; stream ciphers encrypt bit by bit or byte by byte with a constantly changing key stream.

### Asymmetric

A key pair: what the **public** key encrypts, only the **private** key decrypts – and what the private key signs, everybody can verify with the public key. That gives three uses: encryption, digital signatures and key exchange (agreeing on a symmetric session key). Asymmetric operations are slow, so protocols use them only to authenticate and to agree on a symmetric key.

| Category | Current | Do not use |
|---|---|---|
| Symmetric | AES-256-GCM, ChaCha20-Poly1305 | DES, 3DES, RC4 |
| Asymmetric | RSA ≥ 3072 bit, ECDSA P-256/P-384, Ed25519 | RSA < 2048 bit |
| Hash | SHA-256, SHA-384, SHA-3 | MD5, SHA-1 |

This course uses RSA 4096 for the CAs – the same key size you can choose for a Cloud PKI CA on Day 3.

### Hash functions

A hash function turns any amount of data into a fixed-length value. It must be infeasible to find data for a given hash or two inputs with the same hash (a collision). MD5 is broken; SHA-1 has had practical collisions since 2017, and NIST plans to retire it by 2030. SHA-2 (SHA-256, SHA-384, SHA-512) is today's default in PKI; SHA-3 is the standardized alternative. Passwords need a key derivation function (Argon2id, scrypt, PBKDF2), not a plain hash.

### Post-quantum cryptography

A sufficiently large quantum computer breaks RSA and ECC (Shor's algorithm). Symmetric keys and hashes only lose about half their strength (Grover's algorithm) – AES-256 and SHA-384 remain adequate. In August 2024, NIST published the first post-quantum standards: **ML-KEM** (FIPS 203) for key encapsulation, **ML-DSA** (FIPS 204) and **SLH-DSA** (FIPS 205) for signatures.

The risk exists today for two reasons: data recorded now can be decrypted later ("harvest now, decrypt later"), and signatures from long-lived trust anchors – root CAs, code signing – must stay unforgeable for their whole validity. For a PKI that means: know where which algorithm is used, keep lifetimes shorter, and automate renewal so algorithms can be changed. Day 2 shows what AD CS already supports.

Sources: Learn – [Post-Quantum Cryptography in AD CS overview](https://learn.microsoft.com/windows-server/identity/ad-cs/post-quantum-cryptography-overview) · NIST FIPS 203, 204 and 205 (August 2024)

## 3. Digital signatures

The sender hashes the message and encrypts the hash with the private key – that is the signature. The receiver decrypts the signature with the sender's public key, hashes the received message the same way and compares the two values. If they match, the message is unchanged (integrity) and was signed by the holder of the private key (authentication, non-repudiation).

Typical signature algorithms are RSA-PSS, ECDSA and Ed25519 with SHA-256 or stronger. The same principle protects TLS server authentication, code signing, signed documents and tokens – and every certificate, because a certificate is data signed by a CA.

**Demo:** `certutil -hashfile` on a text file, change one character, hash again – a completely different value. Then a script signed with a self-signed code signing certificate: change one character and `Get-AuthenticodeSignature` reports *HashMismatch*.

## 4. Certificates, standards and procedures

### What a CA does

A certification authority is a trusted third party. It verifies the identity of the requester (in person, through a web process, or through Active Directory and Entra ID), issues certificates (manually, through autoenrollment, SCEP or ACME) and manages revocation. On public CAs, revocation is changing: CRLs are mandatory again, OCSP has been optional since 2023, and Let's Encrypt switched off its OCSP responders in August 2025. Short-lived certificates with automated renewal increasingly replace revocation.

### X.509 v3

A certificate is defined by X.509 and the PKIX profile in RFC 5280 (which replaced RFC 2459). Its core fields are version, serial number, signature algorithm, **issuer**, **validity**, **subject** and the subject's **public key**, followed by the CA's signature. Version 3 adds **extensions**, each marked critical or non-critical – a client that doesn't understand a critical extension must reject the certificate.

| Extension | What it answers |
|---|---|
| Subject Alternative Name (SAN) | Which names (DNS, UPN, email, URI) the certificate is valid for |
| Key Usage | What the key may do: sign, encrypt keys, sign certificates and CRLs |
| Extended Key Usage (EKU) / Application Policies | What the certificate is for: server authentication, client authentication, smart card logon |
| Basic Constraints | CA or end entity, and the maximum path length below a CA |
| Certificate Policies | Under which rules the certificate was issued (policy OIDs) |
| Authority Key Identifier / Subject Key Identifier | Which key signed this certificate / which key this certificate holds |
| CRL Distribution Points (CDP) | Where to download the CRL |
| Authority Information Access (AIA) | Where to download the issuer's certificate, and the OCSP URL |

**Object identifiers (OIDs)** are the numbers behind all of this. `1.3.6.1.5.5.7.3.2` is the EKU *Client Authentication*, `1.3.6.1.5.5.7.48.2` the AIA access method *CA Issuers*. Organizations can register their own OID arc for custom templates and policies.

### How a client builds the chain

The client finds each issuer by matching the **Authority Key Identifier** of a certificate with the **Subject Key Identifier** of a CA certificate – from its local stores, or by downloading it from the **AIA** URL. The chain ends at a certificate in *Trusted Root Certification Authorities*. Then it checks each certificate: validity period, signature, Basic Constraints for CA certificates, the EKU for the purpose – and revocation through the **CDP** or OCSP. If a CRL can't be downloaded, most clients fail the validation. The root's own certificate has neither CDP nor AIA: it is trusted because it is in the store, not because somebody vouches for it.

`certutil -verify -urlfetch <file>` performs exactly these steps without cache and shows which one fails (Lab 1.3).

### Windows and Active Directory

- Every security principal – user, computer, service – has its own certificate store. It is a logical view over the registry and the file system.
- A root in the **computer's** *Trusted Root Certification Authorities* is trusted by every user of the machine. A user who adds a root to his own store doesn't make the computer trust it.
- Active Directory distributes trust: the **RootCA** container in the configuration partition reaches all domain members through Group Policy; the **NTAuthCertificates** object lists the CAs allowed to issue certificates for smart card and other certificate-based logon to the domain.
- **CNG** (Cryptography Next Generation) replaces the legacy CryptoAPI CSPs. Use CNG Key Storage Providers for anything new – they support ECC, TPM-backed keys and, on current Windows versions with the required updates, the post-quantum algorithm ML-DSA.

Sources: RFC 5280 · Learn – [What is Active Directory Certificate Services?](https://learn.microsoft.com/windows-server/identity/ad-cs/active-directory-certificate-services-overview) · [What is ML-DSA support in AD CS?](https://learn.microsoft.com/windows-server/identity/ad-cs/ml-dsa-overview)

## 5. The CA hierarchy

- **Root CA:** the trust anchor. Its certificate is self-signed and can't be revoked – if the root key is compromised, the only fix is to remove the root from every client.
- **Policy CA:** an optional middle tier that defines how identities are verified and how the CAs below are protected. It issues only CA certificates.
- **Issuing CA:** issues certificates to users, computers, services and devices.

A **two-tier** hierarchy – offline root plus one or more issuing CAs – gives a short chain and keeps the root key out of reach. A **three-tier** hierarchy is justified only when an organization must run several different policies under one root. **Cross-certification** links two hierarchies so that a certificate validates through either root; it adds paths that every client may build and is rarely the simpler answer.

**Basic Constraints** with a path length limit the depth below a CA (`PathLength` in `CAPolicy.inf`). **Certificate policies** document how the CA validates identities and protects keys.

![RootCA signs SubCA on-premises and the Cloud PKI Intune Issuing CA](../../Media/pki-hierarchy.svg)

## 6. Building the two-tier PKI

### The offline root

The root's private key is the most valuable object in the PKI. If it sits in a machine store, an administrator can export it; if the machine is online, an attacker can steal it. The answers are a hardware security module (HSM) and an **offline** root: no network connection, no domain membership, a long validity, started only to sign a subordinate CA or publish a CRL. It can run as a virtual machine.

The order of work: design the whole hierarchy with all applications that will use it, write `CAPolicy.inf`, install the CA, configure CDP and AIA, decide the CRL period, enable auditing, and set the validity of the certificates the root issues.

`CAPolicy.inf` is read **during** setup and renewal from `%windir%`. For the root in this course:

| Setting | Value | Why |
|---|---|---|
| `RenewalKeyLength` | 4096 | Key size for the renewal of the CA certificate |
| `RenewalValidityPeriodUnits` | 25 years | The root outlives every certificate below it |
| `CRLPeriodUnits` | 6 months | The root revokes only CAs; you start it twice a year to publish |
| `CRLDeltaPeriodUnits` | 0 | No delta CRLs for the root |
| `CRLOverlapUnits` | 3 hours | The new CRL is published before the old one expires |
| `[CRLDistributionPoint]` / `[AuthorityInformationAccess]` | `Empty=True` | The root certificate itself carries no CDP and AIA |

After setup, `certutil -setreg CA\ValidityPeriodUnits 15` and `CA\ValidityPeriod Years` set the validity of the certificates the root issues – here, the subordinate CA certificate. The root's CDP and AIA settings then point to an **HTTP** location that every client can reach; they are written into the SubCA certificate, not into the root certificate.

### Deciding the root CRL period

| | Short CRL validity | Long CRL validity |
|---|---|---|
| Advantage | Revocations are visible quickly | Less work, less traffic |
| Disadvantage | You start the offline root often | A revoked SubCA stays trusted by clients that cached the old CRL until it expires |

The most common PKI outage is an expired CRL: every certificate below that CA fails revocation checking at once. That's why Day 2 watches CRLs with a script (Lab 2.10).

### The enterprise issuing CA

An enterprise CA is installed on a domain member, uses certificate templates stored in Active Directory and is trusted by domain members automatically. Before setup, the root certificate must be in the SubCA's trusted root store, in the RootCA container in AD (`certutil -dspublish`) and at the AIA location. After setup: configure the CDP and AIA URLs, copy the files to every external distribution point, and set the CRL periods.

For the SubCA, `CAPolicy.inf` sets a 15-year renewal validity, a base CRL every 8 days with a delta CRL every 3 hours, and `LoadDefaultTemplates=0` – the CA starts with no published templates, and you publish only what you need (Day 2).

| Certificate | CDP | AIA |
|---|---|---|
| Root CA certificate | empty | empty |
| SubCA certificate (issued by the root) | root CRL over HTTP | root certificate over HTTP |
| User or computer certificate (issued by SubCA) | SubCA CRL over HTTP | SubCA certificate over HTTP |

Use the variables in the CA's **Extensions** tab rather than typing URLs. A typo there is written into every certificate and can only be fixed by issuing new ones. `pkiview.msc` checks all published locations for the whole hierarchy.

**Trainer recommendation:** in production, publish under a DNS alias that belongs to the PKI (for example `pki.contoso.com`) rather than under a server name, so the files can move to another web server without reissuing certificates. The lab keeps it simple with `http://subca.smart.etc/CertEnroll`.

### Backup

Three things rebuild a CA: the CA certificate **with its private key** (so certificates already issued stay valid after a restore), the CA **database** (every issued and revoked certificate) and the CA **configuration** in the registry. A system state backup contains all three; `certutil -backup` or the CA console back up key and database, and the registry is exported separately.

Sources: Learn – [Prepare the CAPolicy.inf file](https://learn.microsoft.com/windows-server/networking/core-network-guide/cncg/server-certs/prepare-the-capolicy-inf-file) · [Configure the CDP and AIA extensions on CA1](https://learn.microsoft.com/windows-server/networking/core-network-guide/cncg/server-certs/configure-the-cdp-and-aia-extensions-on-ca1) · [Monitor AD CS publication health with Enterprise PKI](https://learn.microsoft.com/windows-server/identity/ad-cs/monitor-ad-cs-health-enterprise-pki)

## Labs of the day

- [Lab 0.1 – Set up your lab](../Labs/LAB_00_01_set-up-your-lab.html)
- [Lab 1.1 – Install the offline root CA](../Labs/LAB_01_01_install-the-offline-root-ca.html)
- [Lab 1.2 – Install the enterprise subordinate CA](../Labs/LAB_01_02_install-the-enterprise-subordinate-ca.html)
- [Lab 1.3 – Read a certificate like a client](../Labs/LAB_01_03_read-a-certificate-like-a-client.html)

Typical traps of the day: `CAPolicy.inf` saved as `CAPolicy.inf.txt` (setup ignores it silently), CDP and AIA typed by hand, the `+` in the delta CRL name blocked by IIS until double escaping is allowed, and a cached failure in `certutil -verify -urlfetch` after the fix – `certutil -urlcache * delete` clears it.

Next: [Day 2 notes](DAY_02_notes.html)
