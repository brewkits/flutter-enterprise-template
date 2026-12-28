import 'package:feature_pos/domain/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/ota/module_registry_service.dart';

/// The combo banner above the menu: an OTA module (SDUI JSON with a SHA-256
/// checksum) the shop can change without an app release. A body whose
/// checksum does not match is never rendered; the fallback is shown instead.
///
/// Needs `--dart-define=OTA_MANIFEST_URL=<mock server>/cdn/modules/manifest.json`.
class QuayMenuBanner extends StatelessWidget {
  const QuayMenuBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return OtaModuleWrapper(
      moduleName: QuayDemo.bannerModule,
      registry: di.get<IModuleRegistryService>(),
      fallbackWidget: const SizedBox.shrink(),
    );
  }
}
