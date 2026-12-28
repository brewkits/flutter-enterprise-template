import 'package:core_network_api/base_remote_data_source.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/models/{{feature_name.snakeCase()}}_item.dart';
import 'package:injectable/injectable.dart';

abstract class {{feature_name.pascalCase()}}RemoteDataSource {
  Future<List<{{feature_name.pascalCase()}}Item>> fetchItems();
}

/// Goes through [BaseRemoteDataSource], which applies the app's response
/// envelope and turns HTTP errors into codes the UI can translate.
@LazySingleton(as: {{feature_name.pascalCase()}}RemoteDataSource)
class {{feature_name.pascalCase()}}RemoteDataSourceImpl extends BaseRemoteDataSource implements {{feature_name.pascalCase()}}RemoteDataSource {
  {{feature_name.pascalCase()}}RemoteDataSourceImpl(super.restClient);

  static const itemsPath = '/v1/{{feature_name.snakeCase()}}';

  @override
  Future<List<{{feature_name.pascalCase()}}Item>> fetchItems() async {
    final response = await get(itemsPath);
    final data = response.data;
    final list = data is List ? data : const <Object?>[];
    return [
      for (final json in list.whereType<Map<String, dynamic>>()) {{feature_name.pascalCase()}}Item.fromJson(json),
    ];
  }
}
