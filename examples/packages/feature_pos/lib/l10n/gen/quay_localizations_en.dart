// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'quay_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class QuayLocalizationsEn extends QuayLocalizations {
  QuayLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Quầy (pop-up POS)';

  @override
  String get fakeMoney => 'Fake money, from the mock server';

  @override
  String get openShiftTitle => 'Open a shift';

  @override
  String get openShiftHint =>
      'Pick your stall. All stalls sell from one stock.';

  @override
  String get openShift => 'Open shift';

  @override
  String get closeShift => 'Close shift';

  @override
  String get sellTitle => 'Sell';

  @override
  String get online => 'Online';

  @override
  String get offline => 'Offline, still selling';

  @override
  String get syncNow => 'Send now';

  @override
  String get menuStale => 'Using the menu saved on this device';

  @override
  String get emptyMenu => 'No menu yet. Pull down to load it when online.';

  @override
  String get cartEmpty => 'Tap an item to add it';

  @override
  String get clearCart => 'Clear';

  @override
  String get currentOrder => 'Current order';

  @override
  String get total => 'Total';

  @override
  String get soldOutBadge => 'Sold out';

  @override
  String get addOne => 'Add one';

  @override
  String get removeOne => 'Remove one';

  @override
  String get payTitle => 'Take payment';

  @override
  String get payHint =>
      'The customer scans with their wallet. This is the demo account\'s fake code.';

  @override
  String get customerScanned => 'Customer scanned';

  @override
  String get paying => 'Recording the sale…';

  @override
  String get ordersTitle => 'Orders this shift';

  @override
  String get noOrders => 'No orders yet this shift';

  @override
  String get newSale => 'New sale';

  @override
  String get viewOrders => 'Orders';

  @override
  String get closeShiftTitle => 'Close the shift?';

  @override
  String get cancel => 'Cancel';

  @override
  String get switchCashier => 'Switch cashier';

  @override
  String get switchCashierBody =>
      'You will be signed out. Your open shift and the sales not sent yet stay on this device for you, and go out when you sign in again. The next cashier never sees them.';

  @override
  String get noticeBody => 'Tap to see the shift report and check the money.';

  @override
  String get reportTitle => 'Shift report';

  @override
  String get reportLocked => 'Only the cashier can see the shift\'s takings.';

  @override
  String get reportUnlockReason =>
      'Confirm it\'s you to see the shift\'s takings';

  @override
  String get serverCheck => 'Checked against the server';

  @override
  String get serverWaiting =>
      'Not everything is sent yet. The check runs once it is.';

  @override
  String get serverUnavailable => 'Could not reach the server.';

  @override
  String get retry => 'Retry';

  @override
  String get shiftOpen => 'Shift still open';

  @override
  String stallNamed(String name) {
    return 'Stall $name';
  }

  @override
  String pendingWritesCount(int n) {
    return '$n waiting to send';
  }

  @override
  String get stockNone => 'Sold out';

  @override
  String stockCount(int n) {
    return '$n left';
  }

  @override
  String chargeAmount(String amount) {
    return 'Charge $amount';
  }

  @override
  String itemCountOf(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String shiftTotalOf(String amount) {
    return 'Taken $amount';
  }

  @override
  String closeShiftBodyWaiting(int n) {
    return '$n writes are still waiting. They are sent on their own, even with the app closed, and you are told when they are.';
  }

  @override
  String get closeShiftBodyDone =>
      'The shift report goes to the server to be checked.';

  @override
  String noticeTitleAt(String stall) {
    return 'Shift at $stall sent';
  }

  @override
  String reportOrdersOf(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n orders',
      one: '1 order',
    );
    return '$_temp0';
  }

  @override
  String reportPaidOf(int n) {
    return '$n paid';
  }

  @override
  String reportSoldOutOf(int n) {
    return '$n sold out, not charged';
  }

  @override
  String reportFailedOf(int n) {
    return '$n did not go through';
  }

  @override
  String reportQueuedOf(int n) {
    return '$n still waiting to send';
  }

  @override
  String serverMatchesOf(String amount, int paid) {
    String _temp0 = intl.Intl.pluralLogic(
      paid,
      locale: localeName,
      other: 'Matches: the server has $paid paid orders, $amount in total.',
      one: 'Matches: the server has 1 paid order, $amount in total.',
    );
    return '$_temp0';
  }

  @override
  String serverDiffersOf(String local, String server) {
    return 'Differs: this device says $local, the server $server.';
  }

  @override
  String get statusQueued => 'Waiting to send';

  @override
  String get statusPaid => 'Paid';

  @override
  String get statusSoldOut => 'Sold out, not charged';

  @override
  String get statusFailed => 'Did not go through';

  @override
  String get statusDetailQueued =>
      'Saved on this device. It goes out on its own once the network answers, exactly once. Tap Send now to send it at once.';

  @override
  String get statusDetailPaid => 'The customer paid; the kitchen has it.';

  @override
  String get statusDetailSoldOut =>
      'Another stall sold the last one. The payment was cancelled before it was sent, so the customer was not charged.';

  @override
  String get statusDetailFailed => 'See the reason below.';

  @override
  String get shiftNotFound =>
      'This shift is not on your account. Sign in as the cashier who sold it.';
}
