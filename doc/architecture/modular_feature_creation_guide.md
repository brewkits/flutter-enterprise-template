# Create a Feature Package

Feature packages live under `packages/features/`. Generate one with the
repository's script; it uses the bricks in `tools/bricks/`.

## Workflow

1. From the repository root, run
   `dart run tools/create_feature.dart --name <snake_case_name>`.
   Add `--app <app folder>` to add the package to that app's pubspec, and
   `--template feature_simple` for a page and route with no data layer.
2. The script makes `packages/features/feature_<name>`, adds it to
   `workspace:` in the root `pubspec.yaml`, runs `dart pub get` and code
   generation, and prints the `AppExtensions` lines for the app.
3. Add those lines to the app's `AppExtensions`:
   `registerDependencies: register<Name>Feature` and `routes: [...<name>Routes]`.
   The base app is not edited.
4. Replace the sample item, endpoint and page with the feature's own, keeping
   the tests passing.
5. Run `melos run gen` after changing `@injectable` or `@freezed` classes, then
   `flutter analyze` and `flutter test` in the package.
6. Run `melos run api:update` and commit `api/`: the new package's public API
   joins the snapshot that CI checks (ADR-016).

Code generation runs over the whole workspace. In a pub workspace,
build_runner with `--build-filter`, or run inside one package, deletes the
generated files of every other package.

## What the `feature` brick makes

```text
feature_<name>/
  pubspec.yaml
  README.md
  lib/
    feature_<name>.dart   # exports register<Name>Feature and the routes
    data/                 # model, remote data source, repository
    domain/use_cases/     # one use case
    presentation/         # cubit (BaseCubit + DataState) and page
    di/                   # injectable micro-package and register<Name>Feature
    router/               # path constant and routes
  test/                   # data source, repository, cubits, registration
```

The data source extends `BaseRemoteDataSource`, so it reads responses
through the app's `ResponseEnvelope`. The repository uses `executeApi`, so
errors become `Failure`s with stable codes (ADR-014).

Use only the layers the feature needs. Delete a layer rather than keep it
empty.

## Integration points

An app composes features through `AppExtensions`; the base app's router and
DI are not edited. Shared UI belongs in `packages/flutter_base_ui`; shared
contracts or infrastructure belong in an appropriate shared package. Do not
import another feature's private implementation (`melos run
check:architecture` enforces this).

## Keeping the bricks working

`melos run check:scaffold` generates a package from each brick and runs
`flutter analyze --fatal-infos` and `flutter test` on it, then removes it. CI
runs it, so a change to the base that breaks the bricks fails the build.

## Before submitting

- Add tests for the feature's behavior and error cases.
- Run generation after changing annotations or package registrations.
- Review platform configuration and localization if the feature adds resources or user-visible strings.
