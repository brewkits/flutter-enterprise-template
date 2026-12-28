
import 'package:core_domain/logging/core_log.dart';
import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_error/core_error.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_network_api/model/api_data_response.dart';
import 'package:core_network_api/model/network_response.dart';
import 'package:core_network_api/response_envelope.dart';
import 'package:dio/dio.dart' as dio;
import 'package:flutter/foundation.dart';

/// `RequestOptions.extra` key that lets the offline cache store a GET
/// response and serve it when the device is offline. Without it a response
/// is never written to disk. Set it with `get(..., cacheOffline: true)`.
const String kOfflineCacheExtra = 'offline-cache';

dio.Options? _withOfflineCache(dio.Options? options, {required bool cacheOffline}) {
  if (!cacheOffline) return options;
  final base = options ?? dio.Options();
  return base.copyWith(extra: {...?base.extra, kOfflineCacheExtra: true});
}

abstract class BaseRemoteDataSource {
  BaseRemoteDataSource(
    this._restClient, {
    IPerformanceService? performanceService,
    ResponseEnvelope? envelope,
  }) : _perf = performanceService,
       _envelope = envelope;

  /// The response shape every data source reads unless it passes its own
  /// `envelope`. Set once at start-up by an app whose backend does not use
  /// the base's `{data, error}` shape (`AppExtensions.responseEnvelope`).
  static ResponseEnvelope defaultEnvelope = const DataErrorEnvelope();

  final IRestClient _restClient;
  final IPerformanceService? _perf;
  final ResponseEnvelope? _envelope;

  ResponseEnvelope get envelope => _envelope ?? defaultEnvelope;

  Future<ApiDataResponse> _processApi(
    Future<ApiDataResponse> Function() callApi, {
    String? traceName,
  }) async {
    final trace = _perf?.startTrace(traceName ?? 'api_call');
    try {
      final result = await callApi();
      trace?.putAttribute('status', 'success');
      return result;
    } on Exception catch (e, s) {
      trace?.putAttribute('status', 'error');
      switch (e) {
        case final dio.DioException dioException:
          final dioStatusCode = dioException.response?.statusCode;
          final dioExceptionData = dioException.response?.data;

          if (dioException.error is UnauthorizedException) {
            throw UnauthorizedException();
          }

          // Thrown by interceptors before the request left the device.
          final cause = dioException.error;
          if (cause is SslPinningException) {
            Error.throwWithStackTrace(cause, s);
          }
          if (cause is NoConnectivityException) {
            throw ApiException(message: '', code: ApiCode.networkError);
          }

          if (dioException.type == dio.DioExceptionType.cancel) {
            throw ApiException(message: '', code: ApiCode.requestCancelled);
          }

          if (dioException.error is CircuitOpenException) {
            throw ApiException(
              message: '',
              code: ApiCode.serviceUnavailable,
            );
          }

          if (dioException.response == null) {
            switch (dioException.type) {
              case dio.DioExceptionType.connectionError:
              case dio.DioExceptionType.connectionTimeout:
              case dio.DioExceptionType.receiveTimeout:
              case dio.DioExceptionType.sendTimeout:
                throw ApiException(
                  message: '',
                  code: ApiCode.networkError,
                );
              default:
                throw ApiException(message: '');
            }
          }

          final apiError = envelope.errorOf(dioExceptionData);
          if (apiError != null) {
            throw ApiException(
              message: apiError.message,
              code: apiError.code ?? ApiCode.forHttpStatus(dioStatusCode),
              httpCode: dioStatusCode,
            );
          }

          // No envelope (a proxy's HTML page, an empty 502): the status alone
          // decides the code, so the UI still has something to translate.
          throw ApiException(
            message: '',
            code: ApiCode.forHttpStatus(dioStatusCode),
            httpCode: dioStatusCode,
          );

        case final UnauthorizedException unauthorizedException:
          throw unauthorizedException;

        case final ApiException apiException:
          throw apiException;

        case final QueuedOfflineException queued:
          throw queued;

        default:
          if (kDebugMode) {
            CoreLog.log(
              'Unexpected error in _processApi',
              level: 1000,
              error: e,
              stackTrace: s,
            );
          }
          Error.throwWithStackTrace(e, s);
      }
    } finally {
      await trace?.stop();
    }
  }

  // Every call takes [options] (headers, `extra` such as `offline_write` or
  // `outbox_group`, timeouts) and a [cancelToken], so a feature never needs
  // the raw Dio from `IRestClient.getDio()` (lint `no_direct_dio_in_feature`).

  Future<ApiDataResponse> getWithCustomUrl(
    String customUrl,
    String path, {
    Map<String, dynamic>? params,
    dio.Options? options,
    dio.CancelToken? cancelToken,
    bool cacheOffline = false,
  }) async {
    return _processApi(() async {
      final response = await _restClient
          .getDio(customUrl: customUrl)
          .get<dynamic>(
            path,
            queryParameters: params,
            options: _withOfflineCache(options, cacheOffline: cacheOffline),
            cancelToken: cancelToken,
          );
      return _handleResponse(response);
    }, traceName: 'GET $path');
  }

  Future<ApiDataResponse> get(
    String path, {
    Map<String, dynamic>? params,
    dio.Options? options,
    dio.CancelToken? cancelToken,
    bool cacheOffline = false,
  }) async {
    return _processApi(() async {
      final response = await _restClient.getDio().get<dynamic>(
        path,
        queryParameters: params,
        options: _withOfflineCache(options, cacheOffline: cacheOffline),
        cancelToken: cancelToken,
      );
      return _handleResponse(response);
    }, traceName: 'GET $path');
  }

  Future<ApiDataResponse> post(
    String path, {
    Object? data,
    Map<String, dynamic>? params,
    dio.Options? options,
    dio.CancelToken? cancelToken,
  }) async {
    return _processApi(() async {
      final response = await _restClient.getDio().post<dynamic>(
        path,
        data: data,
        queryParameters: params,
        options: options,
        cancelToken: cancelToken,
      );
      return _handleResponse(response);
    }, traceName: 'POST $path');
  }

  Future<ApiDataResponse> put(
    String path, {
    Object? data,
    dio.Options? options,
    dio.CancelToken? cancelToken,
  }) async {
    return _processApi(() async {
      final response = await _restClient.getDio().put<dynamic>(
        path,
        data: data,
        options: options,
        cancelToken: cancelToken,
      );
      return _handleResponse(response);
    }, traceName: 'PUT $path');
  }

  Future<ApiDataResponse> patch(
    String path, {
    Object? data,
    dio.Options? options,
    dio.CancelToken? cancelToken,
  }) async {
    return _processApi(() async {
      final response = await _restClient.getDio().patch<dynamic>(
        path,
        data: data,
        options: options,
        cancelToken: cancelToken,
      );
      return _handleResponse(response);
    }, traceName: 'PATCH $path');
  }

  Future<ApiDataResponse> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? params,
    dio.Options? options,
    dio.CancelToken? cancelToken,
  }) async {
    return _processApi(() async {
      final response = await _restClient.getDio().delete<dynamic>(
        path,
        data: data,
        queryParameters: params,
        options: options,
        cancelToken: cancelToken,
      );
      return _handleResponse(response);
    }, traceName: 'DELETE $path');
  }

  Future<ApiDataResponse> postUpload(
    String path, {
    Object? data,
    dio.Options? options,
    dio.CancelToken? cancelToken,
  }) async {
    return _processApi(() async {
      final response = await _restClient
          .getDio(isUpload: true)
          .post<dynamic>(
            path,
            data: data,
            options: options,
            cancelToken: cancelToken,
          );
      return _handleResponse(response);
    }, traceName: 'UPLOAD $path');
  }

  Future<ApiDataResponse> _handleResponse(
    dio.Response<dynamic> response,
  ) async {
    final networkResponse = NetworkResponse(
      data: response.data,
      statusCode: response.statusCode,
      statusMessage: response.statusMessage,
    );

    if (kDebugMode) {
      CoreLog.log(
        'Response [${networkResponse.statusCode}]',
      );
    }

    // A write stored in the outbox by OfflineWriteInterceptor: its 202 body
    // is not the model the caller expects, so report it as a typed outcome.
    if (response.extra['queued_offline'] == true) {
      throw QueuedOfflineException(
        idempotencyKey: response.extra['idempotency_key'] as String?,
      );
    }

    final status = networkResponse.statusCode ?? 0;
    switch (status) {
      case 204:
        return ApiDataResponse(null);

      // Any 2xx is a success (202 Accepted included, which used to be
      // reported as an error).
      case >= 200 && < 300:
        final rawData = networkResponse.data;
        // Decoded JSON only: an object, a list at the root, or nothing. A
        // string here means the body was not JSON (an HTML page from a proxy).
        if (rawData != null && rawData is! Map && rawData is! List) {
          throw dio.DioException(
            requestOptions: response.requestOptions,
            error: 'Unexpected response format: ${rawData.runtimeType}',
            type: dio.DioExceptionType.badResponse,
          );
        }

        if (rawData == null) return ApiDataResponse(null);

        return ApiDataResponse(envelope.dataOf(rawData));

      default:
        if (kDebugMode) {
          CoreLog.log(
            'Non-2xx response [${networkResponse.statusCode}]: ${networkResponse.data}',
            level: 900,
          );
        }
        final apiError = envelope.errorOf(networkResponse.data);
        throw ApiException(
          message: apiError?.message,
          code:
              apiError?.code ??
              ApiCode.forHttpStatus(networkResponse.statusCode),
          httpCode: networkResponse.statusCode,
        );
    }
  }
}
