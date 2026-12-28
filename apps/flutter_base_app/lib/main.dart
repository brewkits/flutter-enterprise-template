import 'package:flutter_base_firebase/flutter_base_firebase.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart' show runFlutterBaseBackgroundSync;
import 'package:flutter_base_runtime/run_flutter_base.dart';
import 'package:flutter_base_security/flutter_base_security.dart';
import 'package:flutter_base_sentry/flutter_base_sentry.dart';

/// The reference app: the base with Firebase, Sentry and device security.
/// `--dart-define=ENABLE_FIREBASE=false` or `ENABLE_SENTRY=false` leaves
/// that integration out.
const referenceExtensions = AppExtensions(
  integrations: [
    if (bool.fromEnvironment('ENABLE_SENTRY', defaultValue: true)) SentryIntegration(),
    if (bool.fromEnvironment('ENABLE_FIREBASE', defaultValue: true)) FirebaseIntegration(),
    SecurityIntegration(),
  ],
  backgroundSync: referenceBackgroundSync,
  // Firebase Analytics may use the advertising id; Info.plist has
  // NSUserTrackingUsageDescription.
  requestsTracking: true,
);

void main() => runFlutterBase(extensions: referenceExtensions);

/// The background outbox sync with the same integrations.
@pragma('vm:entry-point')
Future<bool> referenceBackgroundSync(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input, extensions: referenceExtensions);
