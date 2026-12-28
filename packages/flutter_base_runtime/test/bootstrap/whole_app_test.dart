import 'dart:io';

import 'package:core_global_states/authentication_state.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/whole_app.dart';

/// Starting, signing in and starting again, as `main()` runs them.
void main() {
  final app = WholeApp()..install();

  testWidgets('starts signed out, signs in, and the next start opens home by itself', (tester) async {
    await app.start(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await app.until(tester, () => app.location() == AppPageRoute.login, 'the login page');

    await tester.enterText(find.byType(EditableText).first, 'alice@example.com');
    await tester.enterText(find.byType(EditableText).last, 'password123');
    await tester.pump();
    await tester.tap(find.byKey(const Key('login.submit')));
    await app.until(tester, () => app.location() == AppPageRoute.home, 'home after signing in');
    expect(di<AuthenticationCubit>().state, isA<AuthenticatedState>());
    final token = await di<LocalStorage>().read<String>(StorageKey.userAccessToken);
    expect(token, isNotNull);

    // Signing in was logged, without what must stay secret.
    final logged = app.log.lines.join('\n');
    expect(logged, contains('/v1/auth/login'));
    for (final secret in ['password123', token!, app.server.config.apiKey]) {
      expect(logged, isNot(contains(secret)));
    }

    // The database is on disk and not readable without its key.
    final file = File('${app.device.path}/db.sqlite');
    await app.until(tester, file.existsSync, 'the database file');
    expect(String.fromCharCodes(file.readAsBytesSync().take(15)), isNot('SQLite format 3'));

    await app.stop(tester);
    await app.start(tester);
    await app.until(tester, () => app.location() == AppPageRoute.home, 'home with the stored session');
    await app.stop(tester);
  });

  testWidgets('a start that fails offers another try, which works', (tester) async {
    var broken = true;
    appExtensions = AppExtensions(
      registerDependencies: (_) async {
        if (broken) throw StateError('a dependency of the app is broken');
      },
    );
    await app.start(tester);
    await app.until(tester, () => find.byType(BootstrapErrorApp).evaluate().isNotEmpty, 'the error screen');
    broken = false;
    await tester.tap(find.byType(FilledButton).first);
    await app.until(tester, () => app.location() == AppPageRoute.login, 'the login page');
    await app.stop(tester);
  });
}
