import 'package:dio/dio.dart';

/// Whether [options] targets the host of the Dio instance's own base URL —
/// the app's API.
///
/// Every request made through `RestClient.getDio()` passes the API
/// interceptors, including requests to an absolute URL on another host (a
/// CDN, a pre-signed S3 link, an OTA manifest). Credentials — the access
/// token, the API key, the HMAC headers — must only be attached when this is
/// true, or they leak to that other host.
bool isApiHostRequest(RequestOptions options) {
  final target = options.uri;
  // A relative request with no base URL has no other host to leak to.
  if (target.host.isEmpty) return true;
  final base = Uri.tryParse(options.baseUrl);
  if (base == null || base.host.isEmpty) return false;
  return target.host == base.host &&
      target.scheme == base.scheme &&
      target.port == base.port;
}
