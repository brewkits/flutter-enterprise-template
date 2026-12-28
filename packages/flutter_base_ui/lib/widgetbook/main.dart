import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

// ignore: always_use_package_imports
import 'main.directories.g.dart';

/// Design-system catalog — run via:
/// `flutter run -t lib/widgetbook/main.dart` from `packages/flutter_base_ui`.
///
/// This is a seed: one component (PrimaryButton) with two use cases. Add a
/// `@UseCase(...)`-annotated story next to any component you want cataloged,
/// then run `melos run gen` to regenerate `main.directories.g.dart`.
void main() {
  runApp(const WidgetbookApp());
}

@widgetbook.App()
class WidgetbookApp extends StatelessWidget {
  const WidgetbookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Widgetbook.material(directories: directories);
  }
}
