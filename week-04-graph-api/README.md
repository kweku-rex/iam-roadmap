# Week 4 — Microsoft Graph: delegated vs app-only, certificate auth, least privilege

**Aug 24–30, 2026**

Takes the directory built in [Week 3](../week-03-directory-objects/) and reports
on it **unattended** — no signed-in user, certificate authentication,
least-privilege application permissions.

This is the backbone skill for every automation project later in the plan.

## Layout

```
scripts/New-GraphAutomationCert.sh    certificate (macOS/Linux, openssl)
scripts/New-GraphAutomationCert.ps1   certificate (Windows)
scripts/Get-IdentityBaselineReport.ps1  the app-only report
docs/delegated-vs-app-only.md         the design decision, written up
out/                                  generated output — gitignored
```

> **macOS note.** Most guides use `New-SelfSignedCertificate` and
> `Cert:\CurrentUser\My`. Both are Windows-only, so `-CertificateName` and
> `-CertificateThumbprint` will not resolve on a Mac. The `.sh` script generates
> the same thing with `openssl` and the report script accepts a `.pfx` instead.

## Run

```bash
./scripts/New-GraphAutomationCert.sh
```

Then in the Entra admin center: register an app called `GraphAutomation`, remove
the default delegated `User.Read`, add the three application permissions below,
grant admin consent, and upload the `.cer`.

```powershell
Disconnect-MgGraph
./scripts/Get-IdentityBaselineReport.ps1 -ClientId <CLIENT_ID> -TenantId <TENANT_ID> -PfxPath ./out/GraphAutomation.pfx
```

The script refuses to continue unless `Get-MgContext` reports
`AuthType : AppOnly`. If it says `Delegated`, you are still signed in
interactively and the thing you set out to prove hasn't been proven.

## Permissions granted, and why

| Permission | Needed for | Why not something broader |
|---|---|---|
| `User.Read.All` | Enumerate users and attributes | `Directory.Read.All` would also expose devices, applications, service principals, roles and policies. The report needs none of those. |
| `GroupMember.Read.All` | Resolve group membership | `Group.Read.All` additionally exposes group settings and conversations; membership is all that's required. |
| `AuditLog.Read.All` | Read `signInActivity` | The genuinely sensitive one here — sign-in telemetry is a surveillance capability. Included deliberately and noted as such. |

Granting `Directory.Read.All` "to be safe" is the reflex this week exists to
argue against. It works immediately, never fails a permissions check, and means
any compromise of the certificate hands over the entire directory.

Full reasoning: [`docs/delegated-vs-app-only.md`](docs/delegated-vs-app-only.md).

## Licensing

`signInActivity` requires **Entra ID P1 or higher**. On the free tier the
property returns null rather than raising an error, so the report looks like
nobody has ever signed in.

## What broke

<!-- TODO: record the 403s. Every app-only setup produces at least one, and the
     cause is almost always admin consent rather than the permission itself. -->

## What I still can't explain

<!-- TODO -->
