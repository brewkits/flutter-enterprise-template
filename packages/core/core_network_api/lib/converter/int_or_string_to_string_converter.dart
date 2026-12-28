import 'package:json_annotation/json_annotation.dart';

/// Converter for fields that can be either int or String from API.
/// Converts both int and String to String.
class IntOrStringToStringConverter implements JsonConverter<String?, dynamic> {
  const IntOrStringToStringConverter();

  @override
  String? fromJson(dynamic json) {
    if (json == null) return null;
    if (json is String) return json;
    if (json is int) return json.toString();
    if (json is num) return json.toString();
    return json.toString();
  }

  @override
  dynamic toJson(String? object) {
    if (object == null) return null;
    final intValue = int.tryParse(object);
    return intValue ?? object;
  }
}
