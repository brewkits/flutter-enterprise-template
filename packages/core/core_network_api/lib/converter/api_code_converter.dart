import 'package:core_domain/constants/enum/api_code.dart';
import 'package:json_annotation/json_annotation.dart';

class ApiCodeConverter implements JsonConverter<ApiCode?, String?> {
  const ApiCodeConverter();

  @override
  ApiCode? fromJson(String? json) {
    return ApiCode.fromValue(json);
  }

  @override
  String? toJson(ApiCode? object) {
    return object?.code;
  }
}
