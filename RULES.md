# Coding Rules

Project coding conventions and review guidance. `analysis_options.yaml` and repository scripts enforce only a subset of these rules; the rest require code review. Check the active analyzer configuration when adding or changing a machine-enforced rule.

## 1. Language & Type Safety

- **Never use `var` or `dynamic`.** Declare an explicit type, or let strong inference apply to a `final` with an unambiguous right-hand side (e.g. `final user = await _authRepo.login();` is fine because the return type is obvious from the call).
- **Always prefer `final` over mutable locals.** Only use a non-final local when the variable is genuinely reassigned. Class fields that are set once (via constructor) are also `final`.
- **Null safety is not optional.** Model absence with `?` and handle it explicitly (`??`, `?.`, or a null check) — never use the `!` bang operator to silence the analyzer. If you find yourself reaching for `!`, the type should probably not be nullable in the first place, or you're missing a guard.
- **Use `const` constructors.** Every widget, literal, or constructor call that can be `const`, must be `const`. This includes `SizedBox`, `Icon`, `Text('literal')`, `EdgeInsets.all(...)`, empty state widgets, and entire subtrees when every child is itself const-constructible.

## 2. Error Handling

- **Domain Purity:** The domain layer (`core_domain`) MUST NOT have any dependencies on external frameworks (e.g. Flutter, Firebase, Dio).
- **Expected failures:** Represent expected operational failures with `Result.failure(AppFailure)` at the repository boundary. Preserve enough context for callers to handle the failure.
- **Data Sources:** Convert transport and persistence failures into the typed exceptions used by the shared error layer. Do not silently convert programming errors into successful results.
- **Repositories:** Use the shared repository helpers where they match the operation; keep mapping behavior explicit and testable.
- **Use Cases:** Usually forward or compose `Result<T>`. Add error translation only when the use case owns that policy.
- **Cubits:** Prefer `requestResult()` (from `BaseCubit`) for standard `Result<T>` requests. Catch locally only to translate a specific recoverable condition or cancellation.
  - Example: `await requestResult(request: () => _useCase.execute());`

## 3. State Management (Cubit + Effect Relay)

- **Scope Cubits to state ownership.** A Cubit should depend on use cases or stable domain contracts, not on Flutter widgets or data sources.
- **Use `BaseCubit<T>`.** It handles loading/success/error states implicitly via `DataState<T>`. Do not reinvent loading booleans or error string fields in your state.
- **One-off UI Events:** Use `EffectRelay` (mixed into `BaseCubit`). Dispatch effects (e.g., `ShowToastEffect`, `NavigationEffect`) for actions that should only happen once and not be replayed on UI rebuilds.
  - **Rule:** Never call `Navigator` from a Cubit. Use `navigateTo()` from `EffectRelay`.

## 4. Widget Extraction & UI Structure

- **Keep page composition focused.** A `Page` should provide dependencies and delegate business decisions to presentation logic. Small UI-specific decisions may remain in widgets.
- **Extract the visual tree:** Put the actual visual tree into a private `_<Name>View` `StatelessWidget`. Pages never inline a large `build` method with cubit-wiring and layout mixed together.
- **Trigger side effects:** Trigger initial data loads inside `BlocProvider.create` (e.g., `create: (_) => getIt<MyCubit>()..init()`), not in `initState`/`build`, to keep the widget itself stateless where possible.

## 5. Naming Conventions

- **Classes/types:** `UpperCamelCase`.
  - Cubits: `<Feature>Cubit` (`LoginCubit`, `HomeCubit`).
  - Use Cases: Verb phrase, one class per file (`LoginUseCase`, `GetHomeDataUseCase`).
- **Files:** `snake_case.dart` matching the primary class inside (`login_cubit.dart` -> `LoginCubit`).
- **Private widgets/members:** Prefix with `_` (`_HomeView`, `_messageFor`).
- **Booleans:** Read as a predicate (`isConnected`, `isAuthenticated`). Never prefix with `get` or suffix with `Flag`.
- **Interfaces vs implementations:**
  - Interfaces: `I<Name>` (`IAuthRepository`).
  - Concrete classes: `<Name>Impl` (`AuthRepositoryImpl`).

## 6. Package Boundaries & Architecture

- **Strict isolation (Clean Architecture):** Features must NOT import from another feature's `data/` or `presentation/` layers. The router composes features — features don't know about each other.
- **Domain Layer:** The `domain` folder within any feature or `core_domain` MUST remain absolutely pure. It cannot contain UI (Flutter imports) or Infrastructure (Dio, Firebase, Drift) dependencies.
- **Dependency direction inside a feature:** `domain/` holds the models, the repository interfaces and the use cases, and imports nothing from its own `data/` or `presentation/`. `data/` implements `domain/`'s interfaces. Enforced by `melos run check:architecture` (Rule 5), also on the packages the feature bricks generate (`check:scaffold`).
- **Shared code:** Put shared models or interfaces in `core_domain`. Put shared UI components in `flutter_base_ui`.

## 7. Dependency Injection

- **Use annotations:** Use `@injectable`, `@lazySingleton`, or `@factory`.
- **Never manually register:** Do not use manual `getIt.register...` calls.
- **Per-page vs Global:** Use `@injectable` (or `@factory`) for page-level Cubits. Use `@lazySingleton` for global state (e.g., `AuthenticationCubit`).
- **Code Gen:** Run `melos run gen` after adding or changing any DI annotations.

## 8. Networking & Security

- **Network Client:** Always use `RestClient` (Dio) in `packages/core/core_network/lib/`. Do not create raw `Dio` instances unless strictly necessary for external/unpinned hosts (use `getDio(customUrl:)` instead).
- **Security:** Do not disable SSL Pinning. Handle `SecurityFailure` strictly.
- **Configuration:** Use local `.env` files and Envied for client build configuration only. Obfuscation does not make values secret. Never put server credentials, private signing keys, or other secrets in a mobile app or its environment files.

## 9. Logging

- **No `print()`.** Use `Log.d()`, `Log.i()`, `Log.w()`, or `Log.e()` from `flutter_base_core/utils/log_util.dart`.
- The analyzer enforces this (`avoid_print: true`).

## 10. Imports & File Structure

- **Package imports:** Always use full `package:flutter_base/...` or `package:feature_X/...` imports for cross-directory project code (not relative `../../` imports).
- **One public class per file.**
- **Code Gen:** Use `part` / `part of` only for generated Freezed/`json_serializable` output (`*.freezed.dart`, `*.g.dart`). Never hand-edit a generated file.

## 11. Testing & CI/CD

- **Mirror `lib/`:** Test files must mirror the `lib/` directory structure.
- **Mocking:** Mock only one layer down (e.g., mock the Repository when testing a Use Case).
- **Cubit Tests:** Use `bloc_test` for testing Cubits.
- **CI/CD:** Run `melos run gen` to regenerate code, and `melos run analyze` to check for lint errors before pushing.
- **Always run melos through `fvm exec`.** `.fvmrc` pins Flutter 3.44.9 and CI installs that same version, but the melos scripts invoke bare `flutter` (the CI runner has no fvm), so a local run silently uses whatever Flutter is on your PATH. On a mismatched version golden tests render differently and fail locally while CI is green, or pass locally and fail CI:
  ```bash
  fvm exec dart run melos run test:goldens   # matches CI
  melos run test:goldens                     # uses your system Flutter
  ```
- **Regenerate goldens with the pinned SDK:** `fvm exec dart run melos run update:goldens`. Goldens generated on another version will not match CI. On a Mac this redraws only `goldens/macos`; `goldens/ci` is drawn on Linux, because rounded edges differ by a few pixels: push the branch, run the workflow **Update golden images** on it, and commit the images from its artifact (`gh run download -n goldens`).
- **The codegen dependency cluster is already at its maximum; don't re-chase it.** On Flutter 3.44.9 (Dart 3.12.2) `injectable_generator` 3.x, `drift_dev` 2.35, `build_runner` 2.16 and `source_gen` 4.3 are all unreachable, and the chain is interlocking rather than one stubborn package. Measured, in order:
  - custom_lint is gone: `custom_lint_builder` 0.8.1, its newest release, only supports `analyzer ^8.0.0`, which blocked `drift_dev` >= 2.32 and so `sqlite3` 3.x. `packages/flutter_base_lints` is now an `analysis_server_plugin` plugin, enabled in the root `analysis_options.yaml`, with its own resolution outside the workspace. The workspace now resolves `analyzer` 10.2, `drift` 2.34 and `drift_dev` 2.34.
  - With custom_lint removed, `drift_dev` 2.35 is still blocked: `glados` (property-based tests in `core_network_api`) conflicts with it over `test_api`.
  - `injectable_generator` 3.x hits the same analyzer ceiling, and with custom_lint removed the blocker moves to `freezed` 3.2.3, which pins the analyzer <10 line itself.
  - `freezed` 4.x would lift that, but requires Dart 3.13 — i.e. Flutter 3.47.x, which is blocked by the asset regression above.
  - `equatable` 3.0 is blocked separately by `alchemist` 0.14.0 (`equatable ^2.0.3`), which is the entire golden-test setup.
  Net: the one change that unlocks the cluster is Flutter fixing the 3.47 pub-workspace asset bug (or `flutter_base_ui` no longer owning `assets:`). Everything else trades away glados or alchemist for a minor version bump.
- **Database encryption comes from `package:sqlite3` 3.x, not `sqlcipher_flutter_libs`.** That package is discontinued (`0.7.0+eol`, "update to version 3.x of package:sqlite3 instead"). `sqlite3` 3.x bundles SQLite through a native-assets hook, configured once in the root `pubspec.yaml` under `hooks: user_defines: sqlite3:`.
  - On Flutter 3.44.x the build uses `source: sqlite3mc` (SQLite3 Multiple Ciphers). `applyDatabaseKey` in `app_database.dart` sets `cipher = 'sqlcipher'` and `legacy = 4` before the key, so files keep the SQLCipher 4 format that `sqlcipher_flutter_libs` wrote. Never key the database with `PRAGMA key` alone: that silently uses sqlite3mc's default scheme instead.
  - The SQLCipher build itself (`source: sqlcipher`) needs `sqlite3` >= 3.6, which needs `hooks` >= 2.1 and therefore `meta` >= 1.19. Flutter 3.44.9 pins `meta` 1.18.0, so it is out of reach until the Flutter upgrade below. When it is reachable, switching only changes the `source:` line and drops the two config pragmas; existing files stay readable either way.
  - `openEncryptedConnection` refuses to open (`DatabaseEncryptionUnavailableException`) when the loaded library has no encryption, because Dart can fall back to the system's plain SQLite if the bundled library fails to load. The guard runs before the corruption-recovery block, so it never deletes the file.
  - `open_encrypted_connection_test.dart` checks all of this against the real bundled library. Keep it.

- **Do not upgrade past Flutter 3.44.x yet.** Flutter 3.47.x cannot build a complete test asset bundle for a library package in a pub workspace that declares its own `assets:` — which is `flutter_base_ui`. Running `flutter test` inside the package loses the framework's assets (`shaders/ink_sparkle.frag`, so every tap on a Material button throws; `fonts/MaterialIcons-Regular.otf`, so Alchemist's `loadFonts` throws); running it from the workspace root instead loses the package's own `assets/icons/*.svg`. There is no invocation that gets both. Verified on 3.47.6: the same tests pass on 3.44.9, pass in `flutter_base_app`, and pass in a standalone non-workspace package, so it is an upstream workspace regression rather than anything in this repo. Note also that the newest `very_good_analysis` and `cached_network_image` require Dart 3.13 (Flutter 3.47.x), so "all dependencies latest" and "Flutter ≤ 3.44" cannot both hold.
- **Never commit `test/**/failures/`.** Those PNGs are Alchemist's per-run failure output, not source; they are gitignored.

## 12. Accessibility (a11y)

CI checks part of this. `accessibility_test.dart` in `flutter_base_runtime` opens the app's real screens, and `component_accessibility_test.dart` in `flutter_base_ui` opens each shared component, in both themes, at normal and 200% text size on a 360-wide phone. They fail on an overflow, unreadable text, a tap target under 48x48 or one without a name. **Add a new screen or component to those lists.** They do not replace trying the app with TalkBack and VoiceOver: no test checks that the reading order makes sense.

- **Icon-only buttons must set `semanticLabel`.** `BaseButton.iconOnly` (and its `PrimaryIconButton`/`SecondaryIconButton`/`DestructiveIconButton`/`GhostIconButton`/`OutlineIconButton` convenience wrappers) accept a `semanticLabel` param — always pass one. An icon with no visible text has no accessible name otherwise, and a screen reader will announce it as an unlabeled button or nothing at all.
- **Custom-drawn widgets need explicit `Semantics`.** Anything built from `CustomPainter`, `GestureDetector` directly, or a bare `Container`/`Stack` with no underlying Material widget gets no semantics for free — wrap it (`Semantics(button: true, label: '...', ...)` or `ExcludeSemantics` for purely decorative elements).
- **Don't double-announce.** When wrapping a widget that already has its own semantics (an `Icon` inside an `ElevatedButton`, for instance) with an explicit label, set `excludeSemantics: true` on the wrapping `Semantics` so screen readers get one clean announcement instead of two.
- **Test what a screen reader would hear**, not just that a widget renders: `tester.getSemantics(finder)` and `find.bySemanticsLabel(...)` in widget tests (see `base_button_test.dart`'s `Accessibility (A11Y)` group for the pattern).
- **WCAG 2.1 AA color contrast** (4.5:1) is checked for every theme colour pair in `contrast_test.dart`. For text on a colour that is not fixed (a brand colour, a colour from the server) use `AppThemeData.readableOn(background)` or `theme.onPrimaryColor`, never a fixed white.
