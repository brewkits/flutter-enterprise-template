import 'package:flutter/material.dart';
import 'package:flutter_base_ui/sdui/sdui_component_registry.dart';

/// The entry point for rendering Server-Driven UI from JSON.
class SDUIRenderer extends StatelessWidget {
  const SDUIRenderer({
    required this.json,
    super.key,
  });

  final Map<String, dynamic> json;

  @override
  Widget build(BuildContext context) {
    final type = json['type'] as String?;
    final props = json['props'] as Map<String, dynamic>? ?? {};

    if (type == null) {
      return const SizedBox.shrink();
    }

    return SDUIComponentRegistry.build(type, props, context);
  }
}
