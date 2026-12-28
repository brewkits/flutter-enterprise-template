# Releasing flutter_base as a library

This is the release of the **packages** that apps depend on. Building and
shipping an app (the reference app or a product) is a separate process:
[release_process.md](release_process.md).

## How apps get the packages

The packages are not on pub.dev. An app in another repository depends on
them by git tag:

```sh
dart run tools/consumer_deps.dart --ref flutter_base-v1.1.0 flutter_base_runtime flutter_base_firebase
```

prints a `dependencies:` block for the packages the app names and a
`dependency_overrides:` block that pins every flutter_base package they reach
to the same tag. The overrides are required: inside this workspace the
packages depend on each other as `name: any`, and outside it pub would look
those names up on pub.dev, where `flutter_base_core` and `flutter_base_ui`
are unrelated packages owned by someone else.

An app inside this workspace (a fork with `apps/my_app`) needs none of this:
see [new_app_on_base.md](../guides/new_app_on_base.md).

## Tags

| Tag | Points at | Used by |
|---|---|---|
| `flutter_base-v<version>` | the release tree of that version | apps, as `ref:` |
| `<package>-v<package version>` | the same commit | changelogs and tooling that track one package |

Never tag a library release `v<version>`: pushing a `v*` tag runs the
reference app's production release workflow.

## The release tree

`main` keeps generated code (`*.g.dart` and the like) out of git, but pub
cannot run `build_runner` inside its cache, so a tagged tree must contain it.
`tools/release_tree.sh <version>` creates `release/v<version>` from the
current commit with one extra commit holding the generated files. The envied
configuration in it is generated from `.env.example`, which holds
placeholders only; every app supplies its own configuration with
`AppExtensions.environment`.

## Steps

1. **Checks on `main`**, all green:
   - `melos run analyze`, `melos run ci:test`, `melos run check:coverage`
     (floor 85%), `melos run test:goldens`, the mock server tests.
   - `check:deps`, `check:lean`, `check:api`, `check:l10n`,
     `check:architecture`, `check:scaffold`, `check:ssl`.
   - `melos run check:consumer`: an app outside the workspace builds and
     passes its tests against a release tree. This is the check that catches
     an undeclared import or missing generated code.
   - CI green on GitHub.
2. **Device checks** on real Android and iOS phones for what changed since
   the last release.
3. **Changelog**: in `CHANGELOG.md`, replace `Unreleased` in the version's
   heading with the date. Bump `version:` in the pubspec of each package whose
   public API changed (ADR-016) and add its entry to that package's
   `CHANGELOG.md`.
4. **Release tree**: `tools/release_tree.sh <version>`. It prints the tag
   commands.
5. **Tag and push** (the release owner's decision): run the printed `git tag`
   commands and `git push origin release/v<version> --follow-tags`.
6. **Announce** the version with the `consumer_deps.dart` command for it.

## Fixing a release

Tags are not moved. Fix on `main` and release a patch version
(`1.0.1`), with its own release tree.
