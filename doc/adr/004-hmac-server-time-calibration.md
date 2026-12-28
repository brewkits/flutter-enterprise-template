# ADR-004: Calibrate HMAC timestamps from API responses

**Status:** Accepted  
**Date:** 2026-04-13

## Context

The HMAC interceptor attaches a timestamp and signature to requests. A device clock that differs from the server clock can cause the backend to reject a request. The accepted replay window is a backend contract and must be documented by the service owner.

## Decision

`HmacInterceptor` maintains an in-memory server-time offset. It updates the offset from a parseable HTTP `Date` response header received from the primary API host. Subsequent timestamps use the local clock adjusted by that offset.

The current signed message is assembled from the request path, timestamp, canonical query parameters, and body representation. The implementation in `packages/core/core_network/lib/interceptor/hmac_interceptor.dart` is authoritative for encoding details.

## Consequences and limits

- Before calibration, the offset is zero. A request the server refuses (400, 401 or 403) with a `Date` more than 30 seconds away from the time it was signed with is signed again and sent once more. Without this, a token refresh sent first after a start read its 401 as the end of the session and signed the user out, on every phone with a wrong clock.
- The proactive refresh compares the token's expiry with the corrected time.
- The offset is in memory and resets when the interceptor is recreated.
- A `Date` header is advisory. Confirm server clock synchronization and the replay window with the backend owner; client calibration alone does not establish either property.
- HMAC signing does not replace TLS, authorization, or server-side validation.

## Alternatives considered

- A separate time-sync request adds a network round trip; ordinary API responses can provide a `Date` header.
- Using only device time leaves the request timestamp dependent on a potentially incorrect clock.
