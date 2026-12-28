import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';

class EmptyWidget extends StatelessWidget {
  const EmptyWidget({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message ?? language.noData;
    return Semantics(
      label: text,
      child: Container(
        alignment: const Alignment(0, -0.25),
        child: Text(text, style: textHeadingH1),
      ),
    );
  }
}
