import 'dart:async';
import 'dart:convert';

import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:equatable/equatable.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_purchases/src/entitlement.dart';
import 'package:flutter_base_purchases/src/purchase_store.dart';
import 'package:flutter_base_purchases/src/subscription_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum PurchasePhase {
  idle,

  /// The store's payment sheet is open.
  buying,

  /// The user has not paid yet: cash at a shop, a parent's approval.
  pending,

  /// Paid; the backend has not confirmed it yet.
  confirming,
}

class SubscriptionState extends Equatable {
  const SubscriptionState({this.entitlement, this.phase = PurchasePhase.idle});

  /// Null while signed out, or not known yet.
  final Entitlement? entitlement;
  final PurchasePhase phase;

  /// Whether to unlock what the subscription gives.
  bool get isActive => entitlement?.isActiveAt(DateTime.now()) ?? false;

  @override
  List<Object?> get props => [entitlement, phase];
}

/// The signed-in user's subscription, for the whole app: a page unlocks its
/// content with `BlocBuilder<SubscriptionCubit, SubscriptionState>` and
/// [SubscriptionState.isActive].
///
/// What the store says never unlocks anything: each purchase goes to the
/// backend, and only its answer counts. A purchase is finished at the store
/// after that, never before, so whatever interrupts (offline, the app
/// killed, a server error, somebody else signed in) it comes back and is
/// tried again.
class SubscriptionCubit extends Cubit<SubscriptionState> implements IStoreSubscription {
  SubscriptionCubit(
    this._store,
    this._repository,
    this._authentication,
    this._storage, {
    this.retryAfter = const Duration(seconds: 30),
  }) : super(const SubscriptionState());

  final PurchaseStore _store;
  final SubscriptionRepository _repository;
  final AuthenticationCubit _authentication;
  final LocalStorage _storage;

  /// How long after a failed confirmation the next one is tried, while the
  /// app stays open. It is also tried on every return to the app.
  final Duration retryAfter;

  final _notices = StreamController<ApiCode>.broadcast();

  /// What to tell the user after something they did on the paywall.
  Stream<ApiCode> get notices => _notices.stream;

  /// Paid, and not confirmed by the backend yet, by token.
  final Map<String, StorePurchase> _unconfirmed = {};

  /// Tokens the backend refused, and for whom. Not asked again for that
  /// user in this run; not finished either, so a mistake there loses nothing.
  final Map<String, int> _refused = {};

  int? _user;
  bool _userIsWaiting = false;
  Timer? _retry;
  Future<void> _work = Future.value();
  StreamSubscription<List<StorePurchase>>? _purchases;
  StreamSubscription<AuthenticationState>? _sessions;
  AppLifecycleListener? _lifecycle;

  /// Starts listening. Once per run, as early as the app can: the store
  /// reports what an earlier run left unfinished.
  Future<void> start() async {
    if (_purchases != null) return;
    _purchases = _store.purchases.listen(
      _onPurchases,
      onError: (Object e) => Log.w('Subscription: the store reported an error', error: e),
    );
    _sessions = _authentication.stream.listen(_onSession);
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_resumed()));
    _onSession(_authentication.state);
    await _recover();
  }

  void _onSession(AuthenticationState session) {
    final user = session is AuthenticatedState ? session.user.id : null;
    if (user == _user) return;
    _user = user;
    _userIsWaiting = false;
    _retry?.cancel();
    emit(const SubscriptionState());
    if (user == null) return;
    unawaited(_enqueue(() => _loadStored(user)));
    unawaited(refresh());
    unawaited(_enqueue(_confirm));
  }

  Future<void> _resumed() async {
    if (_user == null) return;
    await refresh();
    // The user may have given up paying; the store says so if not.
    if (state.phase == PurchasePhase.pending) _show(phase: PurchasePhase.idle);
    await _recover();
    await _enqueue(_confirm);
  }

  Future<void> _recover() async {
    try {
      await _store.recoverUnfinished();
    } on Object catch (e) {
      Log.w(
        'Subscription: could not ask the store for unfinished purchases',
        error: e,
      );
    }
  }

  /// One thing at a time, in order: a purchase is not sent twice at once,
  /// and an older answer never replaces a newer one.
  Future<void> _enqueue(Future<void> Function() work) => _work = _work.then((_) async {
    if (isClosed) return;
    try {
      await work();
    } on Object catch (e, s) {
      Log.e('Subscription: unexpected failure', error: e, stackTrace: s);
    }
  });

  /// Until the backend answers, or offline, what it said last; the paid time
  /// still ends when it ends.
  Future<void> _loadStored(int user) async {
    final stored = await _storage.read<String>(StorageKey.subscription);
    if (stored == null || user != _user || state.entitlement != null) return;
    final json = jsonDecode(stored) as Map<String, dynamic>;
    if (json['user'] != user) return;
    _show(entitlement: Entitlement.fromJson(json));
  }

  Future<void> _accept(int user, Entitlement entitlement) async {
    _show(entitlement: entitlement);
    await _storage.write(
      StorageKey.subscription,
      jsonEncode({...entitlement.toJson(), 'user': user}),
    );
  }

  void _show({Entitlement? entitlement, PurchasePhase? phase}) {
    if (isClosed) return;
    emit(
      SubscriptionState(
        entitlement: entitlement ?? state.entitlement,
        phase: phase ?? state.phase,
      ),
    );
  }

  /// Asks the backend again, for example after the user cancelled in the
  /// store.
  Future<void> refresh() => _enqueue(() async {
    final user = _user;
    if (user == null) return;
    final result = await _repository.entitlement();
    if (user != _user) return;
    await result.when(
      success: (entitlement) => _accept(user, entitlement),
      failure: (f) async => Log.w('Subscription: not refreshed (${f.code?.code})'),
    );
  });

  /// Opens the store's payment sheet for [product].
  ///
  /// Refused while the user already pays (Google Play would sell a second
  /// subscription next to the first), and while an earlier payment waits
  /// for its confirmation.
  Future<void> buy(StoreProduct product) async {
    final user = _user;
    if (user == null || state.phase == PurchasePhase.buying) return;
    if (_open(user).isNotEmpty) {
      _tell(ApiCode.purchaseBeingConfirmed);
      return _enqueue(_confirm);
    }
    if (state.phase == PurchasePhase.pending) return _tell(ApiCode.purchasePending);
    _show(phase: PurchasePhase.buying);
    // The latest answer: the user may have subscribed on another phone.
    await refresh();
    if (isClosed || user != _user) return;
    final entitlement = state.entitlement;
    if (entitlement == null || state.isActive) {
      _show(phase: PurchasePhase.idle);
      return _tell(
        entitlement == null ? ApiCode.networkError : ApiCode.subscriptionActive,
      );
    }
    _userIsWaiting = true;
    try {
      await _store.buy(product, accountToken: entitlement.accountToken);
    } on Object catch (e) {
      Log.w('Subscription: the store did not start the purchase', error: e);
      if (state.phase == PurchasePhase.buying) _end(ApiCode.purchaseFailed);
      // StoreKit refuses while an earlier payment for the same plan is
      // unfinished: deliver that one instead.
      await _recover();
    }
  }

  /// For the "Restore purchases" button.
  Future<void> restore() async {
    if (_user == null) return;
    _userIsWaiting = true;
    try {
      await _store.restore();
    } on Object catch (e) {
      Log.w('Subscription: restore failed', error: e);
      _end(ApiCode.storeUnavailable);
      return;
    }
    // What was found comes on the purchase stream, a moment later on iOS.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await refresh();
    await _work;
    if (_userIsWaiting) _end(state.isActive ? ApiCode.subscriptionActive : ApiCode.nothingToRestore);
  }

  void _onPurchases(List<StorePurchase> purchases) {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case StorePurchaseStatus.pending:
          _awaitPayment();
        case StorePurchaseStatus.canceled:
          _userIsWaiting = false;
          _show(phase: PurchasePhase.idle);
        case StorePurchaseStatus.failed:
          // Often "already owned": by another account of this app, or paid
          // earlier and never delivered.
          final others = _refused.containsValue(_user);
          _end(
            others ? ApiCode.purchaseOfAnotherAccount : ApiCode.purchaseFailed,
          );
          unawaited(_recover());
        case StorePurchaseStatus.purchased:
          if (purchase.token.isEmpty) continue;
          _unconfirmed[purchase.token] = purchase;
          unawaited(_enqueue(_confirm));
      }
    }
  }

  List<StorePurchase> _open(int user) => [
    for (final p in _unconfirmed.values)
      if (_refused[p.token] != user) p,
  ];

  Future<void> _confirm() async {
    final user = _user;
    if (user == null) return;
    _retry?.cancel();
    for (final purchase in _open(user)) {
      // Owned, finished and already granted: nothing to do.
      if (!purchase.needsFinish && state.isActive) {
        _unconfirmed.remove(purchase.token);
        continue;
      }
      if (_userIsWaiting) _show(phase: PurchasePhase.confirming);
      final result = await _repository.redeem(_store.id, purchase);
      // Somebody else is signed in now. It stays; the backend tells whose
      // it is.
      if (isClosed || user != _user) return;
      await result.when(
        success: (entitlement) async {
          await _accept(user, entitlement);
          await _finish(purchase);
          _end(
            entitlement.active ? ApiCode.subscriptionActive : ApiCode.purchaseFailed,
          );
        },
        failure: (failure) async => _failed(user, purchase, failure),
      );
    }
  }

  Future<void> _finish(StorePurchase purchase) async {
    try {
      if (purchase.needsFinish) await _store.finish(purchase);
      _unconfirmed.remove(purchase.token);
    } on Object catch (e) {
      // Granted all the same; the store reports it again.
      Log.w(
        'Subscription: could not finish the purchase at the store',
        error: e,
      );
      _retryLater();
    }
  }

  void _failed(int user, StorePurchase purchase, AppFailure failure) {
    final code = failure.code;
    Log.w('Subscription: purchase not confirmed (${code?.code})');
    if (code == ApiCode.purchasePending) {
      _unconfirmed.remove(purchase.token);
      _awaitPayment();
    } else if (code == ApiCode.purchaseOfAnotherAccount || code == ApiCode.purchaseFailed) {
      _refused[purchase.token] = user;
      _end(code!);
    } else {
      final tell = _userIsWaiting;
      _userIsWaiting = false;
      _show(phase: PurchasePhase.confirming);
      if (tell) _notices.add(ApiCode.purchaseBeingConfirmed);
      _retryLater();
    }
  }

  void _retryLater() {
    _retry?.cancel();
    _retry = Timer(retryAfter, () => unawaited(_enqueue(_confirm)));
  }

  void _tell(ApiCode code) {
    if (!isClosed) _notices.add(code);
  }

  void _awaitPayment() {
    _show(phase: PurchasePhase.pending);
    if (_userIsWaiting) _tell(ApiCode.purchasePending);
    _userIsWaiting = false;
  }

  /// Ends what the user is waiting for, and tells them how it went.
  void _end(ApiCode code) {
    _show(phase: PurchasePhase.idle);
    if (_userIsWaiting) _tell(code);
    _userIsWaiting = false;
  }

  @override
  bool get willBeChargedAgain => state.isActive && (state.entitlement?.willRenew ?? false);

  @override
  Future<void> close() async {
    _retry?.cancel();
    _lifecycle?.dispose();
    await _purchases?.cancel();
    await _sessions?.cancel();
    await _notices.close();
    return super.close();
  }
}
