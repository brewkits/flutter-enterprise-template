enum UserType {
  customer('customer');

  const UserType(this.value);

  final String value;

  static UserType fromValue(String val) {
    for (final type in values) {
      if (type.value == val) {
        return type;
      }
    }
    return UserType.customer;
  }

  @override
  String toString() {
    return 'UserType(name: $name, value: $value)';
  }
}
