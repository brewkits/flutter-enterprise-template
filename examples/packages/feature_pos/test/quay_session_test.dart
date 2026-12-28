import 'package:core_global_states/session_repository.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/presentation/quay_session_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';
import 'support/quay_harness.dart';

/// The till's session follows whoever is signed in.
void main() {
  late QuayHarness h;
  late SessionRepository sessions;
  late QuaySessionCubit cubit;

  setUp(() async {
    h = await QuayHarness.start();
    sessions = SessionRepository(h.tokenCache);
    cubit = QuaySessionCubit(h.repo, h.connectivity, FakeBackgroundDelivery(), sessions: sessions);
  });
  tearDown(() async {
    await cubit.close();
    sessions.close();
    await h.dispose();
  });

  test('a session end forgets the shift; the next cashier starts on their own', () async {
    await cubit.start();
    await cubit.openShift(const Stall(id: 'stall_a', name: 'A'));
    final alices = cubit.state.shift!;

    await h.logout();
    sessions.invalidate();
    await sessions.sessionEndSettled;
    expect(cubit.state.shift, isNull);
    expect(cubit.state.loading, isTrue, reason: 'nothing of the last cashier is on screen');

    await h.login('bob@example.com');
    await cubit.start();
    expect(cubit.state.loading, isFalse);
    expect(cubit.state.shift, isNull, reason: "Bob does not get Alice's shift");

    await h.logout();
    await h.login('alice@example.com');
    await cubit.start();
    expect(cubit.state.shift?.id, alices.id, reason: 'a changed account reloads, even without a reset');
  });
}
