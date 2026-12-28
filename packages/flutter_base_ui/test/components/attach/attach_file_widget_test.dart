import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/app_setting.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_ui/components/attach/attach_file_widget.dart';
import 'package:flutter_base_ui/utils/file_util.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Files extends Mock implements FileUtil {}

void main() {
  late Directory dir;
  late _Files files;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('attach');
    files = _Files();
  });
  tearDown(() => dir.delete(recursive: true));

  File file(String name) => File('${dir.path}/$name')..writeAsBytesSync([1, 2, 3]);

  Future<AttachFileController> pump(WidgetTester tester) async {
    final controller = AttachFileController();
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: AttachFileWidget(controller: controller, fileUtil: files)),
    ));
    return controller;
  }

  testWidgets('the limits are read when the user picks, not when the widget was built', (tester) async {
    appSetting = AppSetting(numberFileAttach: 1, totalFileLengthAttach: 20);
    final controller = await pump(tester);

    // The server's settings arrive after the screen was built.
    appSetting = AppSetting(numberFileAttach: 3, totalFileLengthAttach: 20);
    when(() => files.pickFiles(allowedExtensions: any(named: 'allowedExtensions')))
        .thenAnswer((_) async => [file('a.pdf'), file('b.pdf')]);

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    expect(controller.value, hasLength(2));
  });

  testWidgets('more files than allowed are refused with a message', (tester) async {
    appSetting = AppSetting(numberFileAttach: 1, totalFileLengthAttach: 20);
    final controller = await pump(tester);
    when(() => files.pickFiles(allowedExtensions: any(named: 'allowedExtensions')))
        .thenAnswer((_) async => [file('a.pdf'), file('b.pdf')]);

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    expect(controller.value, isEmpty);
    expect(find.byType(Dialog), findsOneWidget);
  });
}
