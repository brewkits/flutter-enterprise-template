import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

export 'package:core_domain/privacy/telemetry_consent.dart';

/// The user's analytics and crash-report choices, kept in [LocalStorage].
///
/// `flutter_base_runtime` calls [configure] with the purposes the app's
/// integrations use and the app's [ConsentMode], then [load]. The consent
/// sheet and the Settings page change it with [choose]; the runtime passes
/// every change on to the integrations.
@lazySingleton
class ConsentCubit extends Cubit<TelemetryConsent> {
  ConsentCubit(this._storage) : super(const TelemetryConsent());

  final LocalStorage _storage;

  Set<ConsentPurpose> _purposes = const {};
  ConsentMode _mode = ConsentMode.askFirst;
  bool _loaded = false;

  /// What this app sends: the union of its integrations' purposes.
  Set<ConsentPurpose> get purposes => _purposes;

  ConsentMode get mode => _mode;

  /// True once [load] has read the stored choices.
  bool get loaded => _loaded;

  /// True when the user should be asked: the app sends something, asks
  /// first, and one of its purposes has no answer yet.
  bool get needsAnswer =>
      _loaded && _mode == ConsentMode.askFirst && state.needsAnswerFor(_purposes);

  /// True when Settings should offer the switches.
  bool get userCanChoose => _mode == ConsentMode.askFirst && _purposes.isNotEmpty;

  void configure({required Set<ConsentPurpose> purposes, required ConsentMode mode}) {
    _purposes = Set.unmodifiable(purposes);
    _mode = mode;
  }

  /// Reads the stored choices. With [ConsentMode.notRequired] everything is
  /// granted and nothing is read. A failed read counts as no answer, so the
  /// user is asked again rather than assumed to agree.
  Future<void> load() async {
    if (_mode == ConsentMode.notRequired) {
      _loaded = true;
      emit(TelemetryConsent.allGranted);
      return;
    }
    TelemetryConsent stored;
    try {
      stored = TelemetryConsent.decode(await _storage.read<String>(StorageKey.telemetryConsent));
    } on Object {
      stored = const TelemetryConsent();
    }
    _loaded = true;
    emit(stored);
  }

  /// Records the user's answers, one per purpose in [choices], and keeps
  /// them. A purpose left out keeps its earlier answer.
  Future<void> choose(Map<ConsentPurpose, bool> choices) async {
    var next = state;
    choices.forEach((purpose, granted) {
      next = next.withChoice(purpose, granted ? ConsentChoice.granted : ConsentChoice.denied);
    });
    emit(next);
    await _storage.write(StorageKey.telemetryConsent, next.encode());
  }

  /// [choose] with the same answer for every purpose the app uses.
  Future<void> chooseAll({required bool granted}) =>
      choose({for (final p in _purposes) p: granted});
}
