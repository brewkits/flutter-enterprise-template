import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/models/{{feature_name.snakeCase()}}_item.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/use_cases/get_{{feature_name.snakeCase()}}_items_use_case.dart';
import 'package:injectable/injectable.dart';

/// `requestResult` emits loading, then success or an error with a code the
/// page translates. An empty list shows the empty state.
@injectable
class {{feature_name.pascalCase()}}Cubit extends BaseCubit<List<{{feature_name.pascalCase()}}Item>> {
  {{feature_name.pascalCase()}}Cubit(this._getItems) : super();

  final Get{{feature_name.pascalCase()}}ItemsUseCase _getItems;

  Future<void> load() => requestResult(
    request: _getItems.call,
    onSuccess: (items) => emit(items.isEmpty ? const DataState.empty() : DataState.success(items)),
  );
}
