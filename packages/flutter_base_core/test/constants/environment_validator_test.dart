import 'package:flutter_base_core/constants/environment_validator.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ── Fake Environment ─────────────────────────────────────────────────────────
// We can't instantiate the real Envied-generated Environment directly in tests
// (it reads .env files at build time), so we use a mock.

class MockEnvironment extends Mock implements IEnvironment {}

// ── Helpers ──────────────────────────────────────────────────────────────────

MockEnvironment _devEnv({
  String apiUrl = 'https://api.dev.example.com',
  String appName = 'BaseFlutter Dev',
  String xApiKey = '',
  String firebaseAndroidApiKey = '',
  String firebaseAndroidAppId = '',
  String firebaseAndroidProjectId = '',
  String firebaseIosApiKey = '',
  String firebaseIosAppId = '',
  String firebaseIosProjectId = '',
}) {
  final env = MockEnvironment();
  when(() => env.flavor).thenReturn(Flavor.dev);
  when(() => env.apiUrl).thenReturn(apiUrl);
  when(() => env.appName).thenReturn(appName);
  when(() => env.xApiKey).thenReturn(xApiKey);
  when(() => env.firebaseOptionAndroidApiKey).thenReturn(firebaseAndroidApiKey);
  when(() => env.firebaseOptionAndroidAppId).thenReturn(firebaseAndroidAppId);
  when(
    () => env.firebaseOptionAndroidProjectId,
  ).thenReturn(firebaseAndroidProjectId);
  when(() => env.firebaseOptionIosApiKey).thenReturn(firebaseIosApiKey);
  when(() => env.firebaseOptionIosAppId).thenReturn(firebaseIosAppId);
  when(() => env.firebaseOptionIosProjectId).thenReturn(firebaseIosProjectId);
  return env;
}

MockEnvironment _productionEnv({
  String apiUrl = 'https://api.example.com',
  String appName = 'BaseFlutter',
  String xApiKey = 'my_api_key',
  String firebaseAndroidApiKey = 'android_api_key',
  String firebaseAndroidAppId = 'android_app_id',
  String firebaseAndroidProjectId = 'android_project_id',
  String firebaseIosApiKey = 'ios_api_key',
  String firebaseIosAppId = 'ios_app_id',
  String firebaseIosProjectId = 'ios_project_id',
}) {
  final env = MockEnvironment();
  when(() => env.flavor).thenReturn(Flavor.production);
  when(() => env.apiUrl).thenReturn(apiUrl);
  when(() => env.appName).thenReturn(appName);
  when(() => env.xApiKey).thenReturn(xApiKey);
  when(() => env.firebaseOptionAndroidApiKey).thenReturn(firebaseAndroidApiKey);
  when(() => env.firebaseOptionAndroidAppId).thenReturn(firebaseAndroidAppId);
  when(
    () => env.firebaseOptionAndroidProjectId,
  ).thenReturn(firebaseAndroidProjectId);
  when(() => env.firebaseOptionIosApiKey).thenReturn(firebaseIosApiKey);
  when(() => env.firebaseOptionIosAppId).thenReturn(firebaseIosAppId);
  when(() => env.firebaseOptionIosProjectId).thenReturn(firebaseIosProjectId);
  return env;
}

// ── Tests ────────────────────────────────────────────────────────────────────

void main() {
  group('EnvironmentValidator.validate — dev flavor (lenient) —', () {
    test('all required keys present → passes without throwing', () {
      final env = _devEnv();
      expect(() => EnvironmentValidator.validate(env), returnsNormally);
    });

    test('empty xApiKey in dev → passes (xApiKey is optional for dev)', () {
      final env = _devEnv();
      expect(() => EnvironmentValidator.validate(env), returnsNormally);
    });

    test(
      'missing firebase keys in dev → passes (firebase optional for dev)',
      () {
        final env = _devEnv();
        expect(() => EnvironmentValidator.validate(env), returnsNormally);
      },
    );

    test('empty apiUrl → throws StateError', () {
      final env = _devEnv(apiUrl: '');
      expect(
        () => EnvironmentValidator.validate(env),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('apiUrl'),
          ),
        ),
      );
    });

    test('empty appName → throws StateError with clear message', () {
      final env = _devEnv(appName: '');
      expect(
        () => EnvironmentValidator.validate(env),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('appName'),
          ),
        ),
      );
    });
  });

  group('EnvironmentValidator.validate — production flavor (strict) —', () {
    test('all required keys present → passes without throwing', () {
      final env = _productionEnv();
      expect(() => EnvironmentValidator.validate(env), returnsNormally);
    });

    test('empty xApiKey in production → throws StateError', () {
      final env = _productionEnv(xApiKey: '');
      expect(
        () => EnvironmentValidator.validate(env),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('xApiKey'),
          ),
        ),
      );
    });

    test('empty firebaseOptionAndroidApiKey → throws StateError', () {
      final env = _productionEnv(firebaseAndroidApiKey: '');
      expect(
        () => EnvironmentValidator.validateFirebase(env),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('firebaseOptionAndroidApiKey'),
          ),
        ),
      );
    });

    test('empty firebaseOptionIosAppId → throws StateError', () {
      final env = _productionEnv(firebaseIosAppId: '');
      expect(
        () => EnvironmentValidator.validateFirebase(env),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('firebaseOptionIosAppId'),
          ),
        ),
      );
    });

    test('an app without Firebase needs no Firebase keys', () {
      final env = _productionEnv(firebaseAndroidApiKey: '', firebaseIosAppId: '');
      expect(() => EnvironmentValidator.validate(env), returnsNormally);
    });

    test('error message references env file name', () {
      final env = _productionEnv(apiUrl: '');
      expect(
        () => EnvironmentValidator.validate(env),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('.env.production'),
          ),
        ),
      );
    });
  });

  group('EnvironmentValidator.validate — staging flavor (strict) —', () {
    test('all keys present → passes', () {
      final env = MockEnvironment();
      when(() => env.flavor).thenReturn(Flavor.staging);
      when(() => env.apiUrl).thenReturn('https://api.staging.example.com');
      when(() => env.appName).thenReturn('BaseFlutter Staging');
      when(() => env.xApiKey).thenReturn('staging_key');
      when(() => env.firebaseOptionAndroidApiKey).thenReturn('android_key');
      when(() => env.firebaseOptionAndroidAppId).thenReturn('android_app_id');
      when(
        () => env.firebaseOptionAndroidProjectId,
      ).thenReturn('android_project');
      when(() => env.firebaseOptionIosApiKey).thenReturn('ios_key');
      when(() => env.firebaseOptionIosAppId).thenReturn('ios_app_id');
      when(() => env.firebaseOptionIosProjectId).thenReturn('ios_project');

      expect(() => EnvironmentValidator.validate(env), returnsNormally);
    });

    test('empty firebase key in staging → throws StateError', () {
      final env = MockEnvironment();
      when(() => env.flavor).thenReturn(Flavor.staging);
      when(() => env.apiUrl).thenReturn('https://api.staging.example.com');
      when(() => env.appName).thenReturn('BaseFlutter Staging');
      when(() => env.xApiKey).thenReturn('staging_key');
      when(() => env.firebaseOptionAndroidApiKey).thenReturn('');
      when(() => env.firebaseOptionAndroidAppId).thenReturn('android_app_id');
      when(
        () => env.firebaseOptionAndroidProjectId,
      ).thenReturn('android_project');
      when(() => env.firebaseOptionIosApiKey).thenReturn('ios_key');
      when(() => env.firebaseOptionIosAppId).thenReturn('ios_app_id');
      when(() => env.firebaseOptionIosProjectId).thenReturn('ios_project');

      expect(
        () => EnvironmentValidator.validateFirebase(env),
        throwsA(isA<StateError>()),
      );
    });
  });
}
