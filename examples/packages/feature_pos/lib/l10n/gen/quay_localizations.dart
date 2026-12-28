import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'quay_localizations_en.dart';
import 'quay_localizations_ja.dart';
import 'quay_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of QuayLocalizations
/// returned by `QuayLocalizations.of(context)`.
///
/// Applications need to include `QuayLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/quay_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: QuayLocalizations.localizationsDelegates,
///   supportedLocales: QuayLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the QuayLocalizations.supportedLocales
/// property.
abstract class QuayLocalizations {
  QuayLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static QuayLocalizations? of(BuildContext context) {
    return Localizations.of<QuayLocalizations>(context, QuayLocalizations);
  }

  static const LocalizationsDelegate<QuayLocalizations> delegate =
      _QuayLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Quầy (pop-up POS)'**
  String get appTitle;

  /// No description provided for @fakeMoney.
  ///
  /// In en, this message translates to:
  /// **'Fake money, from the mock server'**
  String get fakeMoney;

  /// No description provided for @openShiftTitle.
  ///
  /// In en, this message translates to:
  /// **'Open a shift'**
  String get openShiftTitle;

  /// No description provided for @openShiftHint.
  ///
  /// In en, this message translates to:
  /// **'Pick your stall. All stalls sell from one stock.'**
  String get openShiftHint;

  /// No description provided for @openShift.
  ///
  /// In en, this message translates to:
  /// **'Open shift'**
  String get openShift;

  /// No description provided for @closeShift.
  ///
  /// In en, this message translates to:
  /// **'Close shift'**
  String get closeShift;

  /// No description provided for @sellTitle.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get sellTitle;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline, still selling'**
  String get offline;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get syncNow;

  /// No description provided for @menuStale.
  ///
  /// In en, this message translates to:
  /// **'Using the menu saved on this device'**
  String get menuStale;

  /// No description provided for @emptyMenu.
  ///
  /// In en, this message translates to:
  /// **'No menu yet. Pull down to load it when online.'**
  String get emptyMenu;

  /// No description provided for @cartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Tap an item to add it'**
  String get cartEmpty;

  /// No description provided for @clearCart.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearCart;

  /// No description provided for @currentOrder.
  ///
  /// In en, this message translates to:
  /// **'Current order'**
  String get currentOrder;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @soldOutBadge.
  ///
  /// In en, this message translates to:
  /// **'Sold out'**
  String get soldOutBadge;

  /// No description provided for @addOne.
  ///
  /// In en, this message translates to:
  /// **'Add one'**
  String get addOne;

  /// No description provided for @removeOne.
  ///
  /// In en, this message translates to:
  /// **'Remove one'**
  String get removeOne;

  /// No description provided for @payTitle.
  ///
  /// In en, this message translates to:
  /// **'Take payment'**
  String get payTitle;

  /// No description provided for @payHint.
  ///
  /// In en, this message translates to:
  /// **'The customer scans with their wallet. This is the demo account\'s fake code.'**
  String get payHint;

  /// No description provided for @customerScanned.
  ///
  /// In en, this message translates to:
  /// **'Customer scanned'**
  String get customerScanned;

  /// No description provided for @paying.
  ///
  /// In en, this message translates to:
  /// **'Recording the sale…'**
  String get paying;

  /// No description provided for @ordersTitle.
  ///
  /// In en, this message translates to:
  /// **'Orders this shift'**
  String get ordersTitle;

  /// No description provided for @noOrders.
  ///
  /// In en, this message translates to:
  /// **'No orders yet this shift'**
  String get noOrders;

  /// No description provided for @newSale.
  ///
  /// In en, this message translates to:
  /// **'New sale'**
  String get newSale;

  /// No description provided for @viewOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get viewOrders;

  /// No description provided for @closeShiftTitle.
  ///
  /// In en, this message translates to:
  /// **'Close the shift?'**
  String get closeShiftTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @switchCashier.
  ///
  /// In en, this message translates to:
  /// **'Switch cashier'**
  String get switchCashier;

  /// No description provided for @switchCashierBody.
  ///
  /// In en, this message translates to:
  /// **'You will be signed out. Your open shift and the sales not sent yet stay on this device for you, and go out when you sign in again. The next cashier never sees them.'**
  String get switchCashierBody;

  /// No description provided for @noticeBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to see the shift report and check the money.'**
  String get noticeBody;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Shift report'**
  String get reportTitle;

  /// No description provided for @reportLocked.
  ///
  /// In en, this message translates to:
  /// **'Only the cashier can see the shift\'s takings.'**
  String get reportLocked;

  /// No description provided for @reportUnlockReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm it\'s you to see the shift\'s takings'**
  String get reportUnlockReason;

  /// No description provided for @serverCheck.
  ///
  /// In en, this message translates to:
  /// **'Checked against the server'**
  String get serverCheck;

  /// No description provided for @serverWaiting.
  ///
  /// In en, this message translates to:
  /// **'Not everything is sent yet. The check runs once it is.'**
  String get serverWaiting;

  /// No description provided for @serverUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server.'**
  String get serverUnavailable;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @shiftOpen.
  ///
  /// In en, this message translates to:
  /// **'Shift still open'**
  String get shiftOpen;

  /// No description provided for @stallNamed.
  ///
  /// In en, this message translates to:
  /// **'Stall {name}'**
  String stallNamed(String name);

  /// No description provided for @pendingWritesCount.
  ///
  /// In en, this message translates to:
  /// **'{n} waiting to send'**
  String pendingWritesCount(int n);

  /// No description provided for @stockNone.
  ///
  /// In en, this message translates to:
  /// **'Sold out'**
  String get stockNone;

  /// No description provided for @stockCount.
  ///
  /// In en, this message translates to:
  /// **'{n} left'**
  String stockCount(int n);

  /// No description provided for @chargeAmount.
  ///
  /// In en, this message translates to:
  /// **'Charge {amount}'**
  String chargeAmount(String amount);

  /// No description provided for @itemCountOf.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 item} other{{n} items}}'**
  String itemCountOf(int n);

  /// No description provided for @shiftTotalOf.
  ///
  /// In en, this message translates to:
  /// **'Taken {amount}'**
  String shiftTotalOf(String amount);

  /// No description provided for @closeShiftBodyWaiting.
  ///
  /// In en, this message translates to:
  /// **'{n} writes are still waiting. They are sent on their own, even with the app closed, and you are told when they are.'**
  String closeShiftBodyWaiting(int n);

  /// No description provided for @closeShiftBodyDone.
  ///
  /// In en, this message translates to:
  /// **'The shift report goes to the server to be checked.'**
  String get closeShiftBodyDone;

  /// No description provided for @noticeTitleAt.
  ///
  /// In en, this message translates to:
  /// **'Shift at {stall} sent'**
  String noticeTitleAt(String stall);

  /// No description provided for @reportOrdersOf.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 order} other{{n} orders}}'**
  String reportOrdersOf(int n);

  /// No description provided for @reportPaidOf.
  ///
  /// In en, this message translates to:
  /// **'{n} paid'**
  String reportPaidOf(int n);

  /// No description provided for @reportSoldOutOf.
  ///
  /// In en, this message translates to:
  /// **'{n} sold out, not charged'**
  String reportSoldOutOf(int n);

  /// No description provided for @reportFailedOf.
  ///
  /// In en, this message translates to:
  /// **'{n} did not go through'**
  String reportFailedOf(int n);

  /// No description provided for @reportQueuedOf.
  ///
  /// In en, this message translates to:
  /// **'{n} still waiting to send'**
  String reportQueuedOf(int n);

  /// No description provided for @serverMatchesOf.
  ///
  /// In en, this message translates to:
  /// **'{paid, plural, =1{Matches: the server has 1 paid order, {amount} in total.} other{Matches: the server has {paid} paid orders, {amount} in total.}}'**
  String serverMatchesOf(String amount, int paid);

  /// No description provided for @serverDiffersOf.
  ///
  /// In en, this message translates to:
  /// **'Differs: this device says {local}, the server {server}.'**
  String serverDiffersOf(String local, String server);

  /// No description provided for @statusQueued.
  ///
  /// In en, this message translates to:
  /// **'Waiting to send'**
  String get statusQueued;

  /// No description provided for @statusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get statusPaid;

  /// No description provided for @statusSoldOut.
  ///
  /// In en, this message translates to:
  /// **'Sold out, not charged'**
  String get statusSoldOut;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Did not go through'**
  String get statusFailed;

  /// No description provided for @statusDetailQueued.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device. It goes out on its own once the network answers, exactly once. Tap Send now to send it at once.'**
  String get statusDetailQueued;

  /// No description provided for @statusDetailPaid.
  ///
  /// In en, this message translates to:
  /// **'The customer paid; the kitchen has it.'**
  String get statusDetailPaid;

  /// No description provided for @statusDetailSoldOut.
  ///
  /// In en, this message translates to:
  /// **'Another stall sold the last one. The payment was cancelled before it was sent, so the customer was not charged.'**
  String get statusDetailSoldOut;

  /// No description provided for @statusDetailFailed.
  ///
  /// In en, this message translates to:
  /// **'See the reason below.'**
  String get statusDetailFailed;

  /// No description provided for @shiftNotFound.
  ///
  /// In en, this message translates to:
  /// **'This shift is not on your account. Sign in as the cashier who sold it.'**
  String get shiftNotFound;
}

class _QuayLocalizationsDelegate
    extends LocalizationsDelegate<QuayLocalizations> {
  const _QuayLocalizationsDelegate();

  @override
  Future<QuayLocalizations> load(Locale locale) {
    return SynchronousFuture<QuayLocalizations>(
      lookupQuayLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_QuayLocalizationsDelegate old) => false;
}

QuayLocalizations lookupQuayLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return QuayLocalizationsEn();
    case 'ja':
      return QuayLocalizationsJa();
    case 'vi':
      return QuayLocalizationsVi();
  }

  throw FlutterError(
    'QuayLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
