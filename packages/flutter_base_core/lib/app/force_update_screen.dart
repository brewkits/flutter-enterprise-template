import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:url_launcher/url_launcher.dart';

/// Blocking screen shown when [MinVersionChecker] determines the running
/// app build is below the server-mandated minimum version.
///
/// Routed to (not `runApp`-replaced) so it participates in the normal
/// GoRouter redirect guard — see `buildAppRouter`'s `redirect` callback.
class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key});

  static const _storeUrlConfigKey = 'force_update_store_url';

  Future<void> _openStore() async {
    final storeUrl = di
        .get<IFeatureToggleService>()
        .getString(_storeUrlConfigKey);
    if (storeUrl.isEmpty) return;
    final uri = Uri.tryParse(storeUrl);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception catch (e) {
      Log.e('ForceUpdateScreen: failed to open store URL', error: e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = language;
    return PopScope(
      // A force-update screen must not be dismissible via the back button —
      // that would let the user route around a security/compatibility gate.
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          // Scrolls: a small screen with large text must still reach the
          // button, the only way out of here.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.system_update,
                  color: Colors.orangeAccent,
                  size: 64,
                ),
                const SizedBox(height: 24),
                Text(
                  strings.forceUpdateTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  strings.forceUpdateBody,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _openStore,
                  child: Text(strings.forceUpdateButton),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
