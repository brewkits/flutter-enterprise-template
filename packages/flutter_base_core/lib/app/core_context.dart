import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/log_util.dart';
export 'package:flutter_base_core/app/core_global.dart';

/// GlobalKey used to access the root navigator's NavigatorState.
/// Keeping this in core allows features and core utils to initiate
/// context-aware actions without depending on the app shell.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Returns the current [AppLocalizations], or `null` if the Navigator is not
/// yet mounted or there is no widgets binding at all (plain unit tests, a
/// background isolate), so [language] can fall back instead of throwing.
AppLocalizations? get languageOrNull {
  final BuildContext? context;
  try {
    context = rootNavigatorKey.currentState?.context;
    // GlobalKey lookups need WidgetsBinding; without one they throw.
    // ignore: avoid_catching_errors
  } on FlutterError {
    return null;
  }
  if (context == null) return null;
  return AppLocalizations.of(context);
}

/// Helper getter to access the current [AppLocalizations] object.
///
/// Safe to call anywhere in the widget tree. Falls back gracefully if the
/// Navigator has not yet mounted (e.g. during bootstrap).
AppLocalizations get language {
  final loc = languageOrNull;
  if (loc == null) {
    // Only log at debug level as this is expected during initial build/bootstrap.
    Log.d(
      '[CoreContext] language accessed before Navigator mount — using fallback.',
    );
    // Return a fallback safely by picking the first supported locale
    // instead of hardcoding a locale that might not be generated.
    return lookupAppLocalizations(AppLocalizations.supportedLocales.first);
  }
  return loc;
}
