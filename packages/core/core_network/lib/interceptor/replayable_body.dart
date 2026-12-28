import 'package:dio/dio.dart';

/// Makes [options] sendable again. Dio reads a [FormData] once; sending the
/// same one a second time throws "already finalized", so every upload that
/// needed a retry or a token refresh failed.
void makeBodyReplayable(RequestOptions options) {
  final data = options.data;
  if (data is FormData && data.isFinalized) options.data = data.clone();
}
