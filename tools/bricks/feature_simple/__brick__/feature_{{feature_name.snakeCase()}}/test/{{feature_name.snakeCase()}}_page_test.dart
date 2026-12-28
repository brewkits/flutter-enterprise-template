import 'package:feature_{{feature_name.snakeCase()}}/presentation/{{feature_name.snakeCase()}}_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('{{feature_name.pascalCase()}}Page shows its title', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: {{feature_name.pascalCase()}}Page()));
    expect(find.text('{{feature_name.pascalCase()}}'), findsWidgets);
  });
}
