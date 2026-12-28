import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_base_core/presentation/base/base_cubit.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_base_core/utils/mixins/persistence_mixin.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _Draft extends BaseCubit<Map<String, dynamic>> with PersistenceMixin<Map<String, dynamic>> {
  @override
  StorageKey get persistenceKey => StorageKey.appSetting;
  @override
  Map<String, dynamic>? toJson(Map<String, dynamic> state) => state.isEmpty ? null : state;
  @override
  Map<String, dynamic>? fromJson(Map<String, dynamic> json) => json;

  void show(Map<String, dynamic> value) => emit(DataState.success(value));
  void load() => emit(const DataState.loading());
}

void main() {
  testWidgets('the last data is saved a second after it stops changing, and restored', (tester) async {
    final storage = InMemoryLocalStorage();
    final cubit = _Draft();
    await cubit.restoreState(storage);
    cubit
      ..show({'text': 'a'})
      ..show({'z': [1, {'b': 1, 'a': null}], 'text': 'ab'});
    await tester.pump(const Duration(milliseconds: 900));
    expect(storage.values, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    expect(storage.values[StorageKey.appSetting], '{"text":"ab","z":[1,{"a":null,"b":1}]}');

    cubit.load();
    await tester.pump(const Duration(seconds: 2));
    expect(storage.values[StorageKey.appSetting], contains('ab'), reason: 'loading is not saved');
    await cubit.close();

    final next = _Draft();
    await next.restoreState(storage);
    expect(next.state.maybeWhen(success: (d) => d['text'], orElse: () => null), 'ab');
    await next.close();
  });

  test('fresh data is not replaced by the saved, and unreadable data is ignored', () async {
    final storage = InMemoryLocalStorage();
    await storage.write(StorageKey.appSetting, '{"text":"old"}');
    final busy = _Draft()..load();
    await busy.restoreState(storage);
    expect(busy.state, const DataState<Map<String, dynamic>>.loading());
    await busy.close();

    for (final broken in ['{', '[1]']) {
      await storage.write(StorageKey.appSetting, broken);
      final cubit = _Draft();
      await cubit.restoreState(storage);
      expect(cubit.state, const DataState<Map<String, dynamic>>.initial());
      await cubit.close();
    }
  });
}
