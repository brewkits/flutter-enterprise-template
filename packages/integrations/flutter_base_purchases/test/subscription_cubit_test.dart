import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_purchases/flutter_base_purchases.dart';
import 'package:flutter_base_purchases/src/subscription_repository.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_store.dart';

class _Client implements IRestClient {
  _Client(this.server, this.auth);

  final MockServer server;
  final AuthenticationCubit auth;
  final tokens = <int, String>{};

  @override
  Dio getDio({String? customUrl, bool isUpload = false}) =>
      Dio(BaseOptions(baseUrl: server.baseUri.toString()))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              options.headers['Authorization'] = 'Bearer ${tokens[currentUser]}';
              options.headers['X-Idempotency-Key'] = '${DateTime.now().microsecondsSinceEpoch}';
              handler.next(options);
            },
          ),
        );

  int currentUser = 1;

  @override
  Dio getDioForDownload() => getDio();
}

/// Subscriptions against the stateful mock backend; only the store is fake.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockServer server;
  late AuthenticationCubit auth;
  late _Client client;
  late InMemoryLocalStorage storage;
  late FakeStore store;
  late SubscriptionCubit cubit;
  late List<ApiCode> notices;
  const monthly = StoreProduct(
    id: 'pro_month',
    title: 'Pro',
    description: '',
    price: r'$4.99',
  );

  /// The app started again on the same phone.
  Future<void> launch() async {
    cubit = SubscriptionCubit(
      store,
      SubscriptionRepository(SubscriptionRemoteDataSource(client)),
      auth,
      storage,
      retryAfter: const Duration(milliseconds: 60),
    );
    notices = [];
    cubit.notices.listen(notices.add);
    await cubit.start();
    await cubit.refresh();
  }

  void signIn(int user) {
    client.currentUser = user;
    auth.setAuthenticated(CoreUser(id: user, email: '', name: ''));
  }

  Future<void> until(bool Function() done, String what) async {
    for (var i = 0; i < 400 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(done(), isTrue, reason: what);
  }

  void leaveAndReturn() {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(s);
    }
  }

  setUp(() async {
    HttpOverrides.global = null;
    server = await MockServer.start(
      config: const ServerConfig(requireHmac: false, requireApiKey: false),
    );
    auth = AuthenticationCubit(SessionRepository(TokenCache()));
    client = _Client(server, auth);
    client.tokens[1] = server.auth.login('alice@example.com', 'password123').accessToken;
    client.tokens[2] = server.auth.login('bob@example.com', 'password123').accessToken;
    storage = InMemoryLocalStorage();
    store = FakeStore(server.billing);
    signIn(1);
    await launch();
  });
  tearDown(() async {
    await cubit.close();
    await server.close();
  });

  test(
    'a purchase unlocks after the backend granted it, and is then finished',
    () async {
      expect(cubit.state.isActive, isFalse);
      await cubit.buy(monthly);
      await until(() => store.finished.isNotEmpty, 'finished');
      expect(cubit.state.isActive, isTrue);
      expect(cubit.state.phase, PurchasePhase.idle);
      expect(cubit.willBeChargedAgain, isTrue);
      expect(notices, [ApiCode.subscriptionActive]);
      expect(
        server.billing.purchases.values.single.accountToken,
        server.billing.accountTokenOf(1),
      );
    },
  );

  test('somebody who pays already is not sold a second subscription', () async {
    await cubit.buy(monthly);
    await until(() => cubit.state.isActive, 'active');
    await cubit.buy(monthly);
    expect(store.sheets, 1);
    // Also when this phone does not know yet.
    server.billing.purchases.clear();
    await cubit.refresh();
    final elsewhere = server.billing.sell(
      'pro_year',
      expiresAt: DateTime.now().add(const Duration(days: 9)),
    );
    server.billing.redeem(
      1,
      store: 'google_play',
      productId: 'pro_year',
      token: elsewhere,
    );
    await cubit.buy(monthly);
    expect(store.sheets, 1);
    expect(notices.last, ApiCode.subscriptionActive);
  });

  test(
    'server down after the payment: not finished, not sold again, granted once it answers',
    () async {
      server.chaos.rejectPathPrefix = '/v1/subscription/purchases';
      server.chaos.rejectStatus = 503;
      await cubit.buy(monthly);
      await until(
        () => notices.contains(ApiCode.purchaseBeingConfirmed),
        'told',
      );
      expect(cubit.state.isActive, isFalse);
      expect(cubit.state.phase, PurchasePhase.confirming);
      expect(store.finished, isEmpty);
      await cubit.buy(monthly);
      expect(store.sheets, 1);

      server.chaos.rejectPathPrefix = null;
      await until(() => store.finished.length == 1, 'granted by the retry');
      expect(cubit.state.isActive, isTrue);
    },
  );

  test(
    'the answer is lost after the grant: the retry grants nothing twice',
    () async {
      server.chaos.dropAfterCommitNext = 1;
      await cubit.buy(monthly);
      await until(() => store.finished.length == 1, 'finished');
      expect(server.billing.redeemCalls, 2);
      expect(cubit.state.isActive, isTrue);
    },
  );

  test(
    'killed between the payment and the confirmation: the next start delivers it',
    () async {
      server.chaos.closeNext = 1000;
      await store.buy(monthly, accountToken: server.billing.accountTokenOf(1));
      await cubit.close();
      server.chaos.closeNext = 0;
      expect(server.billing.redeemCalls, 0);
      await launch();
      await until(() => store.finished.length == 1, 'delivered');
      expect(cubit.state.isActive, isTrue);
    },
  );

  test(
    'bought by A, then B signs in: B gets nothing, A gets it back',
    () async {
      server.chaos.rejectPathPrefix = '/v1/subscription/purchases';
      server.chaos.rejectStatus = 503;
      await cubit.buy(monthly);
      await until(
        () => notices.contains(ApiCode.purchaseBeingConfirmed),
        'told',
      );
      server.chaos.rejectPathPrefix = null;
      signIn(2);
      await until(() => server.billing.redeemCalls > 0, 'asked for B');
      await cubit.refresh();
      expect(cubit.state.isActive, isFalse);
      expect(cubit.willBeChargedAgain, isFalse);
      expect(store.finished, isEmpty);

      signIn(1);
      await until(() => store.finished.length == 1, "A's");
      expect(cubit.state.isActive, isTrue);
    },
  );

  test(
    'a payment that is still to come unlocks nothing until it is paid',
    () async {
      store.outcome = StorePurchaseStatus.pending;
      await cubit.buy(monthly);
      await until(() => cubit.state.phase == PurchasePhase.pending, 'pending');
      expect(notices, [ApiCode.purchasePending]);
      await cubit.buy(monthly);
      expect(store.sheets, 1);

      final MapEntry(key: token, value: purchase) = server.billing.purchases.entries.single;
      purchase.paid = true;
      store.emit([
        StorePurchase(
          productId: 'pro_month',
          token: token,
          status: StorePurchaseStatus.purchased,
        ),
      ]);
      await until(() => cubit.state.isActive, 'paid');
      expect(cubit.state.phase, PurchasePhase.idle);
    },
  );

  test('a payment the user gave up on does not block the next one for ever', () async {
    store.outcome = StorePurchaseStatus.pending;
    await cubit.buy(monthly);
    await until(() => cubit.state.phase == PurchasePhase.pending, 'pending');
    leaveAndReturn();
    await until(() => cubit.state.phase == PurchasePhase.idle, 'no longer waiting');
    store.outcome = StorePurchaseStatus.purchased;
    await cubit.buy(monthly);
    await until(() => cubit.state.isActive, 'bought');
    expect(notices, [ApiCode.purchasePending, ApiCode.subscriptionActive]);
  });

  test(
    'cancelled is silent; failed and a store that does not open are told',
    () async {
      store.outcome = StorePurchaseStatus.canceled;
      await cubit.buy(monthly);
      await until(() => cubit.state.phase == PurchasePhase.idle, 'idle');
      expect(notices, isEmpty);
      store.outcome = StorePurchaseStatus.failed;
      await cubit.buy(monthly);
      await until(() => notices.length == 1, 'failed');
      store.buyFailure = StateError('no sheet');
      await cubit.buy(monthly);
      await until(() => notices.length == 2, 'not opened');
      expect(notices.toSet(), {ApiCode.purchaseFailed});
      expect(cubit.state.phase, PurchasePhase.idle);
    },
  );

  test('restore: found on another phone, nothing to find, no store', () async {
    await cubit.restore();
    await pumpEventQueue();
    expect(notices.last, ApiCode.nothingToRestore);
    store.available = false;
    await cubit.restore();
    await pumpEventQueue();
    expect(notices.last, ApiCode.storeUnavailable);
    store.available = true;
    server.billing.sell(
      'pro_month',
      accountToken: server.billing.accountTokenOf(1),
      expiresAt: DateTime.now().add(const Duration(days: 3)),
    );
    await cubit.restore();
    await pumpEventQueue();
    expect(notices.last, ApiCode.subscriptionActive);
    expect(cubit.state.isActive, isTrue);
  });

  test('offline, what was paid for still counts until it ends', () async {
    await cubit.buy(monthly);
    await until(() => cubit.state.isActive, 'active');
    await cubit.close();
    server.chaos.closeNext = 1000;
    await launch();
    expect(cubit.state.isActive, isTrue);
    final entitlement = cubit.state.entitlement!;
    expect(
      entitlement.isActiveAt(DateTime.now().add(const Duration(days: 31))),
      isFalse,
    );
    // Not for somebody else on the same phone.
    signIn(2);
    await cubit.refresh();
    expect(cubit.state.isActive, isFalse);
  });

  test(
    'a store that fails to finish has not cost the user anything; it is finished later',
    () async {
      store.finishFailure = StateError('billing service gone');
      await cubit.buy(monthly);
      await until(() => cubit.state.isActive, 'active');
      store.finishFailure = null;
      await until(() => store.finished.isNotEmpty, 'finished later');
    },
  );

  test(
    'back in the app: a subscription cancelled in the store is seen',
    () async {
      await cubit.buy(monthly);
      await until(() => cubit.willBeChargedAgain, 'renews');
      server.billing.purchases.values.single.willRenew = false;
      leaveAndReturn();
      await until(() => !cubit.willBeChargedAgain, 'no longer renews');
      expect(cubit.state.isActive, isTrue);
    },
  );
}
