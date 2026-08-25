# IAM RoadMap

A 24-week transition from **IT Support Engineer** to **IAM Engineer**, built in
the open.

Everything here is built in a personal Microsoft Entra ID lab tenant that I own
and pay for. Nothing touches an employer's directory — identity is one of the
few disciplines where "I tried it in production to see what happened" is a
disqualifying answer.

**Target:** SC-300 (Microsoft Identity and Access Administrator), November 2026.

---

## How this repo is organised

One folder per week. Each folder contains what I learned, the scripts I ran, the
evidence, and — the part that matters — the decisions and what broke.

```
week-01-fundamentals/        tenant build, break-glass accounts, Zero Trust
week-02-protocols/           OAuth 2.0, OIDC, SAML, SCIM
week-03-directory-objects/   users, groups, dynamic membership, roles, Graph SDK
week-04-graph-api/           delegated vs app-only, certificate auth, least privilege
```

Shared at the root: [`REDACTION.md`](REDACTION.md) (what never gets committed,
enforced by a `gitleaks` pre-commit hook) and `.gitignore`.

## Progress

| Week | Dates | Topic | Status |
|---|---|---|---|
| [1](week-01-fundamentals/) | Aug 3–9 | Identity fundamentals, Zero Trust, tenant build | ✅ |
| [2](week-02-protocols/) | Aug 10–16 | OAuth 2.0, OIDC, SAML, SCIM | 🔄 |
| [3](week-03-directory-objects/) | Aug 17–23 | Entra core objects + Graph PowerShell SDK | 🔄 |
| [4](week-04-graph-api/) | Aug 24–30 | Graph API: delegated vs app-only, cert auth | 🔄 |
| 5 | Aug 31–Sep 6 | MFA, auth strengths, SSPR, passkeys, TAP | ⬜ |
| 6 | Sep 7–13 | Conditional Access I | ⬜ |
| 7 | Sep 14–20 | Conditional Access II + ID Protection | ⬜ |
| 8 | Sep 21–27 | Application SSO (SAML, SCIM provisioning) | ⬜ |
| 9 | Sep 28–Oct 4 | B2B and cross-tenant access | ⬜ |
| 10 | Oct 5–11 | Entitlement management | ⬜ |
| 11 | Oct 12–18 | Access reviews + lifecycle workflows | ⬜ |
| 12 | Oct 19–25 | Privileged Identity Management | ⬜ |
| 13 | Oct 26–Nov 1 | Monitoring, KQL, exam review | ⬜ |
| 14 | Nov 2–8 | **SC-300 exam** | ⬜ |
| 15–17 | Nov 9–29 | Capstone: event-driven joiner-mover-leaver engine | ⬜ |
| 18–19 | Nov 30–Dec 13 | Governance dashboard + Entra → AWS federation | ⬜ |
| 20–24 | Dec 14–Jan 17 | Interview preparation and job search | ⬜ |

---

## What's actually in here so far

**[Week 1 — fundamentals](week-01-fundamentals/)**
Lab tenant, two break-glass accounts and the reasoning behind their design, and
the lockout scenario that reasoning exists to prevent.

**[Week 2 — protocols](week-02-protocols/)**
A working reference for OAuth 2.0, OIDC, SAML and SCIM: sequence diagrams for
the authorization code flow with PKCE and the client credentials flow, the
`scp` vs `roles` distinction, the ID-token-vs-access-token rules that prevent
most real bugs, the `sub` vs `oid` trap, and the five things that actually break
SAML in production.

**[Week 3 — directory objects](week-03-directory-objects/)**
A 25-person fictional organisation built from CSV with `New-MgUser`, plus
assigned and dynamic groups and a directory role assignment. Scripted so the
tenant can be torn down and rebuilt from nothing.

**[Week 4 — Graph API](week-04-graph-api/)**
The same directory, reported on **unattended** — no signed-in user, certificate
authentication, three application permissions instead of one broad one. Includes
a written argument for why `Directory.Read.All` is the wrong answer even though
it always works.

---

## Conventions

- Every week's README answers the same questions: what I built, what broke, what
  I'd do differently in production, and what I still can't explain.
- Redaction rules live in [`REDACTION.md`](REDACTION.md). Tenant IDs, object IDs,
  real UPNs, tokens and keys never get committed — `gitleaks` runs pre-commit.
- Scripts are idempotent where possible and support `-WhatIf`. Anything that
  writes credentials writes them to `out/`, which is gitignored.

## Setup

```bash
git clone https://github.com/kweku-rex/iam-roadmap.git
cd iam-roadmap
cp hooks/pre-commit .git/hooks/pre-commit && chmod +x .git/hooks/pre-commit
```

PowerShell 7+ and the Microsoft Graph SDK are needed for weeks 3 onward:

```powershell
Install-Module Microsoft.Graph.Authentication, Microsoft.Graph.Users,
               Microsoft.Graph.Groups, Microsoft.Graph.Identity.DirectoryManagement,
               Microsoft.Graph.Identity.Governance `
               -Scope CurrentUser
```
