import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_base_core/storage/local_storage/local_storage.dart';
import 'package:flutter_base_core/storage/local_storage/storage_key.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/utils/mixins/cubit_auto_dispose_mixin.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// A mixin for [Cubit] or [Bloc] to automatically persist and restore its state.
/// [FIX GOD-MODE]: Race-condition safe restoration & deterministic storage.
mixin PersistenceMixin<T>
    on Cubit<DataState<T>>, CubitAutoDisposeMixin<DataState<T>> {
  Timer? _persistenceTimer;
  StreamSubscription<DataState<T>>? _sub;

  StorageKey get persistenceKey;
  Map<String, dynamic>? toJson(T state);
  T? fromJson(Map<String, dynamic> json);

  @override
  Future<void> close() {
    _persistenceTimer?.cancel();
    return super.close();
  }

  void setupPersistence(LocalStorage storage) {
    _sub?.cancel();
    _sub = autoDispose(
      stream.listen((state) {
        _persistenceTimer?.cancel();

        _persistenceTimer = Timer(const Duration(seconds: 1), () async {
          if (isClosed) return;

          try {
            // Only persist successful data states.
            // Persisting loading/error states is usually an anti-pattern.
            await state.maybeWhen(
              success: (data) async {
                final sortedData = _recursiveSort(toJson(data));
                if (sortedData == null) return;

                // Encode once — rawJson already holds the final string.
                // compute(jsonEncode, sortedData) would re-encode the same
                // data for no gain and wastes a background isolate launch.
                final jsonStr = jsonEncode(sortedData);

                if (!isClosed) {
                  await storage.write(persistenceKey, jsonStr);
                }
              },
              orElse: () {},
            );
          } on Object catch (e) {
            Log.e('PersistenceMixin: Save error', error: e);
          }
        });
      }),
    );
  }

  /// [FIX GOD-MODE]: Race-condition safe restoration.
  /// Only restores from disk if the Cubit hasn't performed any new actions.
  Future<void> restoreState(LocalStorage storage) async {
    try {
      final raw = await storage.read<String>(persistenceKey);

      // CRITICAL: Only restore if the current state is still INITIAL.
      // If the state is already LOADING or SUCCESS (from a fast network call),
      // DO NOT overwrite with stale disk data.
      final isInitial = state.maybeWhen(
        initial: () => true,
        orElse: () => false,
      );
      if (raw != null && !isClosed && isInitial) {
        final json = (raw.length > 5000 && !kIsWeb)
            ? await compute(
                (s) => jsonDecode(s) as Map<String, dynamic>,
                raw,
              )
            : jsonDecode(raw) as Map<String, dynamic>;

        final restoredData = fromJson(json);
        final stillInitial = state.maybeWhen(
          initial: () => true,
          orElse: () => false,
        );
        if (restoredData != null && !isClosed && stillInitial) {
          emit(DataState.success(restoredData));
          Log.d(
            'PersistenceMixin: Successfully restored state for $persistenceKey',
          );
        }
      }
    } on Object catch (e) {
      Log.e('PersistenceMixin: Restore error', error: e);
    }
    setupPersistence(storage);
  }

  dynamic _recursiveSort(dynamic item, [Set<Object>? visited]) {
    if (item == null) return null;
    final currentVisited = visited ?? <Object>{};
    if (item is Map || item is List) {
      if (currentVisited.contains(item)) return '[Circular]';
      currentVisited.add(item as Object);
    }
    if (item is Map) {
      final sortedMap = <String, dynamic>{};
      final keys = item.keys.map((k) => k.toString()).toList()..sort();
      for (final key in keys) {
        sortedMap[key] = _recursiveSort(item[key], currentVisited);
      }
      return sortedMap;
    } else if (item is List) {
      return item.map((e) => _recursiveSort(e, currentVisited)).toList();
    }
    return item;
  }
}
