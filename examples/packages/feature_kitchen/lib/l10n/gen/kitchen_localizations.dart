import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'kitchen_localizations_en.dart';
import 'kitchen_localizations_ja.dart';
import 'kitchen_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of KitchenLocalizations
/// returned by `KitchenLocalizations.of(context)`.
///
/// Applications need to include `KitchenLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/kitchen_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: KitchenLocalizations.localizationsDelegates,
///   supportedLocales: KitchenLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the KitchenLocalizations.supportedLocales
/// property.
abstract class KitchenLocalizations {
  KitchenLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static KitchenLocalizations? of(BuildContext context) {
    return Localizations.of<KitchenLocalizations>(
      context,
      KitchenLocalizations,
    );
  }

  static const LocalizationsDelegate<KitchenLocalizations> delegate =
      _KitchenLocalizationsDelegate();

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

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get title;

  /// No description provided for @live.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get live;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get connecting;

  /// No description provided for @reconnecting.
  ///
  /// In en, this message translates to:
  /// **'Connection lost, reconnecting'**
  String get reconnecting;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'The server refused the order stream'**
  String get failed;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @loadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load orders. The board reloads once online.'**
  String get loadFailed;

  /// No description provided for @empty.
  ///
  /// In en, this message translates to:
  /// **'No orders'**
  String get empty;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @unpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get unpaid;

  /// No description provided for @sendingNow.
  ///
  /// In en, this message translates to:
  /// **'Sending'**
  String get sendingNow;

  /// No description provided for @moveRefused.
  ///
  /// In en, this message translates to:
  /// **'Another device moved this order first. Board updated.'**
  String get moveRefused;

  /// No description provided for @moveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not move the order. Try again.'**
  String get moveFailed;

  /// No description provided for @columnAccepted.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get columnAccepted;

  /// No description provided for @columnPreparing.
  ///
  /// In en, this message translates to:
  /// **'Making'**
  String get columnPreparing;

  /// No description provided for @columnReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get columnReady;

  /// No description provided for @columnCollected.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get columnCollected;

  /// No description provided for @actionAccepted.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get actionAccepted;

  /// No description provided for @actionPreparing.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionPreparing;

  /// No description provided for @actionReady.
  ///
  /// In en, this message translates to:
  /// **'Handed over'**
  String get actionReady;

  /// No description provided for @waitingCount.
  ///
  /// In en, this message translates to:
  /// **'{n} moves waiting to send'**
  String waitingCount(int n);

  /// No description provided for @stallLetter.
  ///
  /// In en, this message translates to:
  /// **'Stall {letter}'**
  String stallLetter(String letter);
}

class _KitchenLocalizationsDelegate
    extends LocalizationsDelegate<KitchenLocalizations> {
  const _KitchenLocalizationsDelegate();

  @override
  Future<KitchenLocalizations> load(Locale locale) {
    return SynchronousFuture<KitchenLocalizations>(
      lookupKitchenLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_KitchenLocalizationsDelegate old) => false;
}

KitchenLocalizations lookupKitchenLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return KitchenLocalizationsEn();
    case 'ja':
      return KitchenLocalizationsJa();
    case 'vi':
      return KitchenLocalizationsVi();
  }

  throw FlutterError(
    'KitchenLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
