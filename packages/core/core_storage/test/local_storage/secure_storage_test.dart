import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage/local_storage/secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real storage over the plugin's own in-memory keychain.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SecureStorage storage;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    // Without it the install check fails, which must not stop the start.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => throw PlatformException(code: 'no directory'),
    );
    storage = await SecureStorage.create();
  });

  test('gives back what was written, in its type', () async {
    await storage.write(StorageKey.userAccessToken, 'abc');
    expect(await storage.read<String>(StorageKey.userAccessToken), 'abc');

    await storage.write(StorageKey.fcmTokenId, 42);
    expect(await storage.read<int>(StorageKey.fcmTokenId), 42);
    expect(await storage.read<double>(StorageKey.fcmTokenId), 42.0);

    await storage.write(StorageKey.fcmTokenId, true);
    expect(await storage.read<bool>(StorageKey.fcmTokenId), isTrue);
    expect(await storage.read<int>(StorageKey.fcmTokenId), isNull, reason: 'not a number');
  });

  test('null, delete and clearAll remove', () async {
    await storage.write(StorageKey.userAccessToken, 'abc');
    await storage.write<String?>(StorageKey.userAccessToken, null);
    expect(await storage.read<String>(StorageKey.userAccessToken), isNull);

    await storage.write(StorageKey.userAccessToken, 'abc');
    await storage.write(StorageKey.languageApp, 'vi');
    await storage.delete(StorageKey.userAccessToken);
    expect(await storage.read<String>(StorageKey.userAccessToken), isNull);
    await storage.clearAll();
    expect(await storage.read<String>(StorageKey.languageApp), isNull);
  });
}
