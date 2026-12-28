# Documentation Index

This index links to maintained project documentation.

## Guides

- [Build a new app on flutter_base](guides/new_app_on_base.md)
- [Analytics and crash-report consent](guides/privacy_consent.md)
- [Releasing flutter_base as a library](processes/releasing_the_library.md)

## Architecture

- [Architecture overview](architecture/architecture_deep_dive.md)
- [Database schema](architecture/database_schema.md)
- [Networking and mock services](architecture/networking_and_mocking.md)
- [Request signing with per-session keys (backend contract)](architecture/hmac_session_keys.md)
- [Account deletion (in the app and backend contract)](architecture/account_deletion.md)
- [Sign in with Google and Apple](architecture/social_login.md)
- [Subscriptions](architecture/subscriptions.md)
- [Biometric login (how it is protected, backend contract)](architecture/biometric_login.md)
- [Server-driven UI and feature flags](architecture/sdui_and_feature_flags.md)
- [Feature creation guide](architecture/modular_feature_creation_guide.md)

## Security and operations

- [Security and privacy](audits/security_and_privacy.md)
- [Self-review against OWASP MASVS](audits/masvs_self_review.md)
- [Release process](processes/release_process.md)
- [Getting CI and releases running](processes/ci_and_release_setup.md)
- [Performance: limits and measurements](processes/performance.md)
- [App signing in CI](processes/app_signing_ci.md)
- [SSL certificate rotation](processes/ssl_rotation_runbook.md)
- [Troubleshooting](processes/troubleshooting.md)

## Engineering practices

- [BLoC and Cubit guidelines](guidelines/coding_guidelines_bloc_cubit.md)
- [Component catalog](guidelines/component_catalog.md)

The pages for people outside the team are also a website:
[`tools/docs_site/build.py`](../tools/docs_site/build.py) builds it and lists
which pages are public.

## Demo

The Quầy demo (offline till, live kitchen board, resilience cockpit in
`examples/`) has a [3-minute demo script](quay/demo-script.md).

## Architecture decision records

The [ADR index](adr/README.md) lists every record and explains its two number
series. A record tells why something was decided at the time; the code is the authority on how it works now.
