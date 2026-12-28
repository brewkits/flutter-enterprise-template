import 'package:core_domain/core_domain.dart';
import 'package:core_network_api/base_repository.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/models/{{feature_name.snakeCase()}}_item.dart';
import 'package:feature_{{feature_name.snakeCase()}}/data/remote/{{feature_name.snakeCase()}}_remote_data_source.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/repositories/{{feature_name.snakeCase()}}_repository.dart';
import 'package:injectable/injectable.dart';

/// Wraps every call in `executeApi`, which turns whatever is thrown into
/// an `AppFailure` with a stable code. No try/catch here (see RULES.md).
@LazySingleton(as: {{feature_name.pascalCase()}}Repository)
class {{feature_name.pascalCase()}}RepositoryImpl extends BaseRepository implements {{feature_name.pascalCase()}}Repository {
  {{feature_name.pascalCase()}}RepositoryImpl(this._remoteDataSource);

  final {{feature_name.pascalCase()}}RemoteDataSource _remoteDataSource;

  @override
  Future<Result<List<{{feature_name.pascalCase()}}Item>>> getItems() => executeApi(_remoteDataSource.fetchItems);
}
