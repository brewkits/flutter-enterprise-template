# ADR-007: Pin server certificate fingerprints in production

> Refined by [ADR-018](018-public-key-pins-on-top-of-ca-checks.md): pins are now public-key pins, checked after the platform's certificate checks instead of replacing them.

**Status:** Accepted  
**Date:** 2025

## Context

TLS validates server identity through the platform trust store. Certificate pinning adds an application-specific check but can break connectivity when certificates change.

## Decision

The production network client checks SHA-256 fingerprints configured in `SslConfig`. Development flavors have separate behavior to support local debugging. The concrete policy is implemented in `packages/core/core_network/lib/rest_client.dart` and `ssl_config.dart`.

## Operational requirements

- Configure valid production fingerprints before release.
- Maintain a tested rotation procedure and enough overlap to deploy a new app version.
- Do not use permissive certificate callbacks in production.
- Verify the active flavor and endpoint in release configuration.

## Consequences and limits

Pinning can reduce reliance on the system trust store for pinned endpoints, but it does not protect compromised app code, compromised devices, or server-side authorization. A stale pin can prevent clients from connecting.

## References

- [SSL rotation runbook](../processes/ssl_rotation_runbook.md)
- [`SslConfig`](../../packages/core/core_network/lib/ssl_config.dart)
