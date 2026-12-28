import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:freerasp/freerasp.dart';

/// Splits a comma-separated config string (cert hashes, bundle IDs) into a
/// trimmed, non-empty list. Top-level and pure so it's testable without
/// touching the real Talsec native plugin, which [AppSecurityService] is
/// otherwise tightly coupled to (and which calls `exit(1)` on a threat).
List<String> parseCommaSeparatedList(String value) {
  return value
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
}

/// A service that manages runtime threat protection and security sentinel (freeRASP).
///
/// Under compilation with `-d ENABLE_RASP=true`, this service registers a threat
/// callback listener and boots the Talsec security daemon.
class AppSecurityService {
  AppSecurityService({
    @visibleForTesting bool enabled = const bool.fromEnvironment('ENABLE_RASP'),
    @visibleForTesting void Function()? terminate = kDebugMode ? null : _exit,
  }) : _enabled = enabled,
       _terminate = terminate;

  final bool _enabled;

  /// Ends the process; null in debug builds, which only record the threat.
  final void Function()? _terminate;

  static void _exit() => exit(1);

  final _threats = <String>{};

  /// Threats freeRASP reported in this run. In release builds most of them
  /// end the process first; in debug builds they stay here.
  Set<String> get detectedThreats => Set.unmodifiable(_threats);

  /// Starts the freeRASP (Talsec) monitoring daemon.
  Future<void> initialize() async {
    if (!_enabled) {
      Log.d('AppSecurityService: freeRASP threat monitoring is disabled compile-time.');
      return;
    }

    try {
      final isProd = environment.flavor == Flavor.production;
      Log.d('AppSecurityService: Initializing freeRASP (isProd: $isProd)');

      final androidHashes = parseCommaSeparatedList(environment.raspAndroidCertHashes);
      final iosBundles = parseCommaSeparatedList(environment.raspIosBundleIds);

      final config = TalsecConfig(
        androidConfig: AndroidConfig(
          packageName: environment.raspAndroidPackageName,
          signingCertHashes: androidHashes,
        ),
        iosConfig: IOSConfig(
          bundleIds: iosBundles,
          teamId: environment.raspIosTeamId,
        ),
        watcherMail: environment.raspWatcherMail,
        isProd: isProd,
      );

      final callback = ThreatCallback(
        onAppIntegrity: () {
          Log.e('AppSecurityService: Threat detected: App Integrity breach!');
          _handleThreat('app_integrity');
        },
        onObfuscationIssues: () {
          Log.e('AppSecurityService: Threat detected: Obfuscation missing or broken!');
          _handleThreat('obfuscation');
        },
        onDebug: () {
          Log.e('AppSecurityService: Threat detected: Debugger attached!');
          _handleThreat('debugger');
        },
        onDeviceBinding: () {
          Log.e('AppSecurityService: Threat detected: Device binding violated!');
          _handleThreat('device_binding');
        },
        onHooks: () {
          Log.e('AppSecurityService: Threat detected: Hooking framework detected!');
          _handleThreat('hooking');
        },
        onPasscode: () {
          Log.w('AppSecurityService: Security warning: Passcode is not set!');
        },
        onPrivilegedAccess: () {
          Log.e('AppSecurityService: Threat detected: Root/Jailbreak access detected!');
          _handleThreat('privileged_access');
        },
        onSimulator: () {
          Log.e('AppSecurityService: Threat detected: Emulator/Simulator detected!');
          if (isProd) {
            _handleThreat('simulator');
          }
        },
        onUnofficialStore: () {
          Log.w('AppSecurityService: Threat warning: App installed from unofficial store!');
        },
      );

      await Talsec.instance.attachListener(callback);
      await Talsec.instance.start(config);
      Log.d('AppSecurityService: freeRASP threat monitoring started successfully.');
    } on Object catch (e, stack) {
      Log.e('AppSecurityService: Failed to start freeRASP', error: e, stackTrace: stack);
    }
  }

  void _handleThreat(String threatType) {
    _threats.add(threatType);
    _terminate?.call();
  }
}
