---
title: 'Lab 2.6 – Key archival and recovery'
lab:
    title: 'Lab 2.6 – Key archival and recovery'
    module: 'Day 2 – Certificate lifecycle and security'
---

# Lab 2.6 – Key archival and recovery

**Estimated time:** 40 minutes

> **Draft:** This lab guide is new. If a step behaves differently, tell the trainer.

**Goal:** The CA keeps an encrypted copy of every private key issued with the User VPN template. User1 loses his key, can no longer open his EFS-encrypted files – and you restore it from the CA.

**Why:** A lost signing key is annoying: you issue a new certificate. A lost **encryption** key is a data loss: everything encrypted for it – files, mails – is gone. Key archival is the insurance. It also creates a new risk: whoever holds a Key Recovery Agent certificate can read every archived key. Both sides are part of this lab.

Requires Labs 2.1 and 2.3. Steps on **SUBCA** and **CL1**.

### Part A – A Key Recovery Agent

1. On **SUBCA**: template console → **Key Recovery Agent** → **Issuance Requirements** → clear **CA certificate manager approval**. In this lab you issue the KRA certificate to yourself; in production, approval by a second person is exactly the control you want – **don't** copy this step.

2. Publish **Key Recovery Agent** on the CA (**Certificate Template to Issue**).

3. As `smart\administrator` on SUBCA, open `certmgr.msc` (current user) → **Personal → Request New Certificate** → **Key Recovery Agent** → **Enroll**.

### Part B – Turn on archival

4. CA console → **SubCA → Properties → Recovery Agents** → **Archive the key** → **Add** → select your KRA certificate. Number of recovery agents to use: **1**. Restart the CA service.

   From now on the CA encrypts every archived private key with the KRA's **public** key. Only the KRA's private key can decrypt it.

5. Template console → **User VPN → Request Handling** → select **Archive subject's encryption private key**. The client now sends its private key – encrypted for the CA – with the request.

6. Right-click **User VPN → Reenroll All Certificate Holders**. This raises the template version; autoenrollment replaces every existing User VPN certificate with a new, archived one.

### Part C – Lose the key

7. On **CL1**: restart, sign in as `User1`. Autoenrollment issues a new User VPN certificate (the old one was revoked in Lab 2.4 or is replaced now).

8. On **SUBCA**: CA console → **Issued Certificates** → **View → Add/Remove Columns** → add **Archived Key**. User1's new certificate shows **Yes**. Note its **serial number**.

9. On **CL1** as `User1`: copy the sample documents from `L:\` to `C:\Users\User1\Documents\Secret`. Right-click the folder → **Properties → Advanced → Encrypt contents to secure data**. The file names turn green. Check which certificate EFS uses:

   ```cmd
   cipher /c C:\Users\User1\Documents\Secret\*.*
   ```

   The certificate thumbprint shown belongs to the User VPN certificate.

10. Delete the User VPN certificate in `certmgr.msc` (this deletes the private key too) and restart CL1. Sign in as `User1` and open one of the documents: **Access denied**.

### Part D – Recover the key

11. On **SUBCA**, in an elevated command prompt, get the archived key blob and decrypt it with the KRA key:

    ```cmd
    certutil -getkey <serial number without spaces> C:\Temp\user1.blob
    certutil -recoverkey C:\Temp\user1.blob C:\Temp\user1.pfx
    ```

    Set a password for the PFX when asked. `-getkey` works for any CA admin; `-recoverkey` works only for whoever holds the KRA private key – that's the separation of duties.

12. Copy `user1.pfx` to `\\CL1\C$\Temp`. On **CL1** as `User1`: double-click the PFX, import it into the current user store with the password. Open the document again – it opens.

### Checkpoint

- [ ] The CA shows *Archived Key: Yes* for User1's certificate
- [ ] After deleting the key, User1 couldn't open his EFS files
- [ ] After importing the recovered PFX, he could again

**Note:** Archive only **encryption** keys. Archiving a signing or authentication key means an admin could recover it and sign or sign in as the user – which destroys non-repudiation. That's why archival is set per template. In this lab `User VPN` does both, to keep the number of templates small; in production you split it – one template for encryption (archived), one for authentication and signing (never archived). The KRA certificate belongs to two named people, its key on a smart card or in an HSM, and every recovery belongs in a ticket.
