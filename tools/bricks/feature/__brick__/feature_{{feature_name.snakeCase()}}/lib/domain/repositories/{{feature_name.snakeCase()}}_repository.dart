import 'package:core_domain/core_domain.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/models/{{feature_name.snakeCase()}}_item.dart';

/// What the feature needs, wherever the data lives. The data layer
/// implements it ({{feature_name.pascalCase()}}RepositoryImpl); domain/ never imports data/
/// (tools/enforce_architecture.dart, Rule 5).
abstract class {{feature_name.pascalCase()}}Repository {
  Future<Result<List<{{feature_name.pascalCase()}}Item>>> getItems();
}
