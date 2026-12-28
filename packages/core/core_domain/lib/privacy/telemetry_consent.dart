/// What the user agreed to send: analytics events and crash reports.
///
/// Pure data with no storage or UI: `ConsentCubit` (core_global_states)
/// keeps it, `flutter_base_runtime` asks for it and hands it to the
/// integrations. See doc/guides/privacy_consent.md.
library;

import 'package:meta/meta.dart';

/// A kind of data an integration sends off the device.
enum ConsentPurpose {
  /// Usage events and screen views (Firebase Analytics, an app's own
  /// analytics service).
  analytics,

  /// Crash and error reports with their log breadcrumbs (Crashlytics,
  /// Sentry).
  crashReports,
}

/// The user's answer for one [ConsentPurpose].
enum ConsentChoice { unknown, granted, denied }

/// How the app treats telemetry before the user has answered.
enum ConsentMode {
  /// Nothing is sent for a purpose until the user allows it. The base asks
  /// once, after the first screen, and the user can change it in Settings.
  /// The default, and what GDPR and similar laws expect for analytics and
  /// non-essential crash reporting.
  askFirst,

  /// Everything is allowed and nobody is asked: for apps whose users agreed
  /// elsewhere, such as an internal app covered by an employment contract.
  /// The app's owner, not the base, answers for that choice.
  notRequired,
}

/// The user's choices, one per [ConsentPurpose].
@immutable
final class TelemetryConsent {
  const TelemetryConsent([this._choices = const {}]);

  /// Reads [encode]'s output. Anything it does not recognise counts as
  /// unknown, so a damaged value asks again instead of granting.
  factory TelemetryConsent.decode(String? value) {
    if (value == null || value.isEmpty) return const TelemetryConsent();
    final choices = <ConsentPurpose, ConsentChoice>{};
    for (final part in value.split(';')) {
      final pair = part.split('=');
      if (pair.length != 2) continue;
      final purpose = ConsentPurpose.values.where((p) => p.name == pair[0]).firstOrNull;
      final choice = ConsentChoice.values.where((c) => c.name == pair[1]).firstOrNull;
      if (purpose != null && choice != null) choices[purpose] = choice;
    }
    return TelemetryConsent(choices);
  }

  /// Every purpose granted: what [ConsentMode.notRequired] uses.
  static const TelemetryConsent allGranted = TelemetryConsent({
    ConsentPurpose.analytics: ConsentChoice.granted,
    ConsentPurpose.crashReports: ConsentChoice.granted,
  });

  final Map<ConsentPurpose, ConsentChoice> _choices;

  ConsentChoice choiceFor(ConsentPurpose purpose) =>
      _choices[purpose] ?? ConsentChoice.unknown;

  /// True only for a purpose the user granted.
  bool allows(ConsentPurpose purpose) => choiceFor(purpose) == ConsentChoice.granted;

  /// True when one of [purposes] has no answer yet.
  bool needsAnswerFor(Iterable<ConsentPurpose> purposes) =>
      purposes.any((p) => choiceFor(p) == ConsentChoice.unknown);

  TelemetryConsent withChoice(ConsentPurpose purpose, ConsentChoice choice) =>
      TelemetryConsent({..._choices, purpose: choice});

  /// `analytics=granted;crashReports=denied`. Unknown purposes are left out.
  String encode() => [
    for (final p in ConsentPurpose.values)
      if (choiceFor(p) != ConsentChoice.unknown) '${p.name}=${choiceFor(p).name}',
  ].join(';');

  @override
  bool operator ==(Object other) =>
      other is TelemetryConsent &&
      ConsentPurpose.values.every((p) => choiceFor(p) == other.choiceFor(p));

  @override
  int get hashCode => Object.hashAll(ConsentPurpose.values.map(choiceFor));

  @override
  String toString() => 'TelemetryConsent(${encode()})';
}
