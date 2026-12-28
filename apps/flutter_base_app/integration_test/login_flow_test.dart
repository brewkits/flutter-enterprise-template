import 'package:flutter/material.dart';
import 'package:flutter_base_app/main.dart' as app;
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'robots/auth_robot.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Authentication Flow Integration Tests', () {
    testWidgets('Successful Login Flow (Happy Path)', (tester) async {
      // Only the dev and demo environments answer from assets/mock_responses.
      expect(
        Environment().flavor,
        anyOf(Flavor.dev, Flavor.demo),
        reason: 'Built for another environment. Move both environment/.env files away and run '
            'tools/setup_env.sh, then melos run gen.',
      );

      // The app installs its own global error handlers while booting. The test
      // binding fails the test if they are still in place, and that failure
      // hides the real one, so they are put back once the app is up.
      final onFlutterError = FlutterError.onError;
      final errorWidgetBuilder = ErrorWidget.builder;
      void restoreErrorHandlers() {
        FlutterError.onError = onFlutterError;
        ErrorWidget.builder = errorWidgetBuilder;
      }

      addTearDown(restoreErrorHandlers);

      // 1. Initialize app
      app.main();

      // 2. Setup Robot
      final authRobot = AuthRobot(tester, afterPump: restoreErrorHandlers);

      // 3. Wait for app to boot and splash to finish
      await authRobot.waitForLoginPage();

      // 4. Verify we are on Login Page
      authRobot.expectLoginPageIsShown();

      // The first start asks about analytics, over the login page.
      await authRobot.refuseAnalytics();

      // 5. Perform Login Actions
      await authRobot.enterEmail('test@example.com');
      await authRobot.enterPassword('password123');
      await authRobot.tapLoginButton();

      // 6. Wait for the mocked API response and the redirect
      await authRobot.waitForLoginPageToClose();

      // 7. Assert Success
      authRobot.expectUserIsLoggedIn();
    });
  });
}
