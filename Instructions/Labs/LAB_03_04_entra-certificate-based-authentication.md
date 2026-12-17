---
title: 'Lab 3.4 – Entra certificate-based authentication'
lab:
    title: 'Lab 3.4 – Entra certificate-based authentication'
    module: 'Day 3 – Hybrid PKI with Intune and Entra ID'
---

# Lab 3.4 – Entra certificate-based authentication

**Estimated time:** 35 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** `User1` signs in to Microsoft Entra ID on `WinAP1` with the certificate from the Intune Issuing CA – no password.

**Why:** Microsoft Entra certificate-based authentication (CBA) validates the certificate itself – no AD FS, no federation server. Entra ID needs three things: the CAs it should trust, how to find the user in the certificate (*username binding*), and how strong a certificate sign-in counts (*authentication binding*). This lab sets up the simplest working version; Lab 3.5 makes it strong.

Follows [Set up Microsoft Entra certificate-based authentication](https://learn.microsoft.com/entra/identity/authentication/how-to-certificate-based-authentication). Requires Lab 3.3. Steps in the Entra admin center and on **WinAP1**.

### Part A – Tell Entra ID which CAs to trust

1. Entra admin center → search for **Public key infrastructure** → **Create PKI**, name `smart.etc PKI`. You need **Privileged Authentication Administrator** or **Global Administrator**.

   The PKI-based trust store groups the CAs of one PKI in a container. The older flat list (**Certificate authorities**) still works, but Microsoft recommends the PKI container.

2. Open `smart.etc PKI` → **Add certificate authority**:

   | CA file | Root CA | Certificate Revocation List URL |
   |---|---|---|
   | `ROOTCA_RootCA.crt` | **Yes** | *empty* – the root's CRL is only reachable inside the lab network (Lab 3.2) |
   | `Intune Issuing CA.cer` | **No** | the **CRL distribution point URI** of the Intune Issuing CA (Intune admin center → Cloud PKI → CA → Properties) |

   Entra ID checks revocation only where a CRL URL is set – without one, a revoked certificate still signs in. For the Intune Issuing CA, revocation therefore works; for the root it doesn't, which is acceptable here because the root only signs CAs.

   Every CA in the chain must be in the trust store, otherwise CBA fails.

### Part B – Turn on CBA for CloudUsers

3. **Entra ID → Authentication methods → Policies → Certificate-based authentication**:
   - **Enable**, target **Select groups → CloudUsers**.
   - **Configure**:
     - **Authentication binding**: protection level **Single-factor authentication**, **Required affinity binding: Low** – for a first test only.
     - **Username binding**: keep only **PrincipalName → userPrincipalName**, remove the others.

   **Save.**

   *PrincipalName → userPrincipalName* means: Entra ID takes the UPN from the certificate's subject alternative name and looks for the user with this UPN. That's why the SCEP profile writes `{% raw %}{{UserPrincipalName}}{% endraw %}` into the SAN.

### Part C – Sign in with the certificate

4. On **WinAP1** as `User1`: open an **InPrivate** window in Edge → `https://myaccount.microsoft.com`.

5. Enter User1's UPN → **Other ways to sign in** (or the link under the password field) → **Use a certificate or smart card**. Windows shows the certificate picker → select the certificate issued by **Intune Issuing CA** → **OK**. If the key is in the TPM, Windows may ask for the Windows Hello PIN.

6. User1 is signed in – without a password.

7. Entra admin center → **Sign-in logs** → User1's sign-in → **Authentication Details**: method **X.509 Certificate**. **Additional Details** shows which certificate (issuer, serial number) and which username binding was used.

### Part D – Revoke it

Revoke **User2's** certificate, so User1 keeps a valid one for Lab 3.5.

8. On **WinAP2** as `User2`: sign in to `https://myaccount.microsoft.com` with the certificate as in steps 4–6 – it works.

9. Intune admin center → **Cloud PKI → Intune Issuing CA → View all certificates** → User2's certificate → **Revoke**.

10. Wait a few minutes – the Intune CA publishes a new CRL after each revocation, and Entra ID caches CRLs. Sign in again as User2 with the certificate (new InPrivate window) – the sign-in fails with a message that the certificate is revoked.

    That's the CRL URL from step 2 at work. Without it, the revoked certificate would still sign in.

    The SCEP profile is still assigned: at its next check-in, WinAP2 requests a **new** certificate for User2. Revoking a certificate in Intune doesn't lock a user out for good – to stop issuing, remove the profile assignment.

### Checkpoint

- [ ] Root and Intune Issuing CA are in the Entra trust store, with the Intune CA's CRL URL
- [ ] User1 signed in to myaccount with the certificate, and the sign-in log shows X.509 Certificate
- [ ] After revoking User2's certificate, his certificate sign-in failed

**Note:** With single-factor protection, the certificate replaces the **password** – Conditional Access policies that require MFA still ask for a second factor. Lab 3.5 makes the certificate count as multifactor and phishing-resistant, which is what CBA is meant for.
