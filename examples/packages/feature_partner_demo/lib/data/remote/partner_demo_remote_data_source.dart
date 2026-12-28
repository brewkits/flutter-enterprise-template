import 'package:core_network_api/i_rest_client.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:feature_partner_demo/domain/models/partner_demo_data.dart';
import 'package:injectable/injectable.dart';

abstract class PartnerDemoRemoteDataSource {
  Future<PartnerDemoData> fetchTodo();
}

@LazySingleton(as: PartnerDemoRemoteDataSource)
class PartnerDemoRemoteDataSourceImpl implements PartnerDemoRemoteDataSource {
  PartnerDemoRemoteDataSourceImpl(this._restClient);

  /// The partner's API. In the demo it is the mock server's fake partner
  /// host (`/partner/*`: no auth, no envelope), on the same machine as the
  /// API, so the demo works offline and never depends on a public service.
  /// A real app puts the partner's own origin here.
  static String get partnerOrigin => Uri.parse(environment.apiUrl).origin;

  static const String todoPath = '/partner/todos/1';

  final IRestClient _restClient;

  @override
  Future<PartnerDemoData> fetchTodo() async {
    final sw = Stopwatch()..start();
    // getDio(customUrl:) skips HMAC signing — correct for third-party hosts.
    // For internal APIs, use getDio() without customUrl.
    // A third-party host: plain JSON, no {data, error} envelope.
    final response = await _restClient
        // ignore: no_direct_dio_in_feature
        .getDio(customUrl: partnerOrigin)
        .get<Map<String, dynamic>>(todoPath);
    sw.stop();

    return PartnerDemoData(
      title: response.data?['title'] as String? ?? '—',
      completed: response.data?['completed'] as bool? ?? false,
      elapsedMs: sw.elapsedMilliseconds,
      statusCode: response.statusCode ?? 0,
    );
  }
}
