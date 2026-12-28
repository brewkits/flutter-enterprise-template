import 'package:core_network_api/model/api_error.dart';

class ApiResponse {
  ApiResponse({this.error, this.data});

  factory ApiResponse.fromJson(Map<String, dynamic>? json) {
    final error = json?['error'];
    final data = json?['data'];
    return ApiResponse(
      error: (error is Map<String, dynamic>) ? ApiError.fromJson(error) : null,
      data: data,
    );
  }

  ApiError? error;
  dynamic data;

  Map<String, dynamic> toJson() {
    return {'error': error?.toJson(), 'data': data};
  }

  static bool valid(dynamic data) {
    if (data is Map<String, dynamic>) {
      return data.containsKey('error') || data.containsKey('data');
    }
    return false;
  }
}
