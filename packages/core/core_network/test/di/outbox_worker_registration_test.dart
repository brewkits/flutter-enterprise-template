import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Integrations and AppExtensions.overrideDependencies replace services such
/// as IOutboxNoticeSink after the generated registrations run. A service
/// created during those registrations (injectable's `singleton` is eager)
/// keeps the base's default instead: the outbox worker used to keep
/// LogOutboxNoticeSink, so delivery notices were only ever logged, Firebase
/// or not.
void main() {
  final generated = File('lib/di/di.module.dart').readAsStringSync();

  test('the outbox worker is created on first use, after the overrides', () {
    expect(RegExp(r'gh\.singleton<\w+\.OutboxSyncWorker>').hasMatch(generated), isFalse);
    expect(RegExp(r'gh\.lazySingleton<\w+\.OutboxSyncWorker>').hasMatch(generated), isTrue);
  });
}
