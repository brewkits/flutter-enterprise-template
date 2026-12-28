import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'cockpit_localizations_en.dart';
import 'cockpit_localizations_ja.dart';
import 'cockpit_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of CockpitLocalizations
/// returned by `CockpitLocalizations.of(context)`.
///
/// Applications need to include `CockpitLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/cockpit_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: CockpitLocalizations.localizationsDelegates,
///   supportedLocales: CockpitLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the CockpitLocalizations.supportedLocales
/// property.
abstract class CockpitLocalizations {
  CockpitLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static CockpitLocalizations? of(BuildContext context) {
    return Localizations.of<CockpitLocalizations>(
      context,
      CockpitLocalizations,
    );
  }

  static const LocalizationsDelegate<CockpitLocalizations> delegate =
      _CockpitLocalizationsDelegate();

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
  /// **'Resilience cockpit'**
  String get title;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open the resilience cockpit'**
  String get open;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @devOnly.
  ///
  /// In en, this message translates to:
  /// **'Non-production builds only, against the mock server.'**
  String get devOnly;

  /// No description provided for @presets.
  ///
  /// In en, this message translates to:
  /// **'Break something'**
  String get presets;

  /// No description provided for @resetAll.
  ///
  /// In en, this message translates to:
  /// **'Switch all faults off'**
  String get resetAll;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Switched on'**
  String get active;

  /// No description provided for @noFaults.
  ///
  /// In en, this message translates to:
  /// **'No faults switched on'**
  String get noFaults;

  /// No description provided for @outbox.
  ///
  /// In en, this message translates to:
  /// **'Outbox queue'**
  String get outbox;

  /// No description provided for @outboxEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty: everything was sent'**
  String get outboxEmpty;

  /// No description provided for @server.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get server;

  /// No description provided for @unreachable.
  ///
  /// In en, this message translates to:
  /// **'Mock server not reachable. The cockpit needs tools/mock_server.'**
  String get unreachable;

  /// No description provided for @money.
  ///
  /// In en, this message translates to:
  /// **'Money conserved'**
  String get money;

  /// No description provided for @moneyOk.
  ///
  /// In en, this message translates to:
  /// **'Totals unchanged: no money created or lost.'**
  String get moneyOk;

  /// No description provided for @moneyBroken.
  ///
  /// In en, this message translates to:
  /// **'Totals changed!'**
  String get moneyBroken;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'The mock server did not take it.'**
  String get failed;

  /// No description provided for @presetLostResponse.
  ///
  /// In en, this message translates to:
  /// **'Lose the response after the server committed'**
  String get presetLostResponse;

  /// No description provided for @presetDropStream.
  ///
  /// In en, this message translates to:
  /// **'Cut the kitchen\'s order stream'**
  String get presetDropStream;

  /// No description provided for @presetServerErrors.
  ///
  /// In en, this message translates to:
  /// **'Server answers 503 three times'**
  String get presetServerErrors;

  /// No description provided for @presetSlow.
  ///
  /// In en, this message translates to:
  /// **'Server 2 seconds slow'**
  String get presetSlow;

  /// No description provided for @presetClockSkew.
  ///
  /// In en, this message translates to:
  /// **'Server clock 10 minutes off'**
  String get presetClockSkew;

  /// No description provided for @presetCorruptOta.
  ///
  /// In en, this message translates to:
  /// **'Corrupt the OTA banner (bad checksum)'**
  String get presetCorruptOta;

  /// No description provided for @presetExpireTokens.
  ///
  /// In en, this message translates to:
  /// **'Expire every token'**
  String get presetExpireTokens;

  /// No description provided for @presetRevokeSessions.
  ///
  /// In en, this message translates to:
  /// **'Revoke every session'**
  String get presetRevokeSessions;

  /// No description provided for @presetForceUpdate.
  ///
  /// In en, this message translates to:
  /// **'Stop supporting this app version (force update)'**
  String get presetForceUpdate;

  /// No description provided for @retriesCount.
  ///
  /// In en, this message translates to:
  /// **'{n} retries'**
  String retriesCount(int n);

  /// No description provided for @appliedWhat.
  ///
  /// In en, this message translates to:
  /// **'Switched on: {what}'**
  String appliedWhat(String what);

  /// No description provided for @statRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get statRequests;

  /// No description provided for @statIdempotentReplays.
  ///
  /// In en, this message translates to:
  /// **'Idempotent replays'**
  String get statIdempotentReplays;

  /// No description provided for @statChaosFailures.
  ///
  /// In en, this message translates to:
  /// **'Chaos failures'**
  String get statChaosFailures;

  /// No description provided for @statDroppedAfterCommit.
  ///
  /// In en, this message translates to:
  /// **'Responses dropped after commit'**
  String get statDroppedAfterCommit;

  /// No description provided for @statStreamEventsReplayed.
  ///
  /// In en, this message translates to:
  /// **'Events replayed on reconnect'**
  String get statStreamEventsReplayed;

  /// No description provided for @statOpenStreams.
  ///
  /// In en, this message translates to:
  /// **'Open SSE streams'**
  String get statOpenStreams;

  /// No description provided for @statTxnCount.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get statTxnCount;

  /// No description provided for @statRefreshCalls.
  ///
  /// In en, this message translates to:
  /// **'Token refreshes'**
  String get statRefreshCalls;

  /// No description provided for @statAnalyticsEvents.
  ///
  /// In en, this message translates to:
  /// **'Analytics events received'**
  String get statAnalyticsEvents;
}

class _CockpitLocalizationsDelegate
    extends LocalizationsDelegate<CockpitLocalizations> {
  const _CockpitLocalizationsDelegate();

  @override
  Future<CockpitLocalizations> load(Locale locale) {
    return SynchronousFuture<CockpitLocalizations>(
      lookupCockpitLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_CockpitLocalizationsDelegate old) => false;
}

CockpitLocalizations lookupCockpitLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return CockpitLocalizationsEn();
    case 'ja':
      return CockpitLocalizationsJa();
    case 'vi':
      return CockpitLocalizationsVi();
  }

  throw FlutterError(
    'CockpitLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
