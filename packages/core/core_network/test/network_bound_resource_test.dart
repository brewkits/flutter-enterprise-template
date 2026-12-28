import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_error/core_error.dart';
import 'package:core_network/network_bound_resource.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('networkBoundResource', () {
    test('emits loading, cache success, then network success', () async {
      final states = <DataState<String>>[];

      final stream = networkBoundResource<String>(
        loadFromCache: () async => 'cache_data',
        fetchFromNetwork: () async => 'network_data',
        saveToCache: (data) async {},
      );

      await for (final state in stream) {
        states.add(state);
      }

      expect(states.length, 3);
      expect(states[0], const DataState<String>.loading());
      expect(states[1], const DataState<String>.success('cache_data'));
      expect(states[2], const DataState<String>.success('network_data'));
    });

    test(
      'does not emit network error if cache exists (Offline First UX)',
      () async {
        final states = <DataState<String>>[];
        ApiException? caughtError;

        final stream = networkBoundResource<String>(
          loadFromCache: () async => 'cache_data',
          fetchFromNetwork: () async =>
              throw ApiException(message: 'Network failed'),
          saveToCache: (data) async {},
          onFetchFailed: (e) {
            caughtError = e;
          },
        );

        await for (final state in stream) {
          states.add(state);
        }

        expect(states.length, 2);
        expect(states[0], const DataState<String>.loading());
        expect(states[1], const DataState<String>.success('cache_data'));
        expect(caughtError, isNotNull);
        expect(caughtError!.message, 'Network failed');
      },
    );

    test('emits network error if cache does not exist', () async {
      final states = <DataState<String>>[];

      final stream = networkBoundResource<String>(
        loadFromCache: () async => null,
        fetchFromNetwork: () async =>
            throw ApiException(message: 'Network failed'),
        saveToCache: (data) async {},
      );

      await for (final state in stream) {
        states.add(state);
      }

      expect(states.length, 2);
      expect(states[0], const DataState<String>.loading());
      expect(
        states[1].mapOrNull(error: (e) => e.error.message),
        'Network failed',
      );
    });
  });
}
