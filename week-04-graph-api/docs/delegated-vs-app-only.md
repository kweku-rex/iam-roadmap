# Delegated vs app-only: choosing an access model

## The decision

This project needs a report that runs on a schedule at 03:00 with nobody logged
in. That single requirement eliminates delegated access, because delegated
access requires a user to be present to authenticate.

But "it has to run unattended" is only the trigger. The interesting question is
what changes about the *security model* once you cross that line.

## What actually differs

| | Delegated | App-only |
|---|---|---|
| Identity in the token | The user, plus the app | The app alone |
| Permission claim | `scp` | `roles` |
| Effective permission | The **intersection** of app permission and the user's own directory rights | Exactly what was granted — tenant-wide |
| Consent | User or admin, depending on the permission | Admin, always |
| Conditional Access | Applies — the user's sign-in is a policy evaluation point | Does **not** apply to the user; workload identity CA is a separate, licensed feature |
| Audit trail | Attributable to a person | Attributable to an application |
| Blast radius if credential leaks | Bounded by that user's rights | The full granted permission, for every object in the tenant |

The intersection rule is the one that gets underestimated. A delegated
`User.ReadWrite.All` granted to a helpdesk tool does not let a helpdesk
technician reset a Global Administrator's password, because their own role does
not allow it. Grant the same permission as an application permission and that
brake is gone — the app can write to every user object, full stop.

## The consequence people miss

Delegated access inherits the user's Conditional Access posture. If the user is
required to be on a compliant device, from a trusted location, with
phishing-resistant MFA, the token reflects that.

App-only has no user, so none of that applies. The controls that remain are:
the certificate's confidentiality, the permissions granted, and whatever
workload identity conditional access is licensed for. Losing that layer of
defence is the real cost of unattended operation, and it is why the permission
set has to be narrow — it is the *only* remaining boundary.

## Why a certificate

A client secret is a bearer credential: a string that grants full application
identity to anyone holding it. It leaks the way strings leak — into shell
history, CI logs, error messages, screenshots, `.env` files committed by
accident.

With certificate authentication the private key stays on the host and the client
sends a short-lived signed assertion. There is nothing reusable in transit and
nothing to leak in a log.

Production would go further and use a **managed identity**, removing the
credential entirely — nothing to rotate, nothing to store, nothing to leak. That
is the target for the Week 15–17 capstone. Certificate auth is the right step
here because this script runs outside Azure.

## What I would do differently in production

- Managed identity instead of a certificate, wherever the workload runs in Azure.
- The certificate in Key Vault, not on a laptop, with rotation before expiry
  alerted on rather than discovered by an outage.
- Scoped role assignment via administrative units, so the app can only read the
  slice of the directory it is responsible for.
- An alert on any use of `AuditLog.Read.All` outside the scheduled window.
