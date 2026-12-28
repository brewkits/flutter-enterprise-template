# feature_{{feature_name.snakeCase()}}

The {{feature_name.pascalCase()}} feature: one list screen at `/{{feature_name.paramCase()}}`, loaded from `GET /v1/{{feature_name.snakeCase()}}`.

| Layer | File |
|---|---|
| Model | `lib/domain/models/{{feature_name.snakeCase()}}_item.dart` |
| API | `lib/data/remote/{{feature_name.snakeCase()}}_remote_data_source.dart` |
| Repository (interface) | `lib/domain/repositories/{{feature_name.snakeCase()}}_repository.dart` |
| Repository (implementation) | `lib/data/repository/{{feature_name.snakeCase()}}_repository.dart` |
| Use case | `lib/domain/use_cases/get_{{feature_name.snakeCase()}}_items_use_case.dart` |
| State | `lib/presentation/{{feature_name.snakeCase()}}_cubit.dart` |
| Page | `lib/presentation/{{feature_name.snakeCase()}}_page.dart` |
| Route | `lib/router/{{feature_name.snakeCase()}}_routes.dart` |

## Add it to an app

```dart
import 'package:feature_{{feature_name.snakeCase()}}/feature_{{feature_name.snakeCase()}}.dart';

AppExtensions(
  registerDependencies: register{{feature_name.pascalCase()}}Feature,
  routes: {{feature_name.camelCase()}}Routes,
)
```

After changing an `@injectable` class, run `melos run gen`.
