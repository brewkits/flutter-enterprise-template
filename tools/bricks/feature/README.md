# feature

A feature package with every layer, ready to run and tested:
model, remote data source (through `BaseRemoteDataSource`), repository
(`executeApi`), use case, cubit (`BaseCubit`), page (`BasePageState`), route
and an injectable micro-package module.

Use it through `tools/create_feature.dart`, which also adds the package to
the workspace and generates its DI module:

```sh
dart run tools/create_feature.dart --name user_profile
```

or with Mason, from `packages/features/`:

```sh
mason make feature --feature_name user_profile
```

`feature_simple` makes a UI-only screen with no data layer.
