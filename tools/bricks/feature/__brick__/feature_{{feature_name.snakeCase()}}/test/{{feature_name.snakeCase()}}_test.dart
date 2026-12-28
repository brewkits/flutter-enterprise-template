import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/models/{{feature_name.snakeCase()}}_item.dart';
import 'package:feature_{{feature_name.snakeCase()}}/data/remote/{{feature_name.snakeCase()}}_remote_data_source.dart';
import 'package:feature_{{feature_name.snakeCase()}}/data/repository/{{feature_name.snakeCase()}}_repository.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/use_cases/get_{{feature_name.snakeCase()}}_items_use_case.dart';
import 'package:feature_{{feature_name.snakeCase()}}/feature_{{feature_name.snakeCase()}}.dart';
import 'package:feature_{{feature_name.snakeCase()}}/presentation/{{feature_name.snakeCase()}}_cubit.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

class _MockUseCase extends Mock implements Get{{feature_name.pascalCase()}}ItemsUseCase {}

class _FakeDataSource implements {{feature_name.pascalCase()}}RemoteDataSource {
  _FakeDataSource(this.result);
  final Future<List<{{feature_name.pascalCase()}}Item>> Function() result;
  @override
  Future<List<{{feature_name.pascalCase()}}Item>> fetchItems() => result();
}

/// A REST client that answers every request with [body], so the real data
/// source runs (from flutter_base_testing).
StubRestClient _stubClient(Object? body) =>
    StubRestClient((request) => Response<dynamic>(requestOptions: request, statusCode: 200, data: body));

void main() {
  const items = [{{feature_name.pascalCase()}}Item(id: '1', title: 'First')];

  group('{{feature_name.pascalCase()}}RemoteDataSource', () {
    test('reads the items from the {data, error} envelope', () async {
      final source = {{feature_name.pascalCase()}}RemoteDataSourceImpl(_stubClient({
        'data': [
          {'id': 1, 'title': 'First'},
        ],
      }));
      expect(await source.fetchItems(), items);
    });
  });

  group('{{feature_name.pascalCase()}}Repository', () {
    test('wraps the items in a success', () async {
      final repository = {{feature_name.pascalCase()}}RepositoryImpl(_FakeDataSource(() async => items));
      expect((await repository.getItems()).isSuccess, isTrue);
    });

    test('turns a thrown error into a failure', () async {
      final repository = {{feature_name.pascalCase()}}RepositoryImpl(_FakeDataSource(() async => throw StateError('boom')));
      expect((await repository.getItems()).isFailure, isTrue);
    });
  });

  group('{{feature_name.pascalCase()}}Cubit', () {
    late _MockUseCase useCase;

    setUp(() => useCase = _MockUseCase());

    blocTest<{{feature_name.pascalCase()}}Cubit, DataState<List<{{feature_name.pascalCase()}}Item>>>(
      'emits loading then the items',
      build: () {
        when(useCase.call).thenAnswer((_) async => const Result.success(items));
        return {{feature_name.pascalCase()}}Cubit(useCase);
      },
      act: (cubit) => cubit.load(),
      expect: () => [const DataState<List<{{feature_name.pascalCase()}}Item>>.loading(), const DataState<List<{{feature_name.pascalCase()}}Item>>.success(items)],
    );

    blocTest<{{feature_name.pascalCase()}}Cubit, DataState<List<{{feature_name.pascalCase()}}Item>>>(
      'emits empty when there are no items',
      build: () {
        when(useCase.call).thenAnswer((_) async => const Result.success(<{{feature_name.pascalCase()}}Item>[]));
        return {{feature_name.pascalCase()}}Cubit(useCase);
      },
      act: (cubit) => cubit.load(),
      expect: () => [const DataState<List<{{feature_name.pascalCase()}}Item>>.loading(), const DataState<List<{{feature_name.pascalCase()}}Item>>.empty()],
    );

    blocTest<{{feature_name.pascalCase()}}Cubit, DataState<List<{{feature_name.pascalCase()}}Item>>>(
      'emits an error with the failure code',
      build: () {
        when(useCase.call).thenAnswer((_) async => const Result.failure(NetworkFailure()));
        return {{feature_name.pascalCase()}}Cubit(useCase);
      },
      act: (cubit) => cubit.load(),
      expect: () => [
        const DataState<List<{{feature_name.pascalCase()}}Item>>.loading(),
        isA<DataState<List<{{feature_name.pascalCase()}}Item>>>().having(
          (s) => s.maybeMap(error: (e) => e.error.apiCode, orElse: () => null),
          'code',
          ApiCode.networkError,
        ),
      ],
    );
  });

  test('register{{feature_name.pascalCase()}}Feature registers everything the page needs', () async {
    final di = GetIt.asNewInstance()..registerSingleton<IRestClient>(_stubClient({'data': <Object>[]}));
    await register{{feature_name.pascalCase()}}Feature(di);
    expect(di.get<{{feature_name.pascalCase()}}Cubit>(), isA<{{feature_name.pascalCase()}}Cubit>());
    expect({{feature_name.camelCase()}}Routes, isNotEmpty);
  });
}
