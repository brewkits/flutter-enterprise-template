import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';

/// Answers a request with a response the test chooses.
typedef StubHandler = Response<dynamic> Function(RequestOptions request);

/// [IRestClient] whose Dio never reaches a network: every request is
/// answered by [handler], and recorded in [requests]. A non-2xx answer
/// fails the request the way Dio fails a real one.
class StubRestClient implements IRestClient {
  StubRestClient(this.handler);

  /// Answers `path` with status 200 and the body in [bodies], and 404 for
  /// any other path.
  factory StubRestClient.json(Map<String, Object?> bodies) => StubRestClient(
    (request) => bodies.containsKey(request.path)
        ? Response<dynamic>(requestOptions: request, statusCode: 200, data: bodies[request.path])
        : Response<dynamic>(requestOptions: request, statusCode: 404, data: {'error': {'code': 'not_found'}}),
  );

  final StubHandler handler;

  /// Every request made, in order.
  final List<RequestOptions> requests = [];

  @override
  Dio getDio({String? customUrl, bool isUpload = false}) => Dio(BaseOptions(baseUrl: customUrl ?? 'https://api.test'))
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, h) {
          requests.add(options);
          final response = handler(options);
          final status = response.statusCode ?? 200;
          if (status >= 200 && status < 300) {
            h.resolve(response, true);
          } else {
            // As Dio does for a real non-2xx answer.
            h.reject(
              DioException.badResponse(statusCode: status, requestOptions: options, response: response),
              true,
            );
          }
        },
      ),
    );

  @override
  Dio getDioForDownload() => getDio();
}
