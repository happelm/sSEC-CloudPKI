---
title: 'Lab 0.1 – Set up your lab'
lab:
    title: 'Lab 0.1 – Set up your lab'
    module: 'Day 0 – Setup'
---

# Lab 0.1 – Set up your lab

**Estimated time:** 15 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** All virtual machines run, you can switch between them, and you know which machine plays which role for the next three days.

**Why:** A PKI is a small distributed system. Most problems in this course are not caused by a wrong click on the CA, but by a machine that can't reach a URL, a client that hasn't processed Group Policy yet, or a cached CRL. Knowing the machines saves a lot of searching later.

### The environment

All machines run Windows Server 2025 or Windows 11 in the domain `smart.etc`.

| VM | Role in the course |
|---|---|
| `DC1` | Domain controller and DNS for `smart.etc` |
| `ROOTCA` | Offline root CA – **not** domain-joined, used only to sign the subordinate CA and the Cloud PKI issuing CA |
| `SUBCA` | Enterprise subordinate (issuing) CA, web server for CRLs and CA certificates |
| `SRV1` | Member server – web server for certificate tests |
| `CL1`, `CL2` | Windows 11 clients, domain-joined |
| `PKI` | An existing second CA (*SmartPKI*) – not used in the labs, it shows that most companies have more than one CA |
| `ROUTER`, `DHCP` | Infrastructure – don't change |
| `WinAP1`, `WinAP2` | Windows 11, created on Day 3, joined to Microsoft Entra ID and enrolled in Intune |

**Accounts:** `smart\administrator` for administration, `User1` and `User2` (OU `Cloud`, group `CloudUsers`) as test users. Your trainer gives you the password and the Microsoft 365 tenant credentials for Day 3.

### Start the machines

1. Start `DC1` and wait one minute until it's up.

2. Start all other machines (they can start at the same time).

3. Open the preconfigured **Remote Desktop Connection Manager** console. A double-click on a machine signs you in automatically.

4. On `DC1`, open **Active Directory Users and Computers** and check that the OU `Cloud` contains `User1`, `User2` and the group `CloudUsers`.

### What you build

```text
Day 1                        Day 2                                 Day 3
RootCA (offline)             Templates, enrollment, autoenrollment Cloud Sync → Entra ID
   │                         Web server, SAN, wildcard             WinAP1/2 → Intune
   └── SubCA (enterprise) ─▶ Revocation, CRL, OCSP              ─▶ Cloud PKI issuing CA (BYOCA)
        CRL/AIA over HTTP    Key archival, virtual smart card       SCEP certificates
                             Audit and harden, strong mapping       Entra certificate-based authentication
```

At the end of Day 1 you have a two-tier PKI: the offline root CA `RootCA` and the enterprise CA `SubCA`. The certificate revocation lists and CA certificates are published over HTTP on `SUBCA`. Day 2 runs the full certificate lifecycle on this PKI and secures it. Day 3 extends it to the cloud: Intune Cloud PKI as an additional issuing CA under **your** root CA, and Entra ID accepting certificates for sign-in.

### Checkpoint

- [ ] All machines run and you can switch between them in the console
- [ ] You know which machine is the root CA, the issuing CA, the web server and the clients
- [ ] `User1`, `User2` and `CloudUsers` exist in the OU `Cloud`

**Note:** The root CA is offline in real life – switched off and stored in a safe, only started to renew the issuing CA or to publish a new CRL. In the lab it stays on so you don't have to wait, but you will only use it in a few steps.
