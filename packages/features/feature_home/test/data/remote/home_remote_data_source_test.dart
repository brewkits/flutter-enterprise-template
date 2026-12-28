import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_error/core_error.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/data/remote/home_remote_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRestClient extends Mock implements IRestClient {}

class MockDio extends Mock implements Dio {}

void main() {
  late MockRestClient mockRestClient;
  late MockDio mockDio;
  late HomeRemoteDataSourceImpl dataSource;

  setUp(() {
    mockRestClient = MockRestClient();
    mockDio = MockDio();
    when(() => mockRestClient.getDio()).thenReturn(mockDio);

    dataSource = HomeRemoteDataSourceImpl(mockRestClient);
  });

  Response<dynamic> reply(int status, Object? body) => Response<dynamic>(
    data: body,
    statusCode: status,
    requestOptions: RequestOptions(path: '/v1/home'),
  );

  group('HomeRemoteDataSourceImpl', () {
    test('reads the model out of the {data, error} envelope', () async {
      when(
        () => mockDio.get<dynamic>(any(), queryParameters: any(named: 'queryParameters')),
      ).thenAnswer(
        (_) async => reply(200, {
          'data': {'greeting': 'Welcome back!', 'unread_notifications_count': 5},
          'error': null,
        }),
      );

      final result = await dataSource.getHomeData();

      expect(result, isA<HomeModel>());
      expect(result.greeting, 'Welcome back!');
      expect(result.unreadNotificationsCount, 5);
      verify(
        () => mockDio.get<dynamic>('/v1/home', queryParameters: any(named: 'queryParameters')),
      ).called(1);
    });

    test('a 404 becomes an ApiException the page can translate', () async {
      final request = RequestOptions(path: '/v1/home');
      when(
        () => mockDio.get<dynamic>(any(), queryParameters: any(named: 'queryParameters')),
      ).thenThrow(
        DioException(
          requestOptions: request,
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: request,
            statusCode: 404,
            data: {
              'data': null,
              'error': {'code': 'syst.404', 'message': ''},
            },
          ),
        ),
      );

      await expectLater(
        dataSource.getHomeData(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', ApiCode.notFound)
              .having((e) => e.httpCode, 'httpCode', 404),
        ),
      );
    });

    test('no connection becomes a network error, not Dio text', () async {
      when(
        () => mockDio.get<dynamic>(any(), queryParameters: any(named: 'queryParameters')),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/v1/home'),
          type: DioExceptionType.connectionError,
        ),
      );

      await expectLater(
        dataSource.getHomeData(),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', ApiCode.networkError)),
      );
    });
  });
}
