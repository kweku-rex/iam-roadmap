# Redaction policy

This repository is public. Everything committed here comes from a **personal lab
tenant**, never from an employer's directory. Before any commit:

| Value | Rule | Placeholder |
|---|---|---|
| Tenant ID | Always redact | `<TENANT_ID>` |
| Application (client) ID | Always redact | `<CLIENT_ID>` |
| Object IDs (users, groups, SPs) | Redact in prose, may keep truncated in screenshots | `<OBJECT_ID>` |
| Real UPNs / email addresses | Never commit | `user@labtenant.example` |
| Tokens, assertions, secrets, certs | **Never commit, even expired** | — |
| Lab user passwords | Never commit — they live in `out/`, which is gitignored | — |

A decoded JWT is fine to publish **only** with `iss`, `aud`, `oid`, `tid`, `sub`
and all signature material replaced. An expired token is still a disclosure of
tenant identifiers.

## Enforcement

`gitleaks` runs as a pre-commit hook. Install it once per clone:

```bash
cp hooks/pre-commit .git/hooks/pre-commit && chmod +x .git/hooks/pre-commit
```

Screenshots get redacted with a solid box, never a blur — blur is reversible.
