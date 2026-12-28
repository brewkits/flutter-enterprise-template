# ADR-006: Discard stale asynchronous responses

**Status:** Accepted  
**Date:** 2026-04-13

## Context

If a screen starts multiple requests, an older request may finish after a newer one and overwrite newer state.

## Decision

Use a monotonically increasing generation counter in the shared request helper. Increment it synchronously before starting asynchronous work. Apply a result only when its captured generation is still current and the owner is open.

## Consequences and limits

- The latest request wins without requiring a transport-specific cancellation API.
- Stale results are discarded; callers do not receive a separate stale-result event.
- This does not cancel server work or replace cancellation where cancellation is required.
- Keep the counter scoped to the state/request stream it protects.

## Alternatives considered

Transport cancellation, debounce, and Rx-based switching were considered. They have different semantics and are not a substitute for checking ownership of state updates.
