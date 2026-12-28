import 'dart:async';
import 'dart:convert';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

/// Product id to quantity. A guest's cart is still there after signing in
/// and after a restart, and gone after signing out.
class CartCubit extends Cubit<Map<String, int>> {
  CartCubit(this._storage, SessionRepository sessions) : super(const {}) {
    // The stored cart goes with the session (see [storageKey]); this is the
    // one on screen. Not on `UnAuthenticationState`: a start without a
    // session reports that too.
    sessions.onSessionEnd(() async {
      if (!isClosed) emit(const {});
    });
    unawaited(_restore());
  }

  static const storageKey = StorageKey.app('cart');

  final LocalStorage _storage;

  /// Belongs to this cart until it changes: ordering it again after a lost
  /// answer, even after a restart, sends the same key, and the server does
  /// not order twice.
  String get orderKey => _orderKey;
  String _orderKey = const Uuid().v4();

  int get count => state.values.fold(0, (sum, quantity) => sum + quantity);

  Future<void> _restore() async {
    final stored = await _storage.read<String>(storageKey);
    if (stored == null || isClosed || state.isNotEmpty) return;
    final json = jsonDecode(stored) as Map<String, dynamic>;
    _orderKey = json['order_key'] as String;
    emit((json['items'] as Map<String, dynamic>).cast<String, int>());
  }

  Future<void> add(String productId) => _set({...state, productId: (state[productId] ?? 0) + 1});

  Future<void> remove(String productId) => _set({...state}..remove(productId));

  Future<void> clear() => _set(const {});

  Future<void> _set(Map<String, int> cart) {
    _orderKey = const Uuid().v4();
    emit(cart);
    return cart.isEmpty
        ? _storage.delete(storageKey)
        : _storage.write(storageKey, jsonEncode({'order_key': _orderKey, 'items': cart}));
  }
}
