import 'package:json_annotation/json_annotation.dart';

/// Converter for fields that can be either int or String from API.
/// Converts both String and int to int.
class IntOrStringConverter implements JsonConverter<int?, dynamic> {
  const IntOrStringConverter();

  @override
  int? fromJson(dynamic json) {
    if (json == null) {
      return null;
    }
    if (json is int) {
      return json;
    }
    if (json is String) {
      return int.tryParse(json);
    }
    if (json is num) {
      return json.toInt();
    }
    return int.tryParse(json.toString());
  }

  @override
  dynamic toJson(int? object) {
    return object;
  }
}
