import 'dart:convert';

import 'package:core_network/interceptor/base_interceptor.dart';
import 'package:core_utils/log_util.dart';
import 'package:core_utils/logger/sanitized_logger.dart';
import 'package:dio/dio.dart';

class Dio2CurlInterceptor extends BaseInterceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      Log.d('COPY CURL and send it to BE');
      Log.d(cURLRepresentation(options));
    } on Object catch (e) {
      // Also a body that has no JSON form: a log line must not stop a request.
      Log.d('Create CURL failure!! - $e');
    }
    // FIX [CRIT-NEW-01]: Forward request explicitly — super.onRequest() is a no-op.
    handler.next(options);
  }
}

/// Redacted using SanitizedLogger's list rather than a second copy: the two
/// drifted apart, and this one was redacting `x-hmac-signature` — which nothing
/// sets — while printing the real `X-Signature` and `X-Device-ID` verbatim.
String _sanitizeHeaderValue(String key, Object? value) =>
    SanitizedLogger.sensitiveHeaderKeys.contains(key.toLowerCase())
    ? '[REDACTED]'
    : '$value';

/// Request bodies carry passwords, codes and tokens under the same keys as
/// the answers the logger already redacts.
Object? _sanitizeBody(Object? data) {
  if (data is Map || data is List) return SanitizedLogger.redactValue(data);
  return data is String ? SanitizedLogger.sanitize(data) : data;
}

String _sanitizeField(String key, Object? value) => SanitizedLogger.isSensitiveKey(key) ? '[REDACTED]' : '$value';

/// [url] without the values of sensitive query parameters.
String _sanitizeUrl(String url) => url.replaceAllMapped(
  RegExp('([?&])([^=&#]+)=([^&#]*)'),
  (m) => '${m[1]}${m[2]}=${_sanitizeField(m[2]!, m[3])}',
);

// A simple utility function to dump `curl` from "Dio" requests
String dio2Curl(RequestOptions requestOption) {
  var curl = '';

  // Add PATH + REQUEST_METHOD
  final url = requestOption.path.startsWith('https://')
      ? requestOption.path
      : '${requestOption.baseUrl}${requestOption.path}';
  curl += "curl --request ${requestOption.method} '${_sanitizeUrl(url)}'";

  // Include headers
  for (final key in requestOption.headers.keys) {
    curl +=
        " -H '$key: ${_sanitizeHeaderValue(key, requestOption.headers[key])}'";
  }

  // Include data if there is data
  if (requestOption.data != null) {
    curl += " --data-binary '${_sanitizeBody(requestOption.data)}'";
  }

  curl += ' --insecure'; //bypass https verification

  return curl;
}

String cURLRepresentation(RequestOptions options) {
  final components = <String>['curl -i'];
  //if (options.method.toUpperCase() == 'GET') {
  components.add('-X ${options.method}');
  //}

  options.headers.forEach((k, v) {
    if (k != 'Cookie') {
      components.add("-H '$k: ${_sanitizeHeaderValue(k, v)}'");
    }
  });

  if (options.method.toUpperCase() != 'GET') {
    if (options.contentType == Headers.formUrlEncodedContentType) {
      components.add(
        extractFormUrlEncoded((options.data as Map<String, dynamic>?) ?? {}),
      );
    } else if (options.data is FormData) {
      components.add(extractFormData({}, options.data as FormData));
    } else {
      var data = json.encode(_sanitizeBody(options.data));
      data = data.replaceAll("'", r"\'");
      components.add("-d '$data'");
    }
  }

  components.add("'${_sanitizeUrl('${options.uri}')}'");

  return components.join('\\\n\t');
}

extension Curl on RequestOptions {
  String toCurlCmd() {
    var cmd = 'curl';

    final header = headers
        .map((key, value) {
          if (key == 'content-type' &&
              value.toString().contains('multipart/form-data')) {
            value = 'multipart/form-data;';
          }
          return MapEntry(
            key,
            "-H '$key: ${_sanitizeHeaderValue(key, value)}'",
          );
        })
        .values
        .join(' ');
    var url = '$baseUrl$path';
    if (queryParameters.isNotEmpty) {
      final query = queryParameters
          .map((key, value) {
            return MapEntry(key, '$key=$value');
          })
          .values
          .join('&');

      // '&' when the path already carries a query string, not bare
      // concatenation — appending `b=2` straight onto `...?a=1` produced
      // `...?a=1b=2`, silently corrupting the last existing parameter.
      url += url.contains('?') ? '&$query' : '?$query';
    }
    url = _sanitizeUrl(url);
    if (method == 'GET') {
      cmd += " $header '$url'";
    } else {
      final files = <String, dynamic>{};
      var postData = "-d ''";
      if (data != null) {
        if (data is FormData) {
          postData = extractFormData(files, data as FormData);
        } else if (data is Map<String, dynamic>) {
          files.addAll(data as Map<String, dynamic>);

          if (files.isNotEmpty) {
            postData = "-d '${json.encode(_sanitizeBody(files))}'";
          }
        }
      }

      final method = this.method;
      cmd += " -X $method $postData $header '$url'";
    }

    return cmd;
  }
}

String extractFormData(Map<String, dynamic> files, FormData fData) {
  for (final element in fData.files) {
    final file = element.value;
    files[element.key] = '@${file.filename}';
  }
  for (final element in fData.fields) {
    files[element.key] = element.value;
  }
  if (files.isNotEmpty) {
    return files
        .map((key, value) => MapEntry(key, "-F '$key=${_sanitizeField(key, value)}'"))
        .values
        .join(' ');
  }
  return '';
}

String extractFormUrlEncoded(Map<String, dynamic> fData) {
  return fData
      .map((key, value) => MapEntry(key, "--data-urlencode '$key=${_sanitizeField(key, value)}'"))
      .values
      .join(' ');
}
