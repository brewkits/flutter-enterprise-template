# ADR-003: BaseCubit.withInitialData() instead of emit() in constructor

**Status:** Accepted  
**Date:** 2026-04-13

## Context

Some Cubits need to start with pre-loaded data (e.g. `ThemeCubit` that
initialises with the stored theme before the first rebuild). The naive
approach is:

```dart
// ANTI-PATTERN — never do this
class ThemeCubit extends BaseCubit<AppTheme> {
  ThemeCubit() : super(DataState.initial()) {
    emit(DataState.success(storedTheme)); // ← crash in some BLoC versions
  }
}
```

Calling `emit()` in the constructor body is explicitly documented as unsupported
in `package:bloc`. The Cubit's internal stream has not been fully initialised,
so the emitted state may be lost or cause a `StateError`.

## Decision

`BaseCubit` provides a second constructor:

```dart
BaseCubit.withInitialData(T initialData)
    : super(DataState.success(initialData));
```

The initial data is passed to the `Cubit` super-constructor, which is the only
safe way to set a non-`initial` starting state.

## Consequences

- Subclasses that start with data call `BaseCubit.withInitialData(value)`.
- Subclasses that load data on demand call `BaseCubit()` (starts with
  `DataState.initial()`).
- No `emit()` calls in constructor bodies anywhere in the codebase.
- The pattern is enforced by convention; a lint rule for "no emit in
  constructor" is on the roadmap but not yet available in `very_good_analysis`.

## Usage example

```dart
class ThemeCubit extends BaseCubit<AppTheme> {
  ThemeCubit(AppTheme initialTheme) : super.withInitialData(initialTheme);
}
```
