import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/empty_widget.dart';
import 'package:flutter_base_ui/components/error_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Empty & Error Golden Tests', () {
    goldenTest(
      'EmptyWidget renders correctly',
      fileName: 'empty_widget',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light Mode - Default',
            child: const EmptyWidget(),
          ),
          GoldenTestScenario(
            name: 'Light Mode - Custom Message',
            child: const EmptyWidget(message: 'No active notifications'),
          ),
          GoldenTestScenario(
            name: 'Dark Mode',
            child: Theme(
              data: ThemeData.dark(),
              child: const EmptyWidget(message: 'Empty in Dark Mode'),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'ErrorView renders correctly',
      fileName: 'error_view',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light Mode - Default',
            child: const ErrorView(
              title: 'Connection Error',
              message: 'Please check your internet connection.',
            ),
          ),
          GoldenTestScenario(
            name: 'Light Mode - With Retry',
            child: ErrorView(
              title: 'Server Error',
              message: 'Something went wrong on our end.',
              onRetry: () {},
            ),
          ),
          GoldenTestScenario(
            name: 'Dark Mode',
            child: Theme(
              data: ThemeData.dark(),
              child: ErrorView(
                title: 'Dark Error',
                message: 'Error rendering in dark theme.',
                onRetry: () {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'RTL Mode',
            child: const Directionality(
              textDirection: TextDirection.rtl,
              child: ErrorView(
                title: 'خطأ في الاتصال',
                message: 'يرجى التحقق từ الاتصال بالإنترنت.',
              ),
            ),
          ),
        ],
      ),
    );
  });
}
