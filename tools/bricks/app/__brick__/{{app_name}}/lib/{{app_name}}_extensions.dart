import 'package:flutter/material.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart' show runFlutterBaseBackgroundSync;
import 'package:{{app_name}}/{{app_name}}_environment.dart';

/// Everything this app changes in the base. Nothing in `packages/` is edited
/// for it. All fields: doc/guides/new_app_on_base.md.
final {{app_name.camelCase()}}Extensions = AppExtensions(
  environment: {{app_name.pascalCase()}}Environment.new,
  // Your brand colours; buttons pick a readable text colour for them.
  theme: (theme, base) => base.copyWith(
    primaryColor: const Color(0xFF0F766E),
    primaryHoverColor: const Color(0xFF115E59),
  ),
  // logo: (_) => Image.asset('assets/logo.png'),
  backgroundSync: {{app_name.camelCase()}}BackgroundSync,
);

/// Sends queued writes in the background with this app's settings: the
/// background isolate starts without the ones above.
@pragma('vm:entry-point')
Future<bool> {{app_name.camelCase()}}BackgroundSync(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input, extensions: {{app_name.camelCase()}}Extensions);
