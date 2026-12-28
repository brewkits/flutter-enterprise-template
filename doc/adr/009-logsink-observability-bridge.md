# ADR-009: Route application logs through a sink interface

**Status:** Accepted  
**Date:** 2026-04-27

## Context

Core logging should not require a direct dependency on a specific observability vendor.

## Decision

Use the `LogSink` interface to forward eligible log events to configured sinks. The app chooses and registers concrete integrations. The core logger remains usable when no remote sink is configured.

## Consequences and limits

- Vendor integrations can be changed without coupling core packages to their SDKs.
- The app must register a sink for remote delivery; logging does not guarantee that an event reached a provider.
- Sinks must redact sensitive values and avoid sending personal data without a documented purpose and policy.
- Failures in telemetry delivery should not break application flows.

## References

- [`LogSink`](../../packages/core/core_utils/lib/log_util.dart)
- [`SentryLogSink`](../../packages/integrations/flutter_base_sentry/lib/src/sentry_log_sink.dart)
