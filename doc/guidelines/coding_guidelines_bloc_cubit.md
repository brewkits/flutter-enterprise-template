# BLoC and Cubit Guidelines

Use these conventions when adding presentation logic. Follow nearby feature code when it differs; update the relevant ADR when changing a project-wide decision.

## Choose Cubit or BLoC

Use a Cubit when callers invoke a small set of explicit operations and the state transitions are straightforward. Use a BLoC when incoming events need transformation or concurrency policies such as debounce, restartable, sequential, or droppable handling.

Do not choose based on a fixed percentage. Keep the abstraction no more complex than the behavior requires.

## Keep responsibilities clear

- Keep widgets responsible for rendering and forwarding user actions.
- Keep Cubit/BLoC classes responsible for coordinating presentation state and use cases.
- Put business rules in domain logic or use cases, and data access in repositories or data sources.
- Pass values and interfaces into presentation logic; do not pass `BuildContext` into a Cubit or BLoC.
- Prefer immutable state and typed results.
- Close streams, subscriptions, timers, and other owned resources when their owner closes.

## Handle state and one-time effects

Use state for durable screen data such as loading, content, and errors. Use the existing effect relay for one-time actions such as navigation, a toast, or a dialog. Ensure each effect has a single listener and that listeners are removed with the page lifecycle.

## Handle asynchronous work

- Make concurrency behavior explicit when duplicate or overlapping events matter.
- Ignore or cancel stale responses where the feature requires latest-request-wins behavior.
- Check that the Cubit/BLoC is still open before emitting after asynchronous work.
- Map expected failures to typed results or presentation state; do not leak uncaught exceptions into widgets.
- Keep expensive computation off the UI isolate only when profiling or workload characteristics justify it.

## Avoid feature coupling

Features should depend on stable contracts and shared core packages. Do not import another feature's implementation details. Promote genuinely shared behavior to an appropriate shared package rather than creating dependencies between feature internals.

Work in the files needed for the change. Package boundaries reduce coupling but do not guarantee that parallel changes will avoid merge conflicts; shared manifests, routes, and DI configuration may still conflict.

## Testing expectations

- Test state transitions and emitted effects for presentation logic.
- Cover loading, success, expected failure, cancellation, and stale-response behavior when relevant.
- Keep tests deterministic by controlling asynchronous dependencies and avoiding real network calls.
- Run the package checks and the repository checks required by CI before submitting a change.

## Further reading

- [Architecture overview](../architecture/architecture_deep_dive.md)
- [Security and privacy](../audits/security_and_privacy.md)
- [Networking and mock services](../architecture/networking_and_mocking.md)
