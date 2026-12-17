---
title: sSEC-CloudPKI Lab Instructions
permalink: index.html
---

# sSEC-CloudPKI – Smart Hybrid PKI

Lab instructions for the three-day course **sSEC-CloudPKI – Smart Hybrid PKI with Windows Server and Intune (Cloud PKI)**. You build a two-tier PKI with Windows Server 2025, run the full certificate lifecycle on it, secure it against the known AD CS attack paths, and extend it to the cloud: a Microsoft Cloud PKI issuing CA under your own root, certificates for Intune-managed devices, and passwordless sign-in to Microsoft Entra ID with certificates.

**Lab environment:** Hyper-V virtual machines in the domain `smart.etc` (Lab 0.1) and a Microsoft 365 E5 tenant for Day 3. Lab files: [Labfiles](https://github.com/happelm/sSEC-CloudPKI/tree/main/Labfiles). Scripts: [Toolbox](https://github.com/happelm/sSEC-CloudPKI/tree/main/Toolbox).

> **Draft:** This lab guide replaces the Word lab guide version 2.0 (May 2024). It hasn't been run end to end yet – every lab is marked *draft* until it has.

## Day 0 – Setup

The machines, the accounts and what you build over three days.

| Lab | Title | Time |
|---|---|---|
| 0.1 | [Set up your lab](Instructions/Labs/LAB_00_01_set-up-your-lab.html) | 15 min |

## Day 1 – Build the CA hierarchy

Cryptography basics, X.509, the two-tier hierarchy: offline root CA, enterprise issuing CA, CDP and AIA over HTTP, chain building.

| Lab | Title | Time |
|---|---|---|
| 1.1 | [Install the offline root CA](Instructions/Labs/LAB_01_01_install-the-offline-root-ca.html) | 40 min |
| 1.2 | [Install the enterprise subordinate CA](Instructions/Labs/LAB_01_02_install-the-enterprise-subordinate-ca.html) | 50 min |
| 1.3 | [Read a certificate like a client](Instructions/Labs/LAB_01_03_read-a-certificate-like-a-client.html) | 25 min |

## Day 2 – Certificate lifecycle and security

Templates, web server certificates, enrollment and autoenrollment, credential roaming, revocation, OCSP, key archival, virtual smart cards – then the security of the PKI itself: attack paths, hardening, strong mapping, monitoring, automation.

| Lab | Title | Time |
|---|---|---|
| 2.1 | [Certificate templates done right](Instructions/Labs/LAB_02_01_certificate-templates-done-right.html) | 35 min |
| 2.2 | [Web server certificates: self-signed, SAN, wildcard](Instructions/Labs/LAB_02_02_web-server-certificates.html) | 40 min |
| 2.3 | [Enrollment, autoenrollment and credential roaming](Instructions/Labs/LAB_02_03_enrollment-autoenrollment-and-credential-roaming.html) | 40 min |
| 2.4 | [Revocation and CRLs](Instructions/Labs/LAB_02_04_revocation-and-crls.html) | 35 min |
| 2.5 | [OCSP](Instructions/Labs/LAB_02_05_ocsp.html) | 35 min |
| 2.6 | [Key archival and recovery](Instructions/Labs/LAB_02_06_key-archival-and-recovery.html) | 40 min |
| 2.7 | [Virtual smart card logon](Instructions/Labs/LAB_02_07_virtual-smart-card-logon.html) | 40 min |
| 2.8 | [Audit and harden your PKI](Instructions/Labs/LAB_02_08_audit-and-harden-your-pki.html) | 45 min |
| 2.9 | [Strong certificate mapping](Instructions/Labs/LAB_02_09_strong-certificate-mapping.html) | 30 min |
| 2.10 | [Watch your PKI with scripts](Instructions/Labs/LAB_02_10_watch-your-pki-with-scripts.html) | 30 min |
| 2.11 | [Automate web server certificates with ACME (optional)](Instructions/Labs/LAB_02_11_automate-web-server-certificates-with-acme.html) | 45 min |

## Day 3 – Hybrid PKI with Intune and Entra ID

Cloud Sync, Intune enrollment, Cloud PKI issuing CA under your own root, SCEP profiles with strong mapping, Entra certificate-based authentication, reporting with Graph.

| Lab | Title | Time |
|---|---|---|
| 3.1 | [Connect the domain to Entra ID and Intune](Instructions/Labs/LAB_03_01_connect-the-domain-to-entra-id-and-intune.html) | 45 min |
| 3.2 | [Cloud PKI issuing CA under your root (BYOCA)](Instructions/Labs/LAB_03_02_cloud-pki-issuing-ca-under-your-root.html) | 40 min |
| 3.3 | [Trusted certificate and SCEP profiles](Instructions/Labs/LAB_03_03_trusted-certificate-and-scep-profiles.html) | 40 min |
| 3.4 | [Entra certificate-based authentication](Instructions/Labs/LAB_03_04_entra-certificate-based-authentication.html) | 35 min |
| 3.5 | [Make CBA phishing-resistant](Instructions/Labs/LAB_03_05_make-cba-phishing-resistant.html) | 35 min |
| 3.6 | [Report on Cloud PKI with Graph](Instructions/Labs/LAB_03_06_report-on-cloud-pki-with-graph.html) | 25 min |

## Day notes

Summary of each day with sources – the slide content in reading form.

| Day | Notes |
|---|---|
| 1 | [Cryptography and the CA hierarchy](Instructions/Notes/DAY_01_notes.html) |
| 2 | [Certificate lifecycle and security](Instructions/Notes/DAY_02_notes.html) |
| 3 | [Hybrid PKI with Intune and Entra ID](Instructions/Notes/DAY_03_notes.html) |

## Reference

- [Concepts](Instructions/Concepts.html) – the ideas behind the labs on one page
- [Appendix](Instructions/Appendix.html) – machines, objects created, error codes, useful commands, clean-up
- [Trainer playbook](Trainer/Playbook.html) – flow per day, demos, known issues
