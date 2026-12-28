# TLS Pin Rotation Runbook

This runbook applies only when production pinning is enabled (pins in
`SslConfig.allowedFingerprints` or `AppExtensions.pinnedCertificates`).
Pins are checked after the platform's normal certificate checks
([ADR-018](../adr/018-public-key-pins-on-top-of-ca-checks.md)), so a pin never
makes an untrusted, expired or wrong-host certificate acceptable.

## Pin keys, not certificates

Use public-key pins (`sha256/<base64>`). They stay the same when a
certificate is renewed with the same key, which removes most rotations:

```bash
tools/get_ssl_fingerprints.sh api.example.com        # the key the server uses now
tools/get_ssl_fingerprints.sh --key backup_key.pem   # a backup key, kept offline
```

Always ship **two** pins: the live key and a backup key that has never been
used and is stored offline. Certificate pins (64 hex characters) still work
but change at every renewal; replace them with key pins in the next release.

## Routine renewal (same key)

Renew with the same key (`certbot renew --reuse-key`, or a CSR made from the
current key). Nothing changes in the app. Check afterwards that
`get_ssl_fingerprints.sh` prints the same public-key pin.

## Planned key change

1. Issue a certificate for the **backup** key, which every app version in use
   already pins.
2. Switch the server to it. Monitor TLS failures and API availability.
3. Generate a new backup key, add its pin, remove the retired key's pin, and
   ship that release.

## Emergency (key compromised)

1. Switch the server to the backup key at once: pinned apps keep working.
2. Revoke the compromised certificate with the CA.
3. Ship a release that drops the compromised pin and adds a new backup.
4. If no backup key was pinned, apps pinned only to the compromised key stop
   connecting until they update. Use the signed OTA pin update
   (`PinningStore`) if it is set up, and communicate the impact.

## Checks before a release

- `melos run check:ssl` (with `--release` in the release workflow): every pin
  is in a valid format and at least one is set.
- Test against a staging endpoint that serves the expected certificate.
- Do not copy a pin from an untrusted endpoint or a chat message.

## References

- [ADR-007](../adr/007-ssl-certificate-pinning.md), [ADR-018](../adr/018-public-key-pins-on-top-of-ca-checks.md)
- [SSL configuration](../../packages/core/core_network/lib/ssl_config.dart)
- [Pin formats](../../packages/core/core_network/lib/certificate_pin.dart)
- [SSL configuration check](../../tools/check_ssl_config.dart)
