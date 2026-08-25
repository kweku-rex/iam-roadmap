# Week 1 — Tenant build, break-glass accounts, Zero Trust

**Dates:** Aug 3–9, 2026
**Status:** Complete

## What I built

- A dedicated Microsoft Entra ID lab tenant, separate from any employer directory.
- Two emergency access ("break-glass") accounts.
- A Microsoft Entra ID P2 trial, activated Aug 3 — **30 days, expires ~Sep 2**.
- Tooling: Graph Explorer, jwt.ms, VS Code, Git.

## Break-glass account design

Two accounts, because one is a single point of failure and three is inventory
nobody audits.

| Property | Setting | Why |
|---|---|---|
| Identity source | Cloud-only | Survives a failure of on-prem sync or a federated IdP outage |
| UPN domain | `*.onmicrosoft.com` | Not dependent on a custom domain whose DNS or certificate could lapse |
| Password | Long, unique, generated | Never reused, never stored in the same vault as daily admin credentials |
| Role | Global Administrator, permanently assigned | Deliberately *not* PIM-eligible — activation depends on the very systems that may be down |
| Conditional Access | Excluded from every policy | A CA misconfiguration is the most common cause of tenant lockout |
| MFA | <!-- TODO: record what you chose --> | Trade-off documented below |
| Monitoring | <!-- TODO: sign-in alert configured? --> | Exclusion without alerting is an unmonitored backdoor |

> **TODO before this entry is finished:** the MFA row is the interesting one.
> Excluding break-glass accounts from CA means they can bypass the MFA those
> policies enforce. Microsoft's guidance is to still register a strong method
> (ideally a FIDO2 key held physically, not an app on a phone that could be
> lost with the account). Write down what you actually did and why.

## The lockout scenario this prevents

A Conditional Access policy scoped to "All users" requiring a compliant device
is deployed. No device in the tenant is compliant yet. Every administrator,
including the one who wrote the policy, is now locked out — and the policy can
only be edited by signing in, which the policy blocks. The break-glass account,
excluded from all policies, is the only way back in.

This is why Week 6 deploys every CA policy in **report-only** first.

## Zero Trust, in my own words

<!-- TODO: one paragraph, no jargon. If it reads like the Microsoft Learn page,
     rewrite it. A hiring manager will ask you this and will notice recitation.
     Anchor it in something you have actually seen in IT support: a VPN that
     granted full network access once a user was on it, a shared admin password,
     a laptop trusted purely because it was inside the office. -->

## What I still can't explain

<!-- TODO: be honest here. This section is the most useful one in the whole
     journal — it is your revision list, and it shows a reviewer that you know
     the edges of your own knowledge. -->

## Licensing note

The P2 trial is 30 days from Aug 3 and cannot be extended indefinitely. Features
that stop working when it lapses: Conditional Access (P1), ID Protection and
risk-based CA (P2), PIM (P2), `signInActivity` reporting via Graph (P1), dynamic
group membership processing (P1), entitlement management and access reviews
(ID Governance, which additionally requires an *active* P1/P2 in the tenant).

Conditional Access policies created while licensed are **not** deleted when the
licence lapses — they become read-only. Policies built during the trial can
still be exported afterwards.
