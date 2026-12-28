import 'dart:async';

import 'package:core_global_states/consent_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_runtime/privacy/consent_sheet.dart';
import 'package:get_it/get_it.dart';

StreamSubscription<TelemetryConsent>? _consentChanges;

/// Reads the user's stored choices, hands them to the integrations and
/// keeps handing on every later change (from the consent sheet or
/// Settings). Runs after DI, in the app and in the background isolate.
Future<void> startConsent(GetIt di, AppExtensions extensions) async {
  try {
    final cubit = di.get<ConsentCubit>()
      ..configure(purposes: extensions.consentPurposes, mode: extensions.consentMode);
    await cubit.load();
    await _consentChanges?.cancel();
    _consentChanges = cubit.stream.listen((consent) => unawaited(applyConsentToIntegrations(consent)));
    await applyConsentToIntegrations(cubit.state);
  } on Object catch (e, stack) {
    // Nothing is sent while the choices are unknown, so a failure here
    // keeps the user's data on the device.
    Log.e("Consent: could not load the user's choices", error: e, stackTrace: stack);
  }
}

/// Shows the consent sheet when the user has not answered for a purpose the
/// app uses, and records the answer. Does nothing otherwise. Never throws.
Future<void> askConsentIfNeeded(GetIt di) async {
  try {
    if (!di.isRegistered<ConsentCubit>()) return;
    final cubit = di.get<ConsentCubit>();
    if (!cubit.needsAnswer) return;
    final context = rootNavigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    final answer = await showModalBottomSheet<Map<ConsentPurpose, bool>>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => PopScope(
        canPop: false,
        child: ConsentSheet(
          purposes: cubit.purposes,
          onSubmit: (choices) => Navigator.of(sheetContext).pop(choices),
        ),
      ),
    );
    if (answer != null) await cubit.choose(answer);
  } on Object catch (e, stack) {
    Log.e('Consent: could not ask', error: e, stackTrace: stack);
  }
}
