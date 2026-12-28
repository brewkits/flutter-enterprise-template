import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'localizations_en.dart';
import 'localizations_ja.dart';
import 'localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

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

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @japanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get japanese;

  /// No description provided for @vietnamese.
  ///
  /// In en, this message translates to:
  /// **'Vietnamese'**
  String get vietnamese;

  /// No description provided for @apiUnknowErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'An unknown error occurred. Please try again later.'**
  String get apiUnknowErrorMessage;

  /// No description provided for @apiNoNetworkErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Please check your network.'**
  String get apiNoNetworkErrorMessage;

  /// No description provided for @apiTimeoutErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Request timeout. Please try again.'**
  String get apiTimeoutErrorMessage;

  /// No description provided for @apiInternalServerErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Internal server error. Please contact support.'**
  String get apiInternalServerErrorMessage;

  /// No description provided for @internalServerError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Please try again in a moment.'**
  String get internalServerError;

  /// No description provided for @serviceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The service is busy right now. Please try again in a moment.'**
  String get serviceUnavailable;

  /// No description provided for @unprocessableEntity.
  ///
  /// In en, this message translates to:
  /// **'Some of the information could not be accepted. Please check it and try again.'**
  String get unprocessableEntity;

  /// No description provided for @notFound.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find what you were looking for.'**
  String get notFound;

  /// No description provided for @forbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have permission to do this.'**
  String get forbidden;

  /// No description provided for @unauthorized.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t work. Please check your details and try again.'**
  String get unauthorized;

  /// No description provided for @badRequest.
  ///
  /// In en, this message translates to:
  /// **'That request couldn\'t be completed. Please check and try again.'**
  String get badRequest;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please log in again.'**
  String get sessionExpired;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'No connection. Please check your internet and try again.'**
  String get networkError;

  /// No description provided for @integrityCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Security check failed. This device may be compromised.'**
  String get integrityCheckFailed;

  /// No description provided for @biometricNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'Biometric login is not set up. Please log in with your password first.'**
  String get biometricNotSetUp;

  /// No description provided for @biometricLoginLabel.
  ///
  /// In en, this message translates to:
  /// **'Login with Biometrics'**
  String get biometricLoginLabel;

  /// No description provided for @biometricAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Please authenticate to log in'**
  String get biometricAuthReason;

  /// No description provided for @dateYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get dateYear;

  /// No description provided for @dateMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get dateMonth;

  /// No description provided for @dateDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get dateDay;

  /// No description provided for @relativeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get relativeToday;

  /// No description provided for @relativeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get relativeYesterday;

  /// No description provided for @relativeTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get relativeTomorrow;

  /// No description provided for @birthDateSuffix.
  ///
  /// In en, this message translates to:
  /// **' '**
  String get birthDateSuffix;

  /// No description provided for @ageYearsOld.
  ///
  /// In en, this message translates to:
  /// **'{age}'**
  String ageYearsOld(int age);

  /// No description provided for @weekdayMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekdayMonday;

  /// No description provided for @weekdayTuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get weekdayTuesday;

  /// No description provided for @weekdayWednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get weekdayWednesday;

  /// No description provided for @weekdayThursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get weekdayThursday;

  /// No description provided for @weekdayFriday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get weekdayFriday;

  /// No description provided for @weekdaySaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get weekdaySaturday;

  /// No description provided for @weekdaySunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get weekdaySunday;

  /// No description provided for @storagePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Storage permission denied.'**
  String get storagePermissionDenied;

  /// No description provided for @downloadLinkExpired.
  ///
  /// In en, this message translates to:
  /// **'Download link expired.'**
  String get downloadLinkExpired;

  /// No description provided for @downloadServerError.
  ///
  /// In en, this message translates to:
  /// **'Download server error.'**
  String get downloadServerError;

  /// No description provided for @downloadInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'Invalid response from server.'**
  String get downloadInvalidResponse;

  /// No description provided for @downloadEmptyFile.
  ///
  /// In en, this message translates to:
  /// **'Downloaded file is empty.'**
  String get downloadEmptyFile;

  /// No description provided for @downloadTimeout.
  ///
  /// In en, this message translates to:
  /// **'Download timed out.'**
  String get downloadTimeout;

  /// No description provided for @downloadNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Network error during download.'**
  String get downloadNetworkError;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed.'**
  String get downloadFailed;

  /// No description provided for @duplicateError.
  ///
  /// In en, this message translates to:
  /// **'This already exists.'**
  String get duplicateError;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get emailAddress;

  /// No description provided for @hintEmail.
  ///
  /// In en, this message translates to:
  /// **'name@company.com'**
  String get hintEmail;

  /// No description provided for @pleaseInputValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get pleaseInputValidEmail;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @hintPassword.
  ///
  /// In en, this message translates to:
  /// **'********'**
  String get hintPassword;

  /// No description provided for @requiredPassword.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get requiredPassword;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @homePage.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homePage;

  /// No description provided for @homeShortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'SHORTCUTS'**
  String get homeShortcutsTitle;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @logoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Changes not sent yet stay on this device and go out when you sign in again.'**
  String get logoutSubtitle;

  /// No description provided for @others.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get others;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data available'**
  String get noData;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @searchViewText.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get searchViewText;

  /// No description provided for @unarchive_message.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchive_message;

  /// No description provided for @archive_message.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive_message;

  /// No description provided for @youCanAttachUpToNumFiles.
  ///
  /// In en, this message translates to:
  /// **'You can attach up to {max} files.'**
  String youCanAttachUpToNumFiles(int max);

  /// No description provided for @totalSizeAttachExceedMB.
  ///
  /// In en, this message translates to:
  /// **'Total file size cannot exceed {mb}MB.'**
  String totalSizeAttachExceedMB(int mb);

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @pushNotificationsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Push notifications may be unavailable. Please restart the app if needed.'**
  String get pushNotificationsUnavailable;

  /// Shown when a lazily loaded module fails.
  ///
  /// In en, this message translates to:
  /// **'This part of the app could not load.'**
  String get moduleLoadFailed;

  /// Campaign page fallback when the server has no content.
  ///
  /// In en, this message translates to:
  /// **'No campaign content is available right now.'**
  String get campaignUnavailable;

  /// No description provided for @conflict.
  ///
  /// In en, this message translates to:
  /// **'This was changed somewhere else. Refresh and try again.'**
  String get conflict;

  /// No description provided for @tooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a moment and try again.'**
  String get tooManyRequests;

  /// No description provided for @savedWillSync.
  ///
  /// In en, this message translates to:
  /// **'Saved. It will be sent as soon as you\'re back online.'**
  String get savedWillSync;

  /// No description provided for @sslPinningFailed.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t make a secure connection. Please update the app.'**
  String get sslPinningFailed;

  /// No description provided for @userNotExisted.
  ///
  /// In en, this message translates to:
  /// **'The email or password is incorrect.'**
  String get userNotExisted;

  /// No description provided for @invalidParameters.
  ///
  /// In en, this message translates to:
  /// **'Please check the information you entered.'**
  String get invalidParameters;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email.'**
  String get emailRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password.'**
  String get passwordRequired;

  /// No description provided for @biometricLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Use your password, or try again later.'**
  String get biometricLockedOut;

  /// No description provided for @biometricEnrollmentChanged.
  ///
  /// In en, this message translates to:
  /// **'Your fingerprints or face ID changed. Sign in with your password again.'**
  String get biometricEnrollmentChanged;

  /// No description provided for @biometricFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Try again.'**
  String get biometricFailed;

  /// No description provided for @biometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Biometrics are not set up on this device.'**
  String get biometricUnavailable;

  /// No description provided for @biometricGateLocked.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to view this content'**
  String get biometricGateLocked;

  /// No description provided for @biometricGateUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get biometricGateUnlock;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters.'**
  String get passwordTooShort;

  /// No description provided for @passwordNeedsUppercase.
  ///
  /// In en, this message translates to:
  /// **'Add at least one uppercase letter.'**
  String get passwordNeedsUppercase;

  /// No description provided for @passwordNeedsLowercase.
  ///
  /// In en, this message translates to:
  /// **'Add at least one lowercase letter.'**
  String get passwordNeedsLowercase;

  /// No description provided for @passwordNeedsDigit.
  ///
  /// In en, this message translates to:
  /// **'Add at least one number.'**
  String get passwordNeedsDigit;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get fieldRequired;

  /// No description provided for @invalidPhone.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid phone number.'**
  String get invalidPhone;

  /// No description provided for @otpRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter the code we sent you.'**
  String get otpRequired;

  /// No description provided for @invalidOtp.
  ///
  /// In en, this message translates to:
  /// **'The code is digits only. Check it and try again.'**
  String get invalidOtp;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account to continue.'**
  String get loginSubtitle;

  /// No description provided for @homeUnreadNotifications.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No unread notifications} =1{1 unread notification} other{{count} unread notifications}}'**
  String homeUnreadNotifications(int count);

  /// No description provided for @homeGreetingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Here is what you can try today.'**
  String get homeGreetingSubtitle;

  /// No description provided for @forceUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get forceUpdateTitle;

  /// No description provided for @forceUpdateBody.
  ///
  /// In en, this message translates to:
  /// **'A new version of the app is required to continue. Please update to keep using the app.'**
  String get forceUpdateBody;

  /// No description provided for @forceUpdateButton.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get forceUpdateButton;

  /// No description provided for @consentTitle.
  ///
  /// In en, this message translates to:
  /// **'Help us improve the app'**
  String get consentTitle;

  /// No description provided for @consentBody.
  ///
  /// In en, this message translates to:
  /// **'With your permission, the app sends usage statistics and crash reports. They never include your messages, passwords or payment details. You can change this at any time in Settings.'**
  String get consentBody;

  /// No description provided for @consentAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Usage statistics'**
  String get consentAnalytics;

  /// No description provided for @consentAnalyticsDetail.
  ///
  /// In en, this message translates to:
  /// **'Which screens and features are used, so we know what to improve.'**
  String get consentAnalyticsDetail;

  /// No description provided for @consentCrashReports.
  ///
  /// In en, this message translates to:
  /// **'Crash reports'**
  String get consentCrashReports;

  /// No description provided for @consentCrashReportsDetail.
  ///
  /// In en, this message translates to:
  /// **'What went wrong when the app crashes or shows an error, so we can fix it.'**
  String get consentCrashReportsDetail;

  /// No description provided for @consentDecline.
  ///
  /// In en, this message translates to:
  /// **'Don\'t allow'**
  String get consentDecline;

  /// No description provided for @consentAllowAll.
  ///
  /// In en, this message translates to:
  /// **'Allow all'**
  String get consentAllowAll;

  /// No description provided for @consentChooseEach.
  ///
  /// In en, this message translates to:
  /// **'Choose for each'**
  String get consentChooseEach;

  /// No description provided for @consentSave.
  ///
  /// In en, this message translates to:
  /// **'Save choices'**
  String get consentSave;

  /// No description provided for @privacySection.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacySection;

  /// No description provided for @accountSection.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSection;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete your account and its data'**
  String get deleteAccountSubtitle;

  /// No description provided for @biometricSetting.
  ///
  /// In en, this message translates to:
  /// **'Sign in with biometrics'**
  String get biometricSetting;

  /// No description provided for @biometricSettingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use your fingerprint or face to sign in and to open the app'**
  String get biometricSettingSubtitle;

  /// No description provided for @biometricEnableReason.
  ///
  /// In en, this message translates to:
  /// **'Confirm it\'s you to turn on biometric sign-in'**
  String get biometricEnableReason;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your account and the data stored with it will be deleted permanently, and you will be signed out on this device. This can\'t be undone.'**
  String get deleteAccountConfirmBody;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Your account could not be deleted. Check your connection and try again.'**
  String get deleteAccountFailed;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get accountDeleted;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @continueAsGuest.
  ///
  /// In en, this message translates to:
  /// **'Continue without signing in'**
  String get continueAsGuest;

  /// No description provided for @orSignInWith.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get orSignInWith;

  /// No description provided for @continueWith.
  ///
  /// In en, this message translates to:
  /// **'Continue with {provider}'**
  String continueWith(String provider);

  /// No description provided for @socialLoginRejected.
  ///
  /// In en, this message translates to:
  /// **'That sign-in didn\'t work. Try again, or use your email and password.'**
  String get socialLoginRejected;

  /// No description provided for @socialAccountExists.
  ///
  /// In en, this message translates to:
  /// **'This email already has an account. Sign in with your password.'**
  String get socialAccountExists;

  /// No description provided for @purchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'The purchase didn\'t go through.'**
  String get purchaseFailed;

  /// No description provided for @storeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The store is not available right now. Try again later.'**
  String get storeUnavailable;

  /// No description provided for @purchasePending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your payment. The subscription starts once it\'s paid.'**
  String get purchasePending;

  /// No description provided for @purchaseOfAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'This subscription belongs to another account. Sign in with that account to use it.'**
  String get purchaseOfAnotherAccount;

  /// No description provided for @purchaseBeingConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Your payment went through. We\'re confirming it; you don\'t need to pay again.'**
  String get purchaseBeingConfirmed;

  /// No description provided for @nothingToRestore.
  ///
  /// In en, this message translates to:
  /// **'No subscription was found to restore.'**
  String get nothingToRestore;

  /// No description provided for @subscriptionActive.
  ///
  /// In en, this message translates to:
  /// **'Your subscription is active.'**
  String get subscriptionActive;

  /// No description provided for @paywallTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a plan'**
  String get paywallTitle;

  /// No description provided for @paywallRenewal.
  ///
  /// In en, this message translates to:
  /// **'The subscription renews automatically at the price shown until you cancel. You can cancel at any time in the store.'**
  String get paywallRenewal;

  /// No description provided for @paywallSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get paywallSubscribe;

  /// No description provided for @paywallRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get paywallRestore;

  /// No description provided for @paywallManage.
  ///
  /// In en, this message translates to:
  /// **'Manage subscription'**
  String get paywallManage;

  /// No description provided for @paywallTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get paywallTerms;

  /// No description provided for @paywallPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get paywallPrivacy;

  /// No description provided for @subscriptionRenewsOn.
  ///
  /// In en, this message translates to:
  /// **'Renews on {date}'**
  String subscriptionRenewsOn(String date);

  /// No description provided for @subscriptionEndsOn.
  ///
  /// In en, this message translates to:
  /// **'Ends on {date}'**
  String subscriptionEndsOn(String date);

  /// No description provided for @pricePerDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{price} per day} other{{price} every {count} days}}'**
  String pricePerDays(int count, String price);

  /// No description provided for @pricePerWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{price} per week} other{{price} every {count} weeks}}'**
  String pricePerWeeks(int count, String price);

  /// No description provided for @pricePerMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{price} per month} other{{price} every {count} months}}'**
  String pricePerMonths(int count, String price);

  /// No description provided for @pricePerYears.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{price} per year} other{{price} every {count} years}}'**
  String pricePerYears(int count, String price);

  /// No description provided for @deleteAccountKeepsSubscription.
  ///
  /// In en, this message translates to:
  /// **'You have a subscription. Deleting the account doesn\'t cancel it: cancel it in the store first, or you will still be charged.'**
  String get deleteAccountKeepsSubscription;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
