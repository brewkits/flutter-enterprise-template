# ADR-001: EffectRelay for side effects instead of Event Bus

**Status:** Accepted  
**Date:** 2026-04-13

## Context

Pages need to trigger one-shot UI actions (toast, dialog, navigation) in response
to Cubit events. Two patterns were considered:

1. **Global Event Bus** — a singleton `StreamController.broadcast()` where any
   object can publish any event.
2. **EffectRelay** — a per-Cubit `StreamController.broadcast()` that only the
   owning `BasePageState` subscribes to.

## Decision

We use **EffectRelay** (`packages/flutter_base_core/lib/presentation/base/bloc_relay.dart`).

## Consequences

**Why not Event Bus:**
- Events are untyped at the call site — a string typo in the event name silently
  drops the event with no compile error.
- Any subscriber receives events from any publisher, making call-graphs
  impossible to follow statically.
- Bugs in one feature's event handling crash unrelated screens.
- Events can arrive after the receiving Widget is disposed, causing
  "setState after dispose" errors that are hard to reproduce.

**EffectRelay advantages:**
- Typed sealed hierarchy (`ShowToastEffect`, `SessionExpiredEffect` …) — the
  Dart compiler enforces exhaustive handling.
- Scoped to one Cubit → one Page relationship: no cross-feature bleed.
- `drainBufferedEffects()` replays effects that arrived before the subscriber
  attached (e.g. during `initState`), preventing silent effect loss on first frame.
- `if (!mounted)` guard in `BasePageState.handleBaseEffect` prevents post-dispose crashes.

**Trade-off accepted:**
- EffectRelay is slightly more boilerplate than a plain EventBus for one-off
  demos. This is intentional: the ergonomics cost is small, the correctness
  benefit is large at scale.

## Alternatives considered

- `flutter_bloc` `BlocListener` for navigation — rejected because it requires
  encoding navigation intent into `DataState`, polluting the state machine.
- Direct `Navigator` calls inside Cubits — rejected because Cubits must not hold
  `BuildContext` references (memory leak, test difficulty).
