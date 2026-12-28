import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter_test/flutter_test.dart';

/// The user's privacy choices as stored on the device. Reading them wrong
/// would send data the user did not allow, so unreadable input must always
/// mean "not answered", never "granted".
void main() {
  const analytics = ConsentPurpose.analytics;
  const crash = ConsentPurpose.crashReports;

  test('nothing stored means nothing answered and nothing allowed', () {
    for (final stored in [null, '']) {
      final consent = TelemetryConsent.decode(stored);
      expect(consent.choiceFor(analytics), ConsentChoice.unknown);
      expect(consent.allows(crash), isFalse);
      expect(consent.needsAnswerFor({analytics, crash}), isTrue);
    }
  });

  test('choices survive a round trip through storage', () {
    final consent = const TelemetryConsent()
        .withChoice(analytics, ConsentChoice.denied)
        .withChoice(crash, ConsentChoice.granted);

    final read = TelemetryConsent.decode(consent.encode());

    expect(read, consent);
    expect(read.allows(analytics), isFalse);
    expect(read.allows(crash), isTrue);
    expect(read.needsAnswerFor({analytics, crash}), isFalse);
  });

  test('garbage and values from a newer app version are ignored, never granted', () {
    final read = TelemetryConsent.decode(
      'analytics=granted;location=granted;crashReports=maybe;=;broken',
    );

    expect(read.allows(analytics), isTrue);
    expect(read.choiceFor(crash), ConsentChoice.unknown);
    expect(read.encode(), 'analytics=granted');
  });

  test('withChoice returns a new value and leaves the original as it was', () {
    const original = TelemetryConsent();
    final changed = original.withChoice(crash, ConsentChoice.granted);

    expect(original.allows(crash), isFalse);
    expect(changed.allows(crash), isTrue);
  });

  test('allGranted allows every purpose; equality ignores how a value was built', () {
    expect(ConsentPurpose.values.every(TelemetryConsent.allGranted.allows), isTrue);
    final built = const TelemetryConsent()
        .withChoice(crash, ConsentChoice.granted)
        .withChoice(analytics, ConsentChoice.granted);
    expect(built, TelemetryConsent.allGranted);
    expect(built.hashCode, TelemetryConsent.allGranted.hashCode);
    expect(const TelemetryConsent(), isNot(TelemetryConsent.allGranted));
  });
}
