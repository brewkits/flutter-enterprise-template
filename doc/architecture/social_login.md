# Sign in with Google and Apple

The package is `flutter_base_social_login`; its README has the setup at
Google and Apple. This page is what happens, and what the backend owes.

## In the app

1. The login page asks `ISocialLogin.available()` and shows a button for each
   provider that works on this phone. Without the integration there is none.
2. The provider's own sheet opens. Closing it is not an error.
3. The app sends the signed identity token to the backend, with the nonce it
   was asked for.
4. The backend's answer is the same as for a password, and is stored by the
   same code: tokens, signing key, account of the outbox. Everything after
   (refresh, session end, deletion) does not know how the user signed in.

A `401` from this endpoint is an answer to the sign-in, so it never starts a
token refresh (`ApiConstants.pathsToIgnoreCheckRefreshToken`).

When the session ends, the app also signs out of Google, so that the next
person picks their own account.

## Backend contract

`POST /v1/auth/social/login`

```json
{
  "provider": "google",
  "id_token": "…",
  "nonce": "the raw value",
  "authorization_code": "Apple only",
  "full_name": "Apple only, first time only"
}
```

Success: the same body as `POST /v1/auth/login`.

Before it believes the token, the backend checks **all** of:

| Check | Google | Apple |
|---|---|---|
| Signature, with the provider's current keys | `https://www.googleapis.com/oauth2/v3/certs` | `https://appleid.apple.com/auth/keys` |
| `iss` | `https://accounts.google.com` or `accounts.google.com` | `https://appleid.apple.com` |
| `aud` | the **Web** client id | the app's bundle id |
| `exp` | in the future | in the future |
| `nonce` | hex SHA-256 of the raw `nonce` | the same |

Leave out `aud` and a token given to any other app signs in to yours.

Who it is:

- The key is (`provider`, `sub`). Never the email: it can change, and Apple's
  may be a relay address.
- Unknown `sub`, and an account has the same email: link them **only if** the
  provider says `email_verified` and your own account's email was confirmed.
  Otherwise answer `409` `auth.009`; the user signs in the old way first.
  Without this rule, somebody who registers a victim's email beforehand
  shares the account later.
- `full_name` comes from the app, not from Apple's token: a display name,
  nothing more.
- Apple: exchange `authorization_code` within five minutes and keep the
  refresh token. Deleting the account must call Apple's `/auth/revoke` with
  it (guideline 5.1.1(v)).

| Status, code | Meaning |
|---|---|
| `401` `auth.008` | the token is not valid, or not for this app |
| `409` `auth.009` | an account with this email exists and was not linked |

`tools/mock_server` implements this with its own unsigned tokens
(`server.identity.issue`), and `social_and_billing_test.dart` checks each
rule. It does not verify real signatures: that part is yours to test.

One limit: Google's plugin takes the nonce once per run of the app, so
sign-ins within one run share it. The token's own expiry (one hour) covers
the rest; do not refuse a nonce that was seen before for Google.
