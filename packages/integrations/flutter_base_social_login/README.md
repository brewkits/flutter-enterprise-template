# flutter_base_social_login

"Continue with Apple" (iOS) and "Continue with Google" (Android, iOS) on the
login page of a flutter_base app. The backend checks the identity token and
opens the session; what it has to do is in
[doc/architecture/social_login.md](https://github.com/brewkits/flutter-enterprise-template/blob/main/doc/architecture/social_login.md).

```dart
runFlutterBase(
  extensions: AppExtensions(
    integrations: [
      SocialLoginIntegration(
        google: GoogleSocialSignIn(
          serverClientId: '….apps.googleusercontent.com', // type "Web application"
          iosClientId: '….apps.googleusercontent.com', // type "iOS"
        ),
      ),
    ],
  ),
);
```

Leave `google` out for Apple alone. `others` takes the app's own
`SocialSignIn` (Facebook, LINE, …).

## Set up Google

In Google Cloud (or Firebase), under the app's project:

1. An OAuth client of type **Web application**: `serverClientId`. The backend
   checks it as the token's audience.
2. An OAuth client of type **Android** for each application id and signing
   certificate: debug, upload key, **and the Play app-signing key**. The last
   one is the usual reason why it works in testing and not from Play.
   Nothing happens when the button is tapped? Android reports a wrong id or
   certificate as if the user had closed the sheet; look for `CredMan` and
   `Auth.Api.Credentials` in logcat.
3. An OAuth client of type **iOS**: `iosClientId`. Add its reversed id as a
   URL scheme in `ios/Runner/Info.plist`. Without it Google's SDK ends the
   app when the button is tapped:

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLSchemes</key>
    <array><string>com.googleusercontent.apps.…</string></array>
  </dict>
</array>
```

## Set up Apple

1. Turn on **Sign in with Apple** for the App ID, and renew the provisioning
   profiles.
2. Add the entitlement to every `.entitlements` file of the app:

```xml
<key>com.apple.developer.applesignin</key>
<array><string>Default</string></array>
```

3. An app with Google on iOS has to offer Apple, or another way that keeps the
   email private (App Store guideline 4.8).
4. Deleting the account must also revoke Apple's token (guideline 5.1.1(v));
   the backend does it.

It is not offered on Android, where Apple has only a web page.

## What is tested

Both providers against fake platforms, and the whole sign-in against the mock
backend. A sign-in with real Google and Apple accounts needs your ids: try it
on a phone, with a build from Play and one from TestFlight, before release.
