import 'dart:async';

import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_error/core_error.dart';

/// Emits cached data immediately, then fetches from network and emits fresh data.
///
/// This provides an "Offline-First" user experience:
/// 1. Immediately shows what's in the local database (if any).
/// 2. Fetches fresh data from the API in the background.
/// 3. Updates the local database and the UI with the fresh data.
///
/// [loadFromCache]: Logic to read from local storage (e.g. Drift, SecureStorage).
/// [fetchFromNetwork]: Logic to call the remote API.
/// [saveToCache]: Logic to persist fresh remote data to local storage.
/// [shouldFetch]: Optional predicate to decide if network fetch is needed.
/// Defaults to true if null.
/// [onFetchFailed]: Optional callback invoked when the network fetch fails but
/// cached data was already successfully emitted. Useful for dispatching Toast errors.
Stream<DataState<T>> networkBoundResource<T>({
  required Future<T?> Function() loadFromCache,
  required Future<T> Function() fetchFromNetwork,
  required Future<void> Function(T data) saveToCache,
  bool Function(T? cachedData)? shouldFetch,
  void Function(ApiException)? onFetchFailed,
}) async* {
  // 1. Emit loading state
  yield DataState<T>.loading();

  // 2. Load and emit cached data (if exists)
  T? cachedData;
  try {
    cachedData = await loadFromCache();
    if (cachedData != null) {
      yield DataState.success(cachedData);
    }
  } on Exception catch (_) {
    // If cache loading fails, we proceed to network anyway.
  }

  // 3. Decide if we should fetch from network
  final fetch = shouldFetch?.call(cachedData) ?? true;
  if (!fetch) return;

  // 4. Fetch from network, save, and emit
  try {
    final remoteData = await fetchFromNetwork();
    await saveToCache(remoteData);
    yield DataState.success(remoteData);
  } on ApiException catch (e) {
    if (cachedData != null) {
      // Offline-first: if we have cache, DO NOT emit error and override the success state.
      // Instead, invoke the callback so the caller can dispatch a Toast/Snackbar.
      onFetchFailed?.call(e);
    } else {
      yield DataState.error(
        ErrorMessage(message: e.message ?? e.toString(), apiCode: e.code),
      );
    }
  } on Exception catch (e) {
    if (cachedData != null) {
      onFetchFailed?.call(ApiException(message: e.toString()));
    } else {
      yield DataState.error(ErrorMessage(message: e.toString()));
    }
  }
}
