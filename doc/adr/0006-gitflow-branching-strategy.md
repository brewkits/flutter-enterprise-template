# ADR-0006: Use short-lived branches and reviewed pull requests

**Status:** Accepted
**Date:** 2026-04-09

## Context

Changes need review and automated checks before they are incorporated into the default branch. Long-lived branches increase integration cost and make it harder to identify the source of regressions.

## Decision

Use short-lived topic branches and pull requests. Require the repository's configured CI checks before merging. Release branches or tags may be used when a release needs stabilization; the exact flow is configured in CI and repository settings.

## Consequences

- Pull requests provide a place for review and status checks.
- Branch protection must be configured in the hosting service; a local Git convention cannot enforce it.
- Keep branch names and commit subjects descriptive. Do not place credentials or personal data in commit metadata.

## References

- [`commitlint.config.js`](../../commitlint.config.js)
- [GitHub Actions workflows](../../.github/workflows/)
