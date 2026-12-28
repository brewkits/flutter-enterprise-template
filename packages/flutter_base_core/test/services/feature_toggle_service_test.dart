import 'package:core_domain/domain/feature_flag.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/services/feature_toggle_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _Env extends Fake implements IEnvironment {
  _Env(this.flavor);

  @override
  final Flavor flavor;
}

void main() {
  const flag = FeatureFlag.enableNewOnboarding;
  late InMemoryLocalStorage storage;
  late LocalFeatureToggleService flags;

  setUp(() async {
    environment = _Env(Flavor.dev);
    storage = InMemoryLocalStorage();
    flags = LocalFeatureToggleService(storage);
    await flags.init();
  });

  test('without a server every flag has its default', () async {
    await flags.fetchAndActivate();
    for (final f in FeatureFlag.values) {
      expect(flags.isEnabled(f), featureToggleDefaults[f.remoteKey], reason: f.remoteKey);
    }
    expect(flags.getString('unknown'), isEmpty);
    expect(flags.getJsonConfig('unknown'), isEmpty);
  });

  test('a QA override is announced, kept over a restart, and can be cleared', () async {
    final seen = <bool>[];
    flags.onFlagChanged(flag).listen(seen.add);
    await flags.setLocalOverride(flag, value: true);

    final restarted = LocalFeatureToggleService(storage);
    await restarted.init();
    expect(restarted.isEnabled(flag), isTrue);
    expect(restarted.getLocalOverride(flag), isTrue);

    await flags.clearLocalOverride(flag);
    await flags.setLocalOverride(flag, value: true);
    await flags.clearAllLocalOverrides();
    await pumpEventQueue();
    expect(seen, [true, false, true, false]);
    expect(storage.values[StorageKey.debugFlagOverrides], isNull);
  });

  test('production ignores overrides', () async {
    await flags.setLocalOverride(flag, value: true);
    environment = _Env(Flavor.production);
    final production = LocalFeatureToggleService(storage);
    await production.init();
    await production.setLocalOverride(flag, value: true);
    await production.clearLocalOverride(flag);
    await production.clearAllLocalOverrides();
    expect(production.isEnabled(flag), isFalse);
  });

  test('unreadable stored overrides do not stop the start', () async {
    for (final stored in ['not json', '[1]', '{"a": "yes"}']) {
      await storage.write(StorageKey.debugFlagOverrides, stored);
      await LocalFeatureToggleService(storage).init();
    }
  });
}
