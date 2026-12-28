import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/primary_button.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: 'Default', type: PrimaryButton)
Widget primaryButtonDefaultUseCase(BuildContext context) {
  return PrimaryButton(
    title: 'Primary Button',
    onPressed: () {},
  );
}

@widgetbook.UseCase(name: 'Disabled', type: PrimaryButton)
Widget primaryButtonDisabledUseCase(BuildContext context) {
  return const PrimaryButton(
    title: 'Disabled Button',
    enabled: false,
    onPressed: null,
  );
}
