// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'kitchen_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class KitchenLocalizationsEn extends KitchenLocalizations {
  KitchenLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get title => 'Kitchen';

  @override
  String get live => 'Live';

  @override
  String get connecting => 'Connecting';

  @override
  String get reconnecting => 'Connection lost, reconnecting';

  @override
  String get failed => 'The server refused the order stream';

  @override
  String get paused => 'Paused';

  @override
  String get retry => 'Retry';

  @override
  String get loadFailed =>
      'Could not load orders. The board reloads once online.';

  @override
  String get empty => 'No orders';

  @override
  String get paid => 'Paid';

  @override
  String get unpaid => 'Unpaid';

  @override
  String get sendingNow => 'Sending';

  @override
  String get moveRefused =>
      'Another device moved this order first. Board updated.';

  @override
  String get moveFailed => 'Could not move the order. Try again.';

  @override
  String get columnAccepted => 'New';

  @override
  String get columnPreparing => 'Making';

  @override
  String get columnReady => 'Ready';

  @override
  String get columnCollected => 'Collected';

  @override
  String get actionAccepted => 'Start';

  @override
  String get actionPreparing => 'Done';

  @override
  String get actionReady => 'Handed over';

  @override
  String waitingCount(int n) {
    return '$n moves waiting to send';
  }

  @override
  String stallLetter(String letter) {
    return 'Stall $letter';
  }
}
