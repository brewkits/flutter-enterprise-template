import 'package:dio/dio.dart';

/// Minimal interface for the HTTP client.
///
/// `RestClient` (in `flutter_base_core`) implements this interface.
/// Feature packages and `BaseRemoteDataSource` depend on this contract so
/// they remain decoupled from Dio infrastructure (interceptors, pinning, etc.).
abstract interface class IRestClient {
  Dio getDio({String? customUrl, bool isUpload = false});
  Dio getDioForDownload();
}
