# ADR-021: Validation rules answer with error codes

**Status:** Accepted
**Date:** 2026-12-26

## Context

`ValidationService` was described as the one place for validation rules,
but nothing used it. It returned English sentences, against the rule that
user-facing text goes through l10n. Meanwhile the code had grown three
password policies (`Validators`, `ValidationService` and an inline check
in the login form) and two email checks. A form could accept what a use
case would refuse. The login form also sent the email untrimmed even though
it validated the trimmed value.

## Decision

- **One place, codes only.** A `ValidationService` rule answers with an
  `ApiCode` in `ValidationResult.code` (`vali.*`). It never answers with
  text. The UI translates the code with `messageIn(AppLocalizations)`,
  which uses the same `textForCode` as API errors (ADR-014). A use case
  returns the code in a `BusinessFailure`, and the page shows it the same
  way.
- **The same rule in the form and in the use case.** The login form and
  `LoginUseCase` both call `ValidationService`. `Validators` is a yes/no
  shortcut over it.
- **A new password and a sign-in are different checks.**
  `ValidationService.password` is the policy for a new password: 8
  characters, an uppercase letter, a lowercase letter and a digit. Signing
  in only checks that a password is present
  (`required(..., code: ApiCode.passwordRequired)`), so accounts made under
  an older policy can still sign in.
- **A new rule needs a code with a translation.** Adding a rule means adding
  its code to `ApiCode`, a key in every `.arb`, and a line in `textForCode`.
  A test fails if any of them is missing.

## Consequences

- A feature's form and use case cannot drift apart without changing a rule
  that both of them use.
- `ValidationResult.errorMessage` (English) and `required(fieldName:)` stay,
  deprecated, for callers of 1.0.0.
