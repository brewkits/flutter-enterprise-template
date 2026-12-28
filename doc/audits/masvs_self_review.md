# Self-review against OWASP MASVS 2.1

A review of the base by the people who wrote it, on 2026-12-27. It is not a
certification, and it does not replace a penetration test by somebody else on
a real app with a real backend.

**Met**: the base does it and a test or build check covers it.
**App**: the base gives the means; the app or its backend has to finish it.
**Open**: a known gap, listed below.

| Control | Result | Where |
|---|---|---|
| **STORAGE-1** sensitive data is stored securely | Met | Tokens in Keychain/Keystore (`SecureStorage`); database encrypted with a random key (`DatabaseKeyProvider`); the biometric token in `BiometricVault` |
| **STORAGE-2** no leaks | Met | `PiiRedactingTree`, `SanitizedLogger`; no Android backup or device transfer (`data_extraction_rules.xml`); password fields teach the keyboard nothing; Keychain items never leave the device and are cleared after a reinstall |
| **CRYPTO-1** current algorithms | Met | HMAC-SHA256, RSA-PSS SHA-256, AES-GCM; no MD5, SHA-1 or home-made ciphers. `Random()` is used only for retry jitter |
| **CRYPTO-2** key management | Met | Keys are per device or per session; none is in the source. `X_API_KEY` ships in the app and counts as public (ADR-010) |
| **AUTH-1** secure authentication | App | The client side is here; the server's is a contract (`hmac_session_keys.md`, ADR-019) that only `tools/mock_server` implements |
| **AUTH-2** local authentication | Met on Android, unproven on iOS | The token is bound to a biometric check by the system (`biometric_login.md`). Seen on an Android 14 emulator, a newly added fingerprint included. An iOS simulator does not enforce it, so it needs an iPhone |
| **AUTH-3** step-up for sensitive operations | App | `BiometricGate` guards a screen, not a server operation. A payment needs a server challenge |
| **NETWORK-1** TLS | Met | HTTPS only on both platforms (no cleartext exception). Certificate errors are ignored only in debug builds, or in dev and qc builds with `ALLOW_INSECURE_TLS` |
| **NETWORK-2** pinning | App | Production blocks all traffic until real pins are set (`check:ssl`) |
| **PLATFORM-1** IPC | Met | One exported activity; deep links and push payloads pass `DeepLinkPolicy`; server-driven links pass `SduiLinkPolicy`; `openUrl` opens web, mail, phone and SMS addresses only |
| **PLATFORM-2** WebViews | Met | None |
| **PLATFORM-3** user interface | Met | Screenshots and the app switcher are covered in release builds (`screenProtection`) |
| **CODE-1** current platform | Met | Android 8 (API 26) and later; target SDK from the pinned Flutter |
| **CODE-2** forced updates | Met | `MinVersionChecker`, HTTP 426 |
| **CODE-3** no known-vulnerable components | Met | osv-scanner blocks CI: 283 packages, no findings on 2026-12-26. Actions are pinned to commits |
| **CODE-4** input validation | Met | Typed models; signed pin updates and server-driven modules; no raw SQL from input |
| **RESILIENCE-1..4** root, tampering, analysis | App | R8 and Dart obfuscation in release builds. Device checks need `SecurityIntegration` with `ENABLE_RASP=true`; without it the base reports every device as safe |
| **PRIVACY-1, 2** minimise, do not identify | Met | No analytics or crash reports in the base itself; integrations are opt-in |
| **PRIVACY-3** transparency | App | `PrivacyInfo.xcprivacy` is included; the app completes it and the store forms |
| **PRIVACY-4** control | Met | Consent before telemetry (ADR-017); account deletion in the app |

## Open

| Severity | Gap | Why it stays open |
|---|---|---|
| Low | An old, validly signed server-driven module can be served again: nothing remembers the newest version seen | It can only show layout and text the publisher signed. Use the version in the manifest if an old one could do harm |
| Low | Revoking a biometric login is best effort | Offline, the token is gone from the device and expires on the server |
| Setup | App Links point to `app.example.com` | Each app sets its own domain |
| Proof | Biometric login on a real iPhone; behaviour on rooted devices | Needs devices |
