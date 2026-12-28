# Contributing

Thanks for helping. This page is the short version; the details live in the
linked documents.

## Set up

1. Install [FVM](https://fvm.app) and the Flutter version pinned in `.fvmrc`.
   Run every Melos script through it (`fvm exec dart run melos run <script>`):
   a different Flutter renders goldens differently.
2. `bash tools/setup_env.sh` creates local environment files from the
   placeholders. Never commit real ones.
3. `fvm exec dart run melos run boot`, then `fvm exec dart run melos run gen`
   (code generation always runs for the whole workspace).
4. Optional: `lefthook install` for the pre-commit checks (analysis and a
   secret scan).

More: [documentation index](doc/INDEX.md).

## Make a change

- Follow [RULES.md](RULES.md). Features talk to each other only through
  public contracts (`melos run check:architecture`).
- Add a test that fails without your change. Bugs fixed for 1.0.0 each came
  with one.
- A change to a package's public API updates its snapshot
  (`melos run api:update`) and follows ADR-016's version rules.
- User-facing text goes through l10n (en, ja, vi).
- An architectural decision gets a record in [doc/adr](doc/adr/README.md).
- Note user-visible or security-relevant changes in `CHANGELOG.md` under the
  unreleased version.

## Before opening a pull request

```sh
fvm exec dart run melos run analyze
fvm exec dart run melos run ci:test
fvm exec dart run melos run check:coverage   # floor 85%, only goes up
fvm exec dart run melos run test:goldens
fvm exec dart run melos run check:api
```

Commits follow [Conventional Commits](https://www.conventionalcommits.org)
(`commitlint.config.js`). The pull request template lists the rest.

## Reporting

Bugs and ideas: open an issue with one of the templates. Security problems:
see [SECURITY.md](SECURITY.md). Do not open a public issue for those.

Please follow the [code of conduct](CODE_OF_CONDUCT.md).
