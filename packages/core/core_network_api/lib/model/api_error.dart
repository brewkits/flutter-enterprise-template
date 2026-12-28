import 'package:core_domain/constants/enum/api_code.dart';
import 'package:core_network_api/converter/api_code_converter.dart';
import 'package:json_annotation/json_annotation.dart';

part 'api_error.g.dart';

@JsonSerializable()
class ApiError {
  ApiError({this.code, this.message, this.messageJa});

  factory ApiError.fromJson(Map<String, dynamic> json) =>
      _$ApiErrorFromJson(json);
  @ApiCodeConverter()
  final ApiCode? code;
  final String? message;
  @JsonKey(name: 'message_ja')
  final String? messageJa;

  Map<String, dynamic> toJson() => _$ApiErrorToJson(this);
}
