import 'package:json_annotation/json_annotation.dart';

/// Converter for fields that can be either String or int from API.
/// Converts int to String, keeps String as-is.
class StringOrIntConverter implements JsonConverter<String?, dynamic> {
  const StringOrIntConverter();

  @override
  String? fromJson(dynamic json) {
    if (json == null) {
      return null;
    }
    if (json is String) {
      return json;
    }
    if (json is int) {
      return json.toString();
    }
    if (json is num) {
      return json.toString();
    }
    return json.toString();
  }

  @override
  dynamic toJson(String? object) {
    if (object == null) return null;
    final intValue = int.tryParse(object);
    return intValue ?? object;
  }
}
