## Summary
<!-- What changes and why. Link the issue. -->

## Type
- [ ] fix  - [ ] feat  - [ ] refactor  - [ ] test  - [ ] docs  - [ ] ci/chore

## Checklist
- [ ] **No secrets**: no `.env.*`, `google-services.json`, keystores or tokens added
- [ ] User-facing text goes through l10n (en/ja/vi) — no hardcoded strings in cubits/pages
- [ ] Architecture rules in `RULES.md` respected (`melos run check:architecture` passes)
- [ ] Tests added/updated; `melos run analyze` and `melos run ci:test` pass with the pinned SDK (`fvm exec`)
- [ ] Generated code refreshed (`melos run gen`) if annotations changed; goldens regenerated with the pinned SDK if UI changed (`goldens/ci` by the workflow "Update golden images")
- [ ] Icon-only controls have a tooltip / `semanticLabel`
- [ ] `CHANGELOG.md` updated under **[Unreleased]** for user-visible or security-relevant changes

## Risk & rollout
<!-- Migration steps, feature flags, rollback plan. -->
