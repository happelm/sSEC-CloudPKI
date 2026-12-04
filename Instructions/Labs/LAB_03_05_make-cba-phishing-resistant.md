---
title: 'Lab 3.5 – Make CBA phishing-resistant'
lab:
    title: 'Lab 3.5 – Make CBA phishing-resistant'
    module: 'Day 3 – Hybrid PKI with Intune and Entra ID'
---

# Lab 3.5 – Make CBA phishing-resistant

**Estimated time:** 35 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** A sign-in with a certificate from the Intune Issuing CA counts as **phishing-resistant multifactor** authentication, and a Conditional Access policy requires exactly that for User1. You also see why *low affinity* binding is the weak spot of CBA.

**Why:** A certificate with its key in the TPM is something you **have**; the TPM PIN or Windows Hello is something you **know** or **are**. Together that's multifactor – and phishing-resistant, because the key never leaves the device and the TLS handshake is bound to the Entra sign-in endpoint. Entra ID can't know this by itself: you tell it per CA or per certificate policy. The second question is how tightly a certificate is tied to a user. With *low affinity*, any trusted certificate with the right UPN signs in as that user – whoever controls a trusted CA controls every account.

Requires Lab 3.4. Steps in the Entra admin center and on **WinAP1**.

### Part A – Certificates from the Intune CA count as MFA

1. **Entra ID → Authentication methods → Policies → Certificate-based authentication → Configure → Authentication binding → Add rule**:
   - **Certificate issuer** → issuer identifier **Intune Issuing CA**
   - **Authentication strength**: **Multifactor authentication**
   - **Affinity binding**: **Low**
   - **Add**, confirm **I Acknowledge**, **Save**.

   The tenant default stays *single-factor*. Only certificates from the Intune CA – keys in the TPM, devices managed by Intune – count as MFA. A rule per issuer lets you treat a smart card CA, a software-key CA and the Intune CA differently.

### Part B – Require phishing-resistant MFA

2. **Entra ID → Conditional Access → Policies → New policy**:
   - Name: `PKI – User1 – Phishing-resistant MFA`
   - **Users**: `User1`
   - **Target resources**: **Office 365**
   - **Grant**: **Require authentication strength → Phishing-resistant MFA**
   - **Enable policy: On**

   The built-in strength *Phishing-resistant MFA* accepts Windows Hello for Business, passkeys (FIDO2) and **certificate-based authentication (multifactor)**. A certificate that only counts as single-factor doesn't satisfy it.

3. On **WinAP1** as `User1`, InPrivate window → `https://www.office.com` → sign in with the certificate. Access is granted without any further prompt.

4. Entra admin center → **Sign-in logs** → this sign-in:
   - **Authentication Details**: *X.509 Certificate*, *Multifactor*.
   - **Conditional Access**: `PKI – User1 – Phishing-resistant MFA` – *Success*.

5. Try it the other way: sign in as User1 with password and Authenticator (another InPrivate window, **Other ways to sign in → Use your password**). The policy blocks: the Authenticator push is MFA, but not phishing-resistant.

### Part C – Low and high affinity

6. Look at the **Username binding** from Lab 3.4: *PrincipalName → userPrincipalName*. That's a **low-affinity** binding – it trusts the UPN written in the certificate. Anyone who can get a certificate with `user1@…` in the SAN from **any** CA in the trust store signs in as User1.

7. Show the difference. **Authentication binding → Add rule**: issuer **Intune Issuing CA**, authentication strength **Multifactor**, **Affinity binding: High** – replace the rule from step 1 (edit it). **Save.**

8. Sign in as User1 with the certificate again (new InPrivate window). It **fails**: high affinity accepts only bindings that identify one specific certificate – *Subject Key Identifier*, *SHA1 public key* or *Issuer and serial number* – stored in User1's `certificateUserIds` attribute. User1 has none.

9. Set the rule back to **Affinity binding: Low** and **Save**, so the rest of the course works.

### Discussion: how to get to high affinity

| Option | How | Fits |
|---|---|---|
| `certificateUserIds` on the user | `X509:<SKI>…` or `X509:<I>…<SR>…` per certificate, plus a high-affinity username binding | Few certificates per user, cloud-only users – updated in the user's **Authorization info** or by Graph |
| Synchronized from Active Directory | Fill `altSecurityIdentities` on-premises (Lab 2.9) and synchronize it to `certificateUserIds` | Hybrid users – the same strong mapping serves the domain controller and Entra ID |
| Keep low affinity, control the CAs | Only CAs in the trust store that issue strictly controlled certificates; issuer hints; Intune as the only requester | Most Intune deployments today – the risk sits in the CA, which is exactly why Day 2 hardened it |

Every certificate renewal changes the serial number and – with a new key – the SKI. High affinity therefore needs an automated process that updates the mapping. That's the price for the stronger binding.

### Checkpoint

- [ ] Certificates from the Intune Issuing CA count as multifactor (rule per issuer)
- [ ] The Conditional Access policy let the certificate sign-in through and blocked password plus Authenticator
- [ ] With a high-affinity rule the sign-in failed, because no certificate-specific binding exists for User1

**Note:** The same certificate can sign in to Windows on an Entra-joined device with a smart card or in Entra ID with CBA – the slides *Use-Case: Windows Smart Card Sign-in using Entra CBA* show the setup. Clean up after the course: delete the Conditional Access policy, or exclude your admin accounts from it from the start.
