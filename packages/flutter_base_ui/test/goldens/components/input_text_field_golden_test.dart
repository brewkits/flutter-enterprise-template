import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InputTextField Golden Tests', () {
    goldenTest(
      'renders correctly across states and themes',
      fileName: 'input_text_field',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light - Empty',
            child: InputTextField(
              controller: TextEditingController(),
              hintText: 'Enter email...',
              title: 'Email',
            ),
          ),
          GoldenTestScenario(
            name: 'Light - With value',
            child: InputTextField(
              controller: TextEditingController(text: 'user@example.com'),
              hintText: 'Enter email...',
              title: 'Email',
            ),
          ),
          GoldenTestScenario(
            name: 'Light - Password',
            child: InputTextField(
              controller: TextEditingController(),
              hintText: 'Enter password...',
              title: 'Password',
              obscureText: true,
            ),
          ),
          GoldenTestScenario(
            name: 'Dark - Empty',
            child: Theme(
              data: ThemeData.dark(),
              child: InputTextField(
                controller: TextEditingController(),
                hintText: 'Enter email...',
                title: 'Email',
              ),
            ),
          ),
        ],
      ),
    );
  });
}
