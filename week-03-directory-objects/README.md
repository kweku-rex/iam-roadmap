# Week 3 — Directory objects and the Graph PowerShell SDK

**Aug 17–23, 2026**

Builds a reproducible identity baseline: a 25-person fictional organisation
(**Northwind Logistics**) across five departments, created from CSV, with
assigned and dynamic groups and a directory role assignment.

Everything is scripted so the tenant can be torn down and rebuilt from nothing.
That property is the point — a lab you can only build by clicking is a lab you
can't test against.

## Layout

```
data/seed-users.csv        the fictional org
scripts/New-LabUsers.ps1   bulk-create users
scripts/New-LabGroups.ps1  assigned + dynamic groups, directory role
out/                       generated output — gitignored, never committed
```

## Run

```powershell
Connect-MgGraph -Scopes 'User.ReadWrite.All','Group.ReadWrite.All','RoleManagement.ReadWrite.Directory','User.Read.All' -NoWelcome

./scripts/New-LabUsers.ps1 -TenantDomain 'yourlab.onmicrosoft.com' -WhatIf
./scripts/New-LabUsers.ps1 -TenantDomain 'yourlab.onmicrosoft.com'
./scripts/New-LabGroups.ps1
```

## Three ways access attaches to a person

| Mechanism | Membership is… | Drift risk |
|---|---|---|
| Assigned group | A deliberate act, individually audited | Low to detect, high to accumulate — nobody removes people |
| Dynamic group | A consequence of an attribute | Membership silently follows an HR field nobody thinks of as a security control |
| Directory role | Permission over the directory itself | Highest impact, and the one most often granted permanently "just in case" |

The dynamic group is the interesting one. `(user.department -eq "Sales")` means
the Sales team's access is now downstream of whoever maintains the `department`
attribute — usually HR, usually via a system with no change control. That is
either excellent automation or an unmonitored privilege escalation path,
depending entirely on how that attribute gets written.

## Licensing

Dynamic membership requires **Microsoft Entra ID P1 or higher**. Without it the
group is created successfully, the rule is stored, and it simply never
processes — no error, no members, no warning. That silent failure is the most
common "my dynamic group is broken" support case.

## Decisions

| Decision | Choice | Why |
|---|---|---|
| Scopes requested at connect time | | |
| `UsageLocation` set at creation or later | | |
| Dynamic rule attribute | | |

<!-- TODO: fill these in. The "why" column is the portfolio value. -->

## What broke

<!-- TODO: record it. Dynamic membership evaluation lag and rule syntax are the
     usual suspects. Write down what you actually saw. -->

## What I still can't explain

<!-- TODO: your revision list. -->
