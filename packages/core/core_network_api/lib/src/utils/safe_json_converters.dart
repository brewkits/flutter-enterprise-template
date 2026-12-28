import 'package:json_annotation/json_annotation.dart';
// Ensure logging if needed

/// Safe String Converter: Coerces ints/doubles/nulls to String safely.
class SafeStringConverter implements JsonConverter<String, dynamic> {
  const SafeStringConverter();

  @override
  String fromJson(dynamic json) {
    if (json == null) return '';
    if (json is String) return json;
    return json.toString();
  }

  @override
  dynamic toJson(String object) => object;
}

/// Safe Int Converter: Coerces strings/doubles/nulls to int safely.
class SafeIntConverter implements JsonConverter<int, dynamic> {
  const SafeIntConverter();

  @override
  int fromJson(dynamic json) {
    if (json == null) return 0;
    if (json is int) return json;
    final number = json is String ? num.tryParse(json) : json;
    if (number is num && number.isFinite) return number.toInt();
    return 0;
  }

  @override
  dynamic toJson(int object) => object;
}

/// Safe Double Converter: Coerces strings/ints/nulls to double safely.
class SafeDoubleConverter implements JsonConverter<double, dynamic> {
  const SafeDoubleConverter();

  @override
  double fromJson(dynamic json) {
    if (json == null) return 0;
    if (json is double) return json;
    if (json is int) return json.toDouble();
    if (json is String) {
      return double.tryParse(json) ?? 0.0;
    }
    return 0;
  }

  @override
  dynamic toJson(double object) => object;
}

/// Safe Bool Converter: Coerces integers (0/1) or strings ('true'/'false') to bool.
class SafeBoolConverter implements JsonConverter<bool, dynamic> {
  const SafeBoolConverter();

  @override
  bool fromJson(dynamic json) {
    if (json == null) return false;
    if (json is bool) return json;
    if (json is int) return json == 1;
    if (json is String) {
      return json.toLowerCase() == 'true' || json == '1';
    }
    return false;
  }

  @override
  dynamic toJson(bool object) => object;
}
