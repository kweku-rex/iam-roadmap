# Week 2 — OAuth 2.0, OIDC, SAML and SCIM

**Aug 10–16, 2026**

A working reference for the four protocols that carry almost all enterprise
identity traffic: **OAuth 2.0**, **OpenID Connect**, **SAML 2.0** and **SCIM**.

Written while studying for SC-300, from a personal Microsoft Entra ID lab
tenant. Everything here has been observed in a real trace, not just read.

---

## Lab checklist

- [ ] Sign in at `myapps.microsoft.com`, capture a token, decode at `jwt.ms`
- [ ] Identify header / payload / signature
- [ ] Record claims: `iss`, `aud`, `sub`, `oid`, `tid`, `exp`, `nonce`, `scp`, `roles`
- [ ] Compare an ID token against an access token — `aud` differs, only the ID token carries `nonce`
- [ ] Capture a SAML `AuthnRequest` → `Response` with SAML-tracer; locate `<saml:Assertion>` and `NameID`
- [ ] Fetch the OIDC discovery document and locate `authorization_endpoint`, `token_endpoint`, `jwks_uri`

---

## The one-line version

| Protocol | Answers the question | Format | You meet it when |
|---|---|---|---|
| **OAuth 2.0** | *May this application do this thing on someone's behalf?* | JSON / JWT | An app calls an API |
| **OpenID Connect** | *Who is this user?* | JWT | An app signs a user in |
| **SAML 2.0** | *Who is this user?* (older, enterprise) | XML | A legacy or enterprise SaaS app signs a user in |
| **SCIM** | *Who should exist in this app, and with what?* | JSON over REST | Accounts appear and disappear automatically |

OAuth is **authorization**. OIDC and SAML are **authentication**. SCIM is
**provisioning** — it runs on a different clock entirely, usually a sync cycle
rather than a sign-in.

> The single most common interview mistake: describing OAuth 2.0 as a login
> protocol. It is not. It was designed so that one application could act on a
> user's behalf against another application's API without receiving that user's
> password. Authentication was bolted on afterwards, and that bolt-on is OIDC.

---

## OAuth 2.0 and OIDC are not competitors

OIDC is a thin layer **on top of** OAuth 2.0. Same endpoints, same redirect
dance, same authorization code. OIDC adds three things:

1. The `openid` scope.
2. An **ID token** — a JWT describing the user, issued to the client.
3. A discovery document and a standard `/userinfo` endpoint.

If you understand the OAuth authorization code flow, you already understand
95% of OIDC.

### Authorization code flow with PKCE

```mermaid
sequenceDiagram
    autonumber
    participant U as User (browser)
    participant C as Client app
    participant A as Entra ID
    participant R as Resource API (Graph)

    U->>C: Open the app
    C->>A: /authorize?response_type=code&scope=openid User.Read<br/>&code_challenge=S256(verifier)
    A->>U: Sign in, satisfy MFA, consent
    A-->>C: redirect_uri?code=AUTH_CODE
    Note over C,A: The code is useless on its own —<br/>it must be redeemed with the verifier
    C->>A: /token  code=AUTH_CODE + code_verifier
    A-->>C: id_token (who) + access_token (what) + refresh_token
    C->>R: GET /me   Authorization: Bearer access_token
    R-->>C: 200 JSON
```

**Why PKCE exists.** On a mobile or single-page app the client cannot keep a
secret — anyone can decompile the binary or read the JavaScript. Without PKCE,
an attacker who intercepts the authorization code on the redirect could redeem
it themselves. PKCE binds the code to a random `code_verifier` that only the
genuine client holds, so a stolen code cannot be exchanged. PKCE is now
recommended for confidential clients too, not only public ones.

### Client credentials flow (app-only)

No user is present. The application authenticates as itself.

```mermaid
sequenceDiagram
    autonumber
    participant D as Daemon / script
    participant A as Entra ID
    participant R as Microsoft Graph

    D->>A: /token  grant_type=client_credentials<br/>client_id + certificate assertion
    A-->>D: access_token  (roles claim, no user)
    D->>R: GET /users   Authorization: Bearer access_token
    R-->>D: 200 JSON
```

This is the flow behind every unattended reporting script and every automation
function. It has **no user context**, so it cannot be constrained by anything
that depends on one. Permissions granted here are tenant-wide and always
require admin consent.

---

## `scp` vs `roles` — the distinction the exam keeps testing

| | Delegated permissions | Application permissions |
|---|---|---|
| Token claim | `scp` | `roles` |
| User present? | Yes — the app acts *as* the signed-in user | No — the app acts *as itself* |
| Effective access | Intersection of the app's permission **and** the user's own rights | Exactly what was granted, tenant-wide |
| Consent | User or admin, depending on the permission | Admin only, always |
| Example | `User.Read` — read the signed-in user's profile | `User.Read.All` — read every user in the tenant |

The row that matters is *effective access*. A delegated `User.ReadWrite.All`
granted to an app used by a helpdesk technician does **not** let that technician
edit a Global Administrator, because their own role does not permit it. The same
permission granted as an application permission has no such brake. This is why
app-only permissions need far more scrutiny at consent time.

---

## Token types

| | ID token | Access token | Refresh token |
|---|---|---|---|
| Question | Who is the user? | What may the bearer do? | May I have a new access token? |
| Audience (`aud`) | The **client** application | The **resource** (e.g. Microsoft Graph) | The issuing authority |
| Intended reader | The client app | The resource API | Entra ID only |
| Format | JWT, always | JWT or opaque — treat as opaque | Opaque |
| Typical lifetime | Short | ~60–90 min, variable | Long, revocable |

**Three rules that prevent most real bugs:**

1. **Never send an ID token to an API.** It is addressed to your client, not to
   the API. An API that accepts one is failing to validate `aud`.
2. **Never parse an access token you did not issue.** For Microsoft Graph the
   access token's format is an implementation detail; it can change. Validate it
   at the resource, don't introspect it at the client.
3. **Always validate `iss`, `aud`, `exp`, and the signature against `jwks_uri`.**
   Decoding is not validating. jwt.ms decodes; it does not verify anything.

### Claims worth knowing on sight

| Claim | Meaning | Gotcha |
|---|---|---|
| `iss` | Issuer | Must match your tenant's expected issuer exactly |
| `aud` | Audience | The most commonly skipped validation, and the most dangerous |
| `sub` | Subject | **Pairwise** — different per application for the same user |
| `oid` | Object ID | Stable per user *per tenant* — the one to key your records on |
| `tid` | Tenant ID | Essential in multi-tenant apps; without it, users from other tenants collide |
| `exp` / `nbf` | Expiry / not-before | Clock skew causes intermittent, maddening failures |
| `nonce` | Replay guard | ID tokens only |
| `scp` / `roles` | Delegated / application permissions | See table above |

> `sub` vs `oid` is a genuine production trap. `sub` is unique to the user *and*
> the app, so the same person appears with different `sub` values in two of your
> applications. Key user records on `oid` + `tid`.

---

## SAML 2.0

Older, XML, and not going anywhere — a large share of enterprise SaaS still
speaks it, and knowing it is a working requirement, not history.

```mermaid
sequenceDiagram
    autonumber
    participant U as User (browser)
    participant SP as Service Provider (the app)
    participant IdP as Identity Provider (Entra ID)

    U->>SP: GET /app
    SP-->>U: 302 with SAMLRequest (AuthnRequest, deflated + base64)
    U->>IdP: AuthnRequest
    IdP->>U: Sign in, satisfy MFA
    IdP-->>U: HTML form auto-POSTing SAMLResponse
    U->>SP: POST SAMLResponse (signed Assertion)
    SP-->>U: Session established
```

**Vocabulary mapping** — the same ideas, different words:

| SAML | OIDC equivalent |
|---|---|
| Identity Provider (IdP) | Authorization server / OP |
| Service Provider (SP) | Relying party / client |
| Assertion | ID token |
| `NameID` | `sub` |
| Attribute statements | Claims |
| Entity ID | Issuer / client ID |
| ACS URL | Redirect URI |

**Bindings.** The `AuthnRequest` usually travels by **HTTP-Redirect** (compressed
into the URL). The `Response` comes back by **HTTP-POST**, because a signed XML
assertion is far too large for a URL. If you see a SAML response in a query
string, something is wrong.

**What breaks in practice, roughly in order of frequency:**

1. Clock skew between IdP and SP — assertions have a tight validity window.
2. Certificate expiry on the IdP signing certificate. This is a scheduled
   outage that nobody schedules.
3. `NameID` format mismatch — the SP expects an email address, the IdP sends a
   persistent opaque identifier, and every user appears as a brand-new account.
4. ACS URL mismatch — one trailing slash is enough.
5. Audience restriction not matching the SP's entity ID.

---

## SCIM

**System for Cross-domain Identity Management** — a REST + JSON standard for
pushing user and group lifecycle into an application.

Without SCIM, an account created in the directory still has to be created by
hand in every SaaS app, and — the part that actually matters — has to be
*removed* by hand from every one of them when someone leaves.

| Operation | HTTP |
|---|---|
| Create user | `POST /scim/v2/Users` |
| Look up by username | `GET /scim/v2/Users?filter=userName eq "x@y.com"` |
| Update attributes | `PATCH /scim/v2/Users/{id}` |
| Deactivate | `PATCH` with `active: false` |
| Group membership | `PATCH /scim/v2/Groups/{id}` |

**When do I use SCIM?** When an application needs to know about people *before*
they sign in, or *after* they stop being allowed to. SSO alone answers "may this
person in?" at the moment they knock; it never removes the account they left
behind. Deprovisioning is the audit finding, and SCIM is the answer to it.

Two things that surprise people:

- Entra's outbound provisioning is a **scheduled sync** (roughly every 40
  minutes), not an event stream. "Instant deprovisioning" is not what you get.
- Most connectors implement *soft* delete (`active: false`) rather than a hard
  `DELETE`. That is usually correct — but "disabled" and "deleted" are different
  answers to an auditor.

---

## Evidence from my lab tenant

<!-- TODO: paste your own redacted material below. This section is what turns
     a summary of the docs into a portfolio piece. Follow REDACTION.md. -->

### Decoded ID token

```json
{
  "aud": "<CLIENT_ID>",
  "iss": "https://login.microsoftonline.com/<TENANT_ID>/v2.0",
  "oid": "<OBJECT_ID>",
  "tid": "<TENANT_ID>",
  "nonce": "<REDACTED>",
  "sub": "<REDACTED>"
}
```

### Access token, same session

<!-- TODO: paste the redacted access token payload and annotate the two
     differences that matter: aud points at the resource, and there is no nonce. -->

### SAML assertion

<!-- TODO: SAML-tracer screenshot, with NameID and the signing certificate
     boxed out in solid black. -->

### OIDC discovery document

`https://login.microsoftonline.com/<TENANT_ID>/v2.0/.well-known/openid-configuration`

<!-- TODO: note the three endpoints that matter and what each is for. -->

---

## Sources

- [Microsoft identity platform protocols](https://learn.microsoft.com/entra/identity-platform/v2-protocols)
- [OpenID Connect on the Microsoft identity platform](https://learn.microsoft.com/entra/identity-platform/v2-protocols-oidc)
- [Authentication vs authorization](https://learn.microsoft.com/entra/identity-platform/authentication-vs-authorization)
- [Authorization code flow](https://learn.microsoft.com/entra/identity-platform/v2-oauth2-auth-code-flow)
- [SAML protocol reference](https://learn.microsoft.com/entra/identity-platform/saml-protocol-reference)
- [SCIM provisioning](https://learn.microsoft.com/entra/identity/app-provisioning/use-scim-to-provision-users-and-groups)
- [oauth.com](https://www.oauth.com) — Auth Code + PKCE, token types
