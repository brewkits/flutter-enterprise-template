import 'package:core_network/app_status_repository.dart';
import 'package:core_network/interceptor/upgrade_required_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Handler extends ErrorInterceptorHandler {
  DioException? passed;

  @override
  void next(DioException err) => passed = err;
}

void main() {
  DioException answer(int status, String url) {
    final options = RequestOptions(baseUrl: 'https://api.example.com', path: url);
    return DioException(
      requestOptions: options,
      response: Response<dynamic>(requestOptions: options, statusCode: status),
    );
  }

  test('a 426 from the API asks for an update, and the error goes on', () {
    final status = AppStatusRepository();
    addTearDown(status.close);
    final handler = _Handler();
    final err = answer(426, '/v1/shop/orders');

    UpgradeRequiredInterceptor(status).onError(err, handler);

    expect(status.currentStatus, AppStatus.forceUpdate);
    expect(handler.passed, same(err));
  });

  test('a 426 from another host (a CDN, a partner) changes nothing', () {
    final status = AppStatusRepository();
    addTearDown(status.close);
    final handler = _Handler();

    UpgradeRequiredInterceptor(status).onError(answer(426, 'https://cdn.example.net/m.json'), handler);

    expect(status.currentStatus, AppStatus.normal);
    expect(handler.passed, isNotNull);
  });

  test('other errors change nothing', () {
    final status = AppStatusRepository();
    addTearDown(status.close);
    UpgradeRequiredInterceptor(status).onError(answer(400, '/v1/x'), _Handler());
    expect(status.currentStatus, AppStatus.normal);
  });
}
