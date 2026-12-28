import 'package:core_domain/core_domain.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/models/{{feature_name.snakeCase()}}_item.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/repositories/{{feature_name.snakeCase()}}_repository.dart';
import 'package:injectable/injectable.dart';

@injectable
class Get{{feature_name.pascalCase()}}ItemsUseCase {
  const Get{{feature_name.pascalCase()}}ItemsUseCase(this._repository);

  final {{feature_name.pascalCase()}}Repository _repository;

  Future<Result<List<{{feature_name.pascalCase()}}Item>>> call() => _repository.getItems();
}
