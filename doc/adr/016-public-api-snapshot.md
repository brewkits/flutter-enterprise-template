# ADR-016: Public API snapshot and version rules

## Status

Accepted, 2026-12-23.

## Context

Apps depend on the base's packages, and most of a package's files are
importable: `flutter_base_core` alone has about 190 public libraries. Nothing
showed when a change removed or renamed one, so an app could break on an
update that looked minor.

## Decision

- `api/<package>.txt` records each base package's public API: its public
  libraries (files under `lib/` outside `lib/src/`, generated files left out)
  and the public top-level names each declares. Members are not recorded.
- `melos run check:api` (in CI) fails when the code and the snapshot differ.
  `melos run api:update` rewrites the snapshot, so every API change shows up
  as a diff of `api/` in review.
- Version rules for a package: a removed or renamed line is breaking and
  needs a major version; an added line needs a minor version; no change in
  `api/` allows a patch.
- New packages put their implementation under `lib/src/` and export what
  apps use from one library (the integration packages do). Existing packages
  keep their paths, because moving them would break every app; files that
  apps should not use move to `lib/src/` one at a time, as a breaking change.

## Consequences

- An accidental removal from a package's public API fails CI.
- A rename inside a class, or a changed signature, is not caught: the
  snapshot holds top-level names only. A full API diff needs the analyzer
  and is left for the release phase.
- A new feature package needs `melos run api:update` before its PR passes.
