import 'package:feature_{{feature_name.snakeCase()}}/presentation/{{feature_name.snakeCase()}}_cubit.dart';
import 'package:feature_{{feature_name.snakeCase()}}/presentation/{{feature_name.snakeCase()}}_page.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

const {{feature_name.camelCase()}}Path = '/{{feature_name.paramCase()}}';

/// Added to an app with `AppExtensions(routes: {{feature_name.camelCase()}}Routes)`.
final List<RouteBase> {{feature_name.camelCase()}}Routes = [
  GoRoute(
    path: {{feature_name.camelCase()}}Path,
    builder: (context, state) => {{feature_name.pascalCase()}}Page(cubit: GetIt.instance.get<{{feature_name.pascalCase()}}Cubit>()),
  ),
];
