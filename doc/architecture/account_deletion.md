# Account deletion

Any app that lets users create an account has to let them delete it from
inside the app: App Store Review Guideline 5.1.1(v), and Google Play's
account deletion policy (which also asks for a web page where the request can
be made without the app). The base gives the in-app part and the client
contract; the backend and the web page are the app's.

## In the app

Settings → Account → Delete account, shown only while signed in. The user
confirms in a dialog that says the deletion is permanent. Then:

1. `DeleteAccountUseCase` unregisters the push token, best-effort, while the
   session can still sign the request.
2. `IAuthRepository.deleteAccount()` calls `DELETE /v1/account`.
3. Only once the server has answered with success, the device's copy goes:
   the in-memory token, the session keys (`LocalStorage.clearSession`), the
   stored biometric login, the Settings memo and every table of the local
   database. Device preferences (theme, language, consent) stay: they belong
   to whoever holds the phone.
4. The user is signed out and the router takes them to the login screen.

With `flutter_base_purchases`, the dialog also warns a user whose subscription
still renews: deleting the account does not stop the store from charging, and
only the user can cancel there.

If the request fails (offline, server error), nothing local is removed and the
user stays signed in, so they can try again. A feature with its own database
(`openFeatureDatabase`) that holds personal data should clear it when the
user signs out after a deletion.

## Backend contract

`DELETE /v1/account`, signed and authenticated like any other request.

- **Success:** `200` with the usual envelope (the mock answers
  `{"data": {"status": "deleted"}}`), or `204`.
- From that moment the account's access tokens, refresh tokens and session
  signing keys and biometric logins must be rejected, and signing in with its credentials must
  fail.
- For a user who signed in with Apple, the server revokes Apple's token
  (`/auth/revoke`; see [social_login.md](social_login.md)).
- The server deletes or anonymises the user's personal data. Data the law
  requires it to keep (invoices, records for fraud prevention) may be kept
  for as long as required, and the privacy policy should say so.
- A deletion that the server finishes later (for example after a grace
  period) still answers success at once, and the account must behave as
  deleted from the user's point of view.
- `401` when the token is not valid; the client then treats the session as
  expired.

`tools/mock_server` implements this (`DELETE /v1/account`), and
`mock_server_test.dart` checks that tokens, refresh and sign-in stop working.
