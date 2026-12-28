import 'dart:async';
import 'dart:io';

import 'package:core_domain/domain/app_setting.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart';
import 'package:flutter_phoenix/flutter_phoenix.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Environment extends Fake implements IEnvironment {
  _Environment(this.apiUrl, this.xApiKey);

  @override
  final String apiUrl;
  @override
  final String xApiKey;
  @override
  String get appName => 'Whole App';
  @override
  String get cloudFrontUrl => '';
  @override
  Flavor get flavor => Flavor.staging;
  @override
  AppSetting toAppSetting() => AppSetting();
}

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

/// The app as `main()` starts it, on the real dependency graph, the real
/// network stack and the real encrypted database, against the mock server.
/// Only the operating system is faked. Call [install] in `main()`.
class WholeApp {
  late MockServer server;
  late Directory device;

  /// Everything the app logged.
  final log = AppLog();

  late void Function(FlutterErrorDetails)? _onError;
  late ErrorWidgetBuilder _errorWidget;

  void install() {
    Log.plant(log);
    // One server for the file: the app reads its environment once per run.
    setUpAll(() async {
      HttpOverrides.global = null;
      server = await MockServer.start();
    });
    tearDownAll(() => server.close());
    setUp(_setUp);
    tearDown(() => device.delete(recursive: true));
  }

  Future<void> _setUp() async {
    final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    HttpOverrides.global = null;
    device = await Directory.systemTemp.createTemp('whole_app');
    PathProviderPlatform.instance = _Paths(device.path);
    FlutterSecureStorage.setMockInitialValues({});
    environment = _Environment(server.baseUri.toString(), server.config.apiKey);
    appExtensions = const AppExtensions();
    for (final (channel, answer) in <(String, Object?)>[
      ('flutter_udid', 'whole-app-device'),
      ('dev.fluttercommunity.plus/connectivity', <String>['wifi']),
      ('dev.brewkits/native_workmanager', null),
      ('com.llfbandit.app_links/messages', null),
      ('dev.fluttercommunity.plus/package_info', {
        'appName': 'Whole App', 'packageName': 'com.example', 'version': '1.0.0', 'buildNumber': '7',
        'buildSignature': '',
      }),
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => answer);
    }
    for (final channel in [
      'dev.fluttercommunity.plus/connectivity_status',
      'com.llfbandit.app_links/events',
      for (final kind in ['events', 'progress', 'system_errors']) 'dev.brewkits/native_workmanager/$kind',
    ]) {
      messenger.setMockStreamHandler(EventChannel(channel), MockStreamHandler.inline(onListen: (_, _) {}));
    }
  }


  /// Lets real time pass (network, database) and draws, until [done].
  Future<void> until(WidgetTester tester, bool Function() done, String what) async {
    for (var i = 0; i < 1000 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 20));
      // The app installs its own handlers; the test framework needs its back.
      FlutterError.onError = _onError;
      ErrorWidget.builder = _errorWidget;
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(done(), isTrue, reason: 'never got to: $what');
  }

  String location() => di.isRegistered<GoRouter>()
      ? di<GoRouter>().routerDelegate.currentConfiguration.uri.toString()
      : 'no router yet';

  Future<void> start(WidgetTester tester) async {
    _onError = FlutterError.onError;
    _errorWidget = ErrorWidget.builder;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Phoenix(key: UniqueKey(), child: const AppBootstrap()));
  }

  Future<void> signIn(WidgetTester tester) async {
    await until(tester, () => location() == AppPageRoute.login, 'the login page');
    await signInHere(tester);
    await until(tester, () => location() == AppPageRoute.home, 'home after signing in');
  }

  /// Fills in the base's sign-in form, wherever it leads afterwards.
  Future<void> signInHere(WidgetTester tester) async {
    await until(tester, () => find.byKey(const Key('login.submit')).evaluate().isNotEmpty, 'the login form');
    await tester.enterText(find.byType(EditableText).hitTestable().first, 'alice@example.com');
    await tester.enterText(find.byType(EditableText).hitTestable().last, 'password123');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('login.submit')));
    await tester.tap(find.byKey(const Key('login.submit')));
    await until(tester, () => di<AuthenticationCubit>().state is AuthenticatedState, 'signed in');
  }

  /// Ends the session and waits until its traces are gone from the device.
  Future<void> endSession(WidgetTester tester) async {
    di<SessionRepository>().invalidate();
    var cleared = false;
    unawaited(di<SessionRepository>().sessionEndSettled.then((_) => cleared = true));
    await until(tester, () => cleared, 'the session cleared');
  }

  Future<void> signOut(WidgetTester tester) async {
    await endSession(tester);
    await until(tester, () => location() == AppPageRoute.login, 'the login page after signing out');
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    // Not awaited: its futures finish only while the test draws frames.
    var closed = false;
    unawaited(di.reset().then((_) => closed = true));
    await until(tester, () => closed, 'everything closed');
    // The leak check (5 s) and idle HTTP connections (3 s) still have timers.
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 6));
  }
}

/// Keeps every line the app logs.
class AppLog extends LogTree {
  final lines = <String>[];

  @override
  void log(LogLevel level, dynamic message, {DateTime? time, Object? error, StackTrace? stackTrace, String name = ''}) =>
      lines.add('$message ${error ?? ''}');
}
