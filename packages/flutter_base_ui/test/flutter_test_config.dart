import 'dart:async';
import 'dart:io';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';

/// Configures Alchemist for the test environment.
///
/// The CI images are drawn without shadows and with the 'Ahem' block font, so
/// they do not depend on the fonts of the machine. The edges of rounded
/// shapes still differ by a few pixels between macOS and Linux: the images in
/// `goldens/ci` come from Linux, where CI runs. On a Mac the workflow
/// "Update golden images" draws them.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final isCi = const bool.fromEnvironment('CI') ||
      Platform.environment['CI'] == 'true';

  // Two golden flavours exist on disk: `goldens/macos` (developer machines,
  // real fonts) and `goldens/ci` (Ahem font, drawn on Linux). No `linux`
  // baselines are committed, so platform goldens must only run on macOS —
  // otherwise every Linux run (including GitHub's ubuntu runners) tries to
  // compare against a `linux/*.png` that does not exist and fails.
  final runPlatformGoldens = Platform.isMacOS && !isCi;

  final config = AlchemistConfig(
    theme: ThemeData(
      fontFamily: 'Ahem', // Forces blocky text to bypass OS font differences
    ),
    platformGoldensConfig: PlatformGoldensConfig(
      enabled: runPlatformGoldens,
      renderShadows:
          false, // Shadows differ slightly depending on OS graphic engine
    ),
    // Deterministic goldens run everywhere except a plain macOS dev run, which
    // uses the platform goldens above instead.
    ciGoldensConfig: CiGoldensConfig(enabled: !runPlatformGoldens),
  );

  await AlchemistConfig.runWithConfig(config: config, run: testMain);
}
