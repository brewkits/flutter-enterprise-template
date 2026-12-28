# Biometric login

Signing in with a fingerprint or face instead of the password. The base has
the client, and `tools/mock_server` has a reference backend. It is off until
the feature flag `enable_biometric_login` is on **and** the user turns it on
in Settings → Account.

## How it works

1. **Turning it on.** The signed-in app asks the server for a biometric token
   (`POST /v1/auth/biometric/enroll`). The user confirms with a biometric
   check, and the token is stored where only such a check can read it.
2. **Signing in.** The login page shows the button when a login is stored.
   The system prompt is shown by reading the token; the token then opens a
   new session (`POST /v1/auth/biometric/login`).
3. **Opening the app.** While it is on, a stored session also opens only
   by reading the token (`SplashCubit`). A plain "is this a biometric of this
   device" check would also pass for a fingerprint somebody added later.
4. **Turning it off.** The token is deleted, then revoked on the server.

| | iOS | Android 9 and later |
|---|---|---|
| Where | Keychain item, this device only, needs a passcode | AES-GCM under a Keystore key |
| Who can read it | `biometryCurrentSet`: Face ID or Touch ID, no passcode fallback | A strong (class 3) biometric check for every use |
| A finger or face is added | The item is gone | The key is destroyed |

The operating system decides, not a `true` returned to the app: patching the
app does not open the store. Android 8 and devices without a strong sensor
keep the password login.

An entry in ordinary secure storage (`StorageKey.biometricEnrollment`) says
which account it belongs to and the server's id for it. It holds no secret,
so the login page can look at it without a prompt.

## When it ends

| Event | On the device | On the server |
|---|---|---|
| Turned off in Settings | deleted | revoked |
| Turned on again | replaced | the earlier one revoked |
| Logout | **kept**: signing back in is its purpose | kept |
| Another account signs in | deleted | revoked |
| Account deleted | deleted | revoked with the account |
| A fingerprint or face added | unreadable; deleted at the next attempt, **with the stored session** | runs out |
| Password reset, "sign out everywhere" | deleted at the next sign-in attempt | the backend must revoke it |
| Expiry (90 days in the mock) | deleted at the next sign-in attempt | refused |

Revoking is best effort: offline, the token no longer exists anywhere but
stays valid on the server until it expires.

## Backend contract

See `tools/mock_server/openapi.yaml`; `mock_server_test.dart` and
`feature_auth/test/data/biometric_login_test.dart` check it.

- `POST /v1/auth/biometric/enroll`, signed in →
  `{enrollment_id, biometric_token, expires_at}`. Both values are at least
  128 random bits. Store only a hash of the token.
- `POST /v1/auth/biometric/login` `{biometric_token}`, no session → the same
  body as `POST /v1/auth/login`. Unknown, revoked and expired all answer the
  same `401`. Rate-limit it like the password login.
- `POST /v1/auth/biometric/revoke` `{enrollment_id}`, no session → always
  `200`. The id can do nothing else, and the device may already have signed
  out when it asks.
- Password reset, account deletion and ending every session must revoke all
  of the user's enrollments.

**The token is not replaced after each login**, unlike a refresh token.
Android asks for a second scan to write a new one, and a lost response would
end the user's biometric login. What limits a stolen token is that reading it
needs the user's finger or face, that it expires, and that it can be revoked.
An app that needs more (payments, for example) can sign a server challenge
with a key that never leaves the Keystore or Secure Enclave; that needs
native code the base does not have.

## Testing

`flutter test` covers everything except the operating system.
`tools/test_biometrics_on_emulator.sh` runs the Keystore part on an Android
emulator and answers the prompts.

**An iOS simulator proves nothing here.** Its Keychain returns a protected
item without asking (seen on iOS 27.3), so on a simulator biometric login
signs in with no prompt. Check on an iPhone, before every release that
touches this:

1. Turn it on, log out, sign in with it: Face ID is asked for.
2. Fail or cancel Face ID: no sign-in, and the button is still there.
3. Add another face or finger in Settings: the app asks for the password.
