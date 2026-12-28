import 'dart:async';
import 'dart:io';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';

/// Golden tests of the demo screens run the deterministic variant only
/// (Ahem font, no shadows), on every OS: there are no per-platform baselines
/// for the examples.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // The baselines are rendered on Linux, as CI does. Some controls lay out a
  // few pixels taller on macOS, which shifts everything below them, so on a
  // developer's Mac these goldens failed every run without anything being
  // wrong. They are compared where they were made: on Linux and in CI.
  final isCi = const bool.fromEnvironment('CI') ||
      Platform.environment['CI'] == 'true';
  final config = AlchemistConfig(
    theme: ThemeData(fontFamily: 'Ahem'),
    platformGoldensConfig: const PlatformGoldensConfig(enabled: false),
    ciGoldensConfig: CiGoldensConfig(enabled: Platform.isLinux || isCi),
  );
  await AlchemistConfig.runWithConfig(config: config, run: testMain);
}
