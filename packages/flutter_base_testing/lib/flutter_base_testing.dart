/// Fakes for tests of an app or a feature built on flutter_base. Add the
/// package under `dev_dependencies`.
///
/// ```dart
/// final storage = InMemoryLocalStorage();
/// final client = StubRestClient.json({'/v1/orders': {'data': []}});
/// final source = OrdersRemoteDataSourceImpl(client);
/// ```
library;

export 'src/fake_connectivity.dart';
export 'src/in_memory_local_storage.dart';
export 'src/recording_analytics_service.dart';
export 'src/stub_rest_client.dart';
