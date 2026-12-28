import 'package:core_domain/constants/enum/api_code.dart';

class ApiException implements Exception {
  ApiException({this.message, this.error, this.code, this.httpCode});

  factory ApiException.fromJson(Map<String, dynamic> json) {
    return ApiException(
      message: json['message'] as String?,
      code: ApiCode.fromValue(json['code'] as String?),
      error: json['error'],
      httpCode: json['httpCode'] as int?,
    );
  }
  final String? message;
  final ApiCode? code;
  final dynamic error;
  final int? httpCode;

  @override
  String toString() => 'ApiException: $message (HTTP $httpCode)';

  Map<String, dynamic> toJson() {
    return {
      'message': message,
      'code': code?.code,
      'error': error,
      'httpCode': httpCode,
    };
  }
}
