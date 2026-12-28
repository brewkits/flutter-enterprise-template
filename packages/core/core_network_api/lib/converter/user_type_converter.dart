import 'package:core_domain/constants/enum/user_type.dart';
import 'package:json_annotation/json_annotation.dart';

class UserTypeConverter implements JsonConverter<UserType, String> {
  const UserTypeConverter();

  @override
  UserType fromJson(String jsonValue) {
    return UserType.fromValue(jsonValue);
  }

  @override
  String toJson(UserType object) {
    return object.value;
  }
}
