import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:feature_cockpit/domain/cockpit_models.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:injectable/injectable.dart';

/// Talks to the mock server's control plane (`/__*`): switches faults on and
/// off and reads its state. Same host as the app's API, but a bare Dio: the
/// control plane needs no auth or signing, and its calls must not go through
/// the app's retry, circuit breaker or offline queue.
///
/// Only registered in non-production builds (see the demo app), and only
/// useful against `tools/mock_server`; a real backend answers 404.
abstract class MockControlClient {
  Future<void> apply(Map<String, dynamic> chaos);

  Future<ServerSnapshot> snapshot();
}

@LazySingleton(as: MockControlClient)
class DioMockControlClient implements MockControlClient {
  DioMockControlClient(IRestClient client)
    : _dio = Dio(
        BaseOptions(
          // Only the host is read: the control plane is not part of the
          // API, so it gets a bare Dio without the API's interceptors.
          // ignore: no_direct_dio_in_feature
          baseUrl: client.getDio().options.baseUrl,
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
        ),
      );

  @visibleForTesting
  DioMockControlClient.withDio(this._dio);

  final Dio _dio;

  @override
  Future<void> apply(Map<String, dynamic> chaos) async {
    await _dio.post<dynamic>('/__chaos', data: chaos);
  }

  @override
  Future<ServerSnapshot> snapshot() async {
    final results = await Future.wait([
      _dio.get<Map<String, dynamic>>('/__chaos'),
      _dio.get<Map<String, dynamic>>('/__stats'),
      _dio.get<Map<String, dynamic>>('/__state'),
    ]);
    Map<String, dynamic> data(Response<Map<String, dynamic>> r) =>
        r.data?['data'] as Map<String, dynamic>? ?? const {};
    Map<String, int> ints(Object? m) => {
      for (final e in (m as Map? ?? const {}).entries) '${e.key}': (e.value as num).toInt(),
    };
    final state = data(results[2]);
    return ServerSnapshot(
      chaos: _active(data(results[0])),
      stats: data(results[1]),
      totals: ints(state['totals_by_currency']),
      initialTotals: ints(state['initial_totals_by_currency']),
    );
  }

  /// Leaves out faults at their "off" value, so the cockpit lists only what
  /// is switched on.
  static Map<String, Object?> _active(Map<String, dynamic> chaos) => {
    for (final e in chaos.entries)
      if (!_off(e.key, e.value)) e.key: e.value,
  };

  static bool _off(String key, Object? v) => switch (key) {
    'fail_status' => true,
    'reject_status' => true,
    'seed' => true,
    _ => v == null || v == 0 || v == 0.0 || v == false,
  };
}
