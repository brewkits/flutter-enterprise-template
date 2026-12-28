import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_core/services/analytics_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

class SellState extends Equatable {
  const SellState({
    this.menu = const [],
    this.cart = const [],
    this.menuFromCache = false,
    this.charging = false,
    this.lastOrder,
  });

  final List<MenuItem> menu;
  final List<CartLine> cart;

  /// The last menu refresh failed (offline): the menu is the saved copy.
  final bool menuFromCache;
  final bool charging;

  /// The sale just recorded, for the result sheet.
  final PosOrder? lastOrder;

  int get totalMinor => cart.fold(0, (s, l) => s + l.totalMinor);
  int get itemCount => cart.fold(0, (s, l) => s + l.qty);

  int qtyOf(String itemId) =>
      cart.where((l) => l.item.id == itemId).fold(0, (s, l) => s + l.qty);

  SellState copyWith({
    List<MenuItem>? menu,
    List<CartLine>? cart,
    bool? menuFromCache,
    bool? charging,
    PosOrder? Function()? lastOrder,
  }) => SellState(
    menu: menu ?? this.menu,
    cart: cart ?? this.cart,
    menuFromCache: menuFromCache ?? this.menuFromCache,
    charging: charging ?? this.charging,
    lastOrder: lastOrder != null ? lastOrder() : this.lastOrder,
  );

  @override
  List<Object?> get props => [menu, cart, menuFromCache, charging, lastOrder];
}

@injectable
class SellCubit extends Cubit<SellState> {
  SellCubit(this._repo, {AnalyticsService? analytics}) : _analytics = analytics, super(const SellState());

  /// Each sale is an analytics event; the base sends it only while the user
  /// allows analytics.
  final AnalyticsService? _analytics;

  final QuayRepository _repo;
  StreamSubscription<List<MenuItem>>? _menuSub;
  LiveStock? _stock;

  Future<void> start() async {
    _menuSub ??= _repo.watchMenu().listen((menu) {
      if (!isClosed) emit(state.copyWith(menu: menu));
    });
    _stock ??= _repo.followStock();
    await refreshMenu();
  }

  Future<void> refreshMenu() async {
    try {
      await _repo.refreshMenu();
      if (!isClosed) emit(state.copyWith(menuFromCache: false));
    } on Object catch (e) {
      // Offline or server down: keep selling from the saved menu.
      Log.w('Quầy: menu refresh failed, using the saved menu ($e)');
      if (!isClosed) emit(state.copyWith(menuFromCache: true));
    }
  }

  /// Adds one of [item]. The local stock is only a hint: the server decides,
  /// so an item shown as sold out can still be tried (it will be refused).
  void add(MenuItem item) {
    final cart = [...state.cart];
    final i = cart.indexWhere((l) => l.item.id == item.id);
    if (i < 0) {
      cart.add(CartLine(item: item, qty: 1));
    } else {
      cart[i] = cart[i].withQty(cart[i].qty + 1);
    }
    emit(state.copyWith(cart: cart));
  }

  void remove(MenuItem item) {
    final cart = [...state.cart];
    final i = cart.indexWhere((l) => l.item.id == item.id);
    if (i < 0) return;
    if (cart[i].qty <= 1) {
      cart.removeAt(i);
    } else {
      cart[i] = cart[i].withQty(cart[i].qty - 1);
    }
    emit(state.copyWith(cart: cart));
  }

  void clear() => emit(state.copyWith(cart: const []));

  /// Records the sale (order + payment). Never blocks on the network: offline
  /// the order is `queued` and the cart is cleared all the same.
  Future<PosOrder?> charge(Shift shift) async {
    if (state.cart.isEmpty || state.charging) return null;
    emit(state.copyWith(charging: true));
    try {
      final order = await _repo.sell(shift: shift, cart: state.cart);
      unawaited(
        _analytics?.logFeatureEvent(
          'quay_sale',
          params: {'status': order.status.name, 'lines': order.lines.length},
        ),
      );
      if (!isClosed) {
        emit(state.copyWith(charging: false, cart: const [], lastOrder: () => order));
      }
      return order;
    } on Object catch (e, s) {
      Log.e('Quầy: could not record the sale', error: e, stackTrace: s);
      if (!isClosed) emit(state.copyWith(charging: false));
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    await _menuSub?.cancel();
    await _stock?.close();
    return super.close();
  }
}
