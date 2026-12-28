import 'dart:convert';

import 'package:core_utils/log_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

/// Interceptor to simulate backend responses using local JSON files.
/// This is used when the app is running in the 'demo' flavor.
class MockInterceptor extends Interceptor {
  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // [FIX BUG]: Remove leading slash from path to avoid double slashes in assetPath.
    // e.g. path "/v1/login" -> "v1/login"
    final path = options.path.startsWith('/')
        ? options.path.substring(1)
        : options.path;
    final method = options.method.toLowerCase();

    // Construct asset path: assets/mock_responses/GET/v1/user.json
    final assetPath =
        'assets/mock_responses/${method.toUpperCase()}/$path.json';

    try {
      Log.d('MockInterceptor: Attempting to load mock for $path -> $assetPath');
      final jsonString = await rootBundle.loadString(assetPath);
      final dynamic data = json.decode(jsonString);

      Log.d('MockInterceptor: ✅ Successfully resolved $path with mock data.');
      // `true`: the response interceptors still run, so DedupInterceptor
      // (before this one) hands the mock to identical requests waiting on it
      // instead of leaving them blocked.
      handler.resolve(
        Response(
          requestOptions: options,
          data: data,
          statusCode: 200,
        ),
        true,
      );
    } on Object catch (_) {
      Log.w(
        'MockInterceptor: ❌ Mock file not found at $assetPath. Falling back to real network.',
      );
      // Fallback: If mock file not found, let the request proceed to real network.
      // This is safer than rejecting and allows mixing mock/real APIs in dev mode.
      handler.next(options);
    }
  }
}
