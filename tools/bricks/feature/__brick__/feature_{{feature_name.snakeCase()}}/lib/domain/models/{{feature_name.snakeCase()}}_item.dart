import 'package:flutter/foundation.dart' show immutable;

/// One {{feature_name.pascalCase()}} item, as the API returns it.
@immutable
class {{feature_name.pascalCase()}}Item {
  const {{feature_name.pascalCase()}}Item({required this.id, required this.title});

  factory {{feature_name.pascalCase()}}Item.fromJson(Map<String, dynamic> json) => {{feature_name.pascalCase()}}Item(
    id: json['id'].toString(),
    title: json['title'] as String? ?? '',
  );

  final String id;
  final String title;

  @override
  bool operator ==(Object other) => other is {{feature_name.pascalCase()}}Item && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);
}
