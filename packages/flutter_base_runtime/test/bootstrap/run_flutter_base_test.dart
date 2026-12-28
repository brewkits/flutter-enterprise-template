import 'package:flutter/rendering.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_base_runtime/run_flutter_base.dart';
import 'package:flutter_test/flutter_test.dart';

class _Environment extends Fake implements IEnvironment {
  _Environment({this.apiUrl = 'https://api.example.com'});

  @override
  final String apiUrl;
  @override
  String get appName => 'App';
  @override
  String get xApiKey => 'key';
  @override
  Flavor get flavor => Flavor.staging;
}

class _NeedsAKey extends FlutterBaseIntegration {
  const _NeedsAKey();

  @override
  String get name => 'Picky';

  @override
  void validateEnvironment(IEnvironment environment) => throw StateError('Picky needs its key');
}

void main() {
  /// `main()` of an app, up to its first frame.
  Future<void> run(WidgetTester tester, AppExtensions extensions) async {
    await tester.runAsync(() async {
      runFlutterBase(extensions: extensions);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
  }

  testWidgets('a wrong configuration is shown, not hidden behind the splash', (tester) async {
    await run(tester, AppExtensions(environment: () => _Environment(apiUrl: '')));
    expect(find.byType(EnvErrorApp), findsOneWidget);
    expect(find.textContaining('apiUrl'), findsOneWidget);
    // Held back while the splash is up: the frame would never reach the screen.
    expect(RendererBinding.instance.sendFramesToEngine, isTrue);
  });

  testWidgets('an integration can refuse a configuration it cannot work with', (tester) async {
    await run(tester, const AppExtensions(environment: _Environment.new, integrations: [_NeedsAKey()]));
    expect(find.text('Picky needs its key'), findsOneWidget);
  });
}
