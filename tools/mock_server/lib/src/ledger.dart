import 'envelope.dart';

/// Number of minor units per major unit. JPY and VND have no minor unit.
int minorUnitsFor(String currency) {
  switch (currency) {
    case 'JPY':
    case 'VND':
      return 1;
    default:
      return 100;
  }
}

class Account {
  Account({
    required this.id,
    required this.ownerId,
    required this.currency,
    required this.balanceMinor,
    this.frozen = false,
  });

  final String id;
  final int ownerId;
  final String currency;
  int balanceMinor;
  bool frozen;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'owner_id': ownerId,
    'currency': currency,
    'balance_minor': balanceMinor,
    'frozen': frozen,
  };
}

class Txn {
  Txn({
    required this.id,
    required this.fromAccountId,
    required this.toAccountId,
    required this.amountMinor,
    required this.currency,
    required this.memo,
    required this.createdAt,
    required this.idempotencyKey,
  });

  final String id;
  final String fromAccountId;
  final String toAccountId;
  final int amountMinor;
  final String currency;
  final String memo;
  final DateTime createdAt;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'from_account_id': fromAccountId,
    'to_account_id': toAccountId,
    'amount_minor': amountMinor,
    'currency': currency,
    'memo': memo,
    'status': 'settled',
    'created_at': createdAt.toUtc().toIso8601String(),
  };
}

class Card {
  Card({
    required this.id,
    required this.ownerId,
    required this.accountId,
    required this.last4,
    this.frozen = false,
  });

  final String id;
  final int ownerId;
  final String accountId;

  /// Only the last four digits of a FAKE token. No real PAN exists anywhere.
  final String last4;
  bool frozen;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'account_id': accountId,
    'masked': '**** **** **** $last4',
    'frozen': frozen,
  };
}

/// In-memory double-entry-style ledger. Every mutation is synchronous, so a
/// transfer is atomic with respect to the single-threaded event loop.
class Ledger {
  Ledger() {
    seed();
  }

  final Map<String, Account> accounts = <String, Account>{};
  final Map<String, Card> cards = <String, Card>{};
  final List<Txn> txns = <Txn>[];
  int _txnSeq = 0;

  void seed() {
    accounts
      ..clear()
      ..addAll(<String, Account>{
        'acc_alice_usd': Account(
          id: 'acc_alice_usd',
          ownerId: 1,
          currency: 'USD',
          balanceMinor: 100000,
        ),
        'acc_alice_jpy': Account(
          id: 'acc_alice_jpy',
          ownerId: 1,
          currency: 'JPY',
          balanceMinor: 500000,
        ),
        'acc_bob_usd': Account(
          id: 'acc_bob_usd',
          ownerId: 2,
          currency: 'USD',
          balanceMinor: 500000,
        ),
        'acc_bob_jpy': Account(
          id: 'acc_bob_jpy',
          ownerId: 2,
          currency: 'JPY',
          balanceMinor: 100000,
        ),
        // The pop-up shop ("Quầy"): alice's stall receives, bob pays.
        'acc_alice_vnd': Account(
          id: 'acc_alice_vnd',
          ownerId: 1,
          currency: 'VND',
          balanceMinor: 0,
        ),
        'acc_bob_vnd': Account(
          id: 'acc_bob_vnd',
          ownerId: 2,
          currency: 'VND',
          balanceMinor: 2000000,
        ),
      });
    cards
      ..clear()
      ..addAll(<String, Card>{
        'card_alice_1': Card(
          id: 'card_alice_1',
          ownerId: 1,
          accountId: 'acc_alice_usd',
          last4: '4242',
        ),
      });
    txns.clear();
    _txnSeq = 0;
    initialTotals = totalsByCurrency();
  }

  /// [totalsByCurrency] right after seeding: money is only ever moved, so
  /// the current totals must always equal these.
  Map<String, int> initialTotals = const {};

  List<Account> accountsOf(int ownerId) =>
      accounts.values.where((a) => a.ownerId == ownerId).toList();

  /// Sum of balances per currency — must never change across transfers.
  Map<String, int> totalsByCurrency() {
    final totals = <String, int>{};
    for (final a in accounts.values) {
      totals[a.currency] = (totals[a.currency] ?? 0) + a.balanceMinor;
    }
    return totals;
  }

  Txn transfer({
    required int ownerId,
    required String fromAccountId,
    required String toAccountId,
    required int amountMinor,
    required String memo,
    required String idempotencyKey,
    required DateTime now,
  }) {
    final from = accounts[fromAccountId];
    final to = accounts[toAccountId];
    if (from == null || from.ownerId != ownerId) {
      throw ApiFailure(404, Codes.unknownAccount, 'Unknown source account');
    }
    if (to == null) {
      throw ApiFailure(404, Codes.unknownAccount, 'Unknown destination');
    }
    if (from.id == to.id) {
      throw ApiFailure(422, Codes.invalidAmount, 'Cannot transfer to self');
    }
    if (amountMinor <= 0 || amountMinor > 1000000000000) {
      throw ApiFailure(422, Codes.invalidAmount, 'Invalid amount');
    }
    if (from.currency != to.currency) {
      throw ApiFailure(422, Codes.currencyMismatch, 'Currency mismatch');
    }
    if (from.frozen || to.frozen) {
      throw ApiFailure(422, Codes.accountFrozen, 'Account is frozen');
    }
    if (from.balanceMinor < amountMinor) {
      throw ApiFailure(422, Codes.insufficientFunds, 'Insufficient funds');
    }

    from.balanceMinor -= amountMinor;
    to.balanceMinor += amountMinor;
    final txn = Txn(
      id: 'txn_${(++_txnSeq).toString().padLeft(6, '0')}',
      fromAccountId: from.id,
      toAccountId: to.id,
      amountMinor: amountMinor,
      currency: from.currency,
      memo: memo,
      createdAt: now,
      idempotencyKey: idempotencyKey,
    );
    txns.add(txn);
    return txn;
  }

  /// Newest first; `cursor` is the id of the last item already delivered.
  List<Txn> history(String accountId, {int limit = 20, String? cursor}) {
    final all = txns
        .where((t) => t.fromAccountId == accountId || t.toAccountId == accountId)
        .toList()
        .reversed
        .toList();
    var start = 0;
    if (cursor != null) {
      final idx = all.indexWhere((t) => t.id == cursor);
      if (idx >= 0) start = idx + 1;
    }
    return all.skip(start).take(limit).toList();
  }
}
