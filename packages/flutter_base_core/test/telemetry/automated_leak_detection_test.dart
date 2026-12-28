import 'package:flutter_base_core/presentation/base/base_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import '../helpers/test_leak_tracker.dart';

class _TestLeakCubit extends BaseCubit<String> {
  _TestLeakCubit() : super();
}

Future<void> _createAndCloseCubit(TestLeakTracker tracker) async {
  final cubit = _TestLeakCubit();
  tracker.watch(cubit, 'ProperlyClosedCubit');
  await cubit.close();
}

void main() {
  group('Automated Memory Leak Detection', () {
    test('assertNoLeaks - passes when cubit is properly closed and has no strong references', () async {
      final tracker = TestLeakTracker();
      
      await _createAndCloseCubit(tracker);

      // Asserting should pass cleanly because there are no strong references to the cubit
      await expectLater(tracker.assertNoLeaks(), completes);
    });

    test('assertNoLeaks - fails with AssertionError when strong reference is leaked', () async {
      final tracker = TestLeakTracker();
      final anchor = <Object>[];

      {
        final cubit = _TestLeakCubit();
        tracker.watch(cubit, 'LeakedCubit');
        await cubit.close();
        
        // Keep a strong reference in a heap-allocated list to prevent GC
        anchor.add(cubit);
      }

      // Asserting should throw an AssertionError because cubit is held in anchor
      await expectLater(
        tracker.assertNoLeaks(),
        throwsA(isA<AssertionError>().having(
          (e) => e.message.toString(),
          'message',
          contains('LeakedCubit'),
        )),
      );

      // Keep anchor alive
      expect(anchor, isNotEmpty);
    });
  });
}
