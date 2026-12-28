// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get darkMode => 'Dark Mode';

  @override
  String get theme => 'Theme';

  @override
  String get english => 'English';

  @override
  String get japanese => 'Japanese';

  @override
  String get vietnamese => 'Vietnamese';

  @override
  String get apiUnknowErrorMessage =>
      'An unknown error occurred. Please try again later.';

  @override
  String get apiNoNetworkErrorMessage =>
      'No internet connection. Please check your network.';

  @override
  String get apiTimeoutErrorMessage => 'Request timeout. Please try again.';

  @override
  String get apiInternalServerErrorMessage =>
      'Internal server error. Please contact support.';

  @override
  String get internalServerError =>
      'Something went wrong on our side. Please try again in a moment.';

  @override
  String get serviceUnavailable =>
      'The service is busy right now. Please try again in a moment.';

  @override
  String get unprocessableEntity =>
      'Some of the information could not be accepted. Please check it and try again.';

  @override
  String get notFound => 'We couldn\'t find what you were looking for.';

  @override
  String get forbidden => 'You don\'t have permission to do this.';

  @override
  String get unauthorized =>
      'That didn\'t work. Please check your details and try again.';

  @override
  String get badRequest =>
      'That request couldn\'t be completed. Please check and try again.';

  @override
  String get sessionExpired => 'Session expired. Please log in again.';

  @override
  String get networkError =>
      'No connection. Please check your internet and try again.';

  @override
  String get integrityCheckFailed =>
      'Security check failed. This device may be compromised.';

  @override
  String get biometricNotSetUp =>
      'Biometric login is not set up. Please log in with your password first.';

  @override
  String get biometricLoginLabel => 'Login with Biometrics';

  @override
  String get biometricAuthReason => 'Please authenticate to log in';

  @override
  String get dateYear => 'Year';

  @override
  String get dateMonth => 'Month';

  @override
  String get dateDay => 'Day';

  @override
  String get relativeToday => 'Today';

  @override
  String get relativeYesterday => 'Yesterday';

  @override
  String get relativeTomorrow => 'Tomorrow';

  @override
  String get birthDateSuffix => ' ';

  @override
  String ageYearsOld(int age) {
    return '$age';
  }

  @override
  String get weekdayMonday => 'Monday';

  @override
  String get weekdayTuesday => 'Tuesday';

  @override
  String get weekdayWednesday => 'Wednesday';

  @override
  String get weekdayThursday => 'Thursday';

  @override
  String get weekdayFriday => 'Friday';

  @override
  String get weekdaySaturday => 'Saturday';

  @override
  String get weekdaySunday => 'Sunday';

  @override
  String get storagePermissionDenied => 'Storage permission denied.';

  @override
  String get downloadLinkExpired => 'Download link expired.';

  @override
  String get downloadServerError => 'Download server error.';

  @override
  String get downloadInvalidResponse => 'Invalid response from server.';

  @override
  String get downloadEmptyFile => 'Downloaded file is empty.';

  @override
  String get downloadTimeout => 'Download timed out.';

  @override
  String get downloadNetworkError => 'Network error during download.';

  @override
  String get downloadFailed => 'Download failed.';

  @override
  String get duplicateError => 'This already exists.';

  @override
  String get emailAddress => 'Email Address';

  @override
  String get hintEmail => 'name@company.com';

  @override
  String get pleaseInputValidEmail => 'Please enter a valid email address';

  @override
  String get password => 'Password';

  @override
  String get hintPassword => '********';

  @override
  String get requiredPassword => 'Password is required';

  @override
  String get login => 'Login';

  @override
  String get homePage => 'Home';

  @override
  String get homeShortcutsTitle => 'SHORTCUTS';

  @override
  String get logout => 'Logout';

  @override
  String get logoutSubtitle =>
      'Changes not sent yet stay on this device and go out when you sign in again.';

  @override
  String get others => 'Others';

  @override
  String get unknown => 'Unknown';

  @override
  String get ok => 'OK';

  @override
  String get noData => 'No data available';

  @override
  String get retry => 'Retry';

  @override
  String get confirm => 'Confirm';

  @override
  String get cancel => 'Cancel';

  @override
  String get search => 'Search';

  @override
  String get delete => 'Delete';

  @override
  String get copy => 'Copy';

  @override
  String get reset => 'Reset';

  @override
  String get time => 'Time';

  @override
  String get searchViewText => 'Search...';

  @override
  String get unarchive_message => 'Unarchive';

  @override
  String get archive_message => 'Archive';

  @override
  String youCanAttachUpToNumFiles(int max) {
    return 'You can attach up to $max files.';
  }

  @override
  String totalSizeAttachExceedMB(int mb) {
    return 'Total file size cannot exceed ${mb}MB.';
  }

  @override
  String get loading => 'Loading';

  @override
  String get pushNotificationsUnavailable =>
      'Push notifications may be unavailable. Please restart the app if needed.';

  @override
  String get moduleLoadFailed => 'This part of the app could not load.';

  @override
  String get campaignUnavailable =>
      'No campaign content is available right now.';

  @override
  String get conflict =>
      'This was changed somewhere else. Refresh and try again.';

  @override
  String get tooManyRequests =>
      'Too many attempts. Please wait a moment and try again.';

  @override
  String get savedWillSync =>
      'Saved. It will be sent as soon as you\'re back online.';

  @override
  String get sslPinningFailed =>
      'We couldn\'t make a secure connection. Please update the app.';

  @override
  String get userNotExisted => 'The email or password is incorrect.';

  @override
  String get invalidParameters => 'Please check the information you entered.';

  @override
  String get emailRequired => 'Please enter your email.';

  @override
  String get passwordRequired => 'Please enter your password.';

  @override
  String get biometricLockedOut =>
      'Too many attempts. Use your password, or try again later.';

  @override
  String get biometricEnrollmentChanged =>
      'Your fingerprints or face ID changed. Sign in with your password again.';

  @override
  String get biometricFailed => 'Authentication failed. Try again.';

  @override
  String get biometricUnavailable =>
      'Biometrics are not set up on this device.';

  @override
  String get biometricGateLocked => 'Authenticate to view this content';

  @override
  String get biometricGateUnlock => 'Unlock';

  @override
  String get passwordTooShort => 'Use at least 8 characters.';

  @override
  String get passwordNeedsUppercase => 'Add at least one uppercase letter.';

  @override
  String get passwordNeedsLowercase => 'Add at least one lowercase letter.';

  @override
  String get passwordNeedsDigit => 'Add at least one number.';

  @override
  String get fieldRequired => 'This field is required.';

  @override
  String get invalidPhone => 'Please enter a valid phone number.';

  @override
  String get otpRequired => 'Please enter the code we sent you.';

  @override
  String get invalidOtp => 'The code is digits only. Check it and try again.';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Sign in to your account to continue.';

  @override
  String homeUnreadNotifications(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread notifications',
      one: '1 unread notification',
      zero: 'No unread notifications',
    );
    return '$_temp0';
  }

  @override
  String get homeGreetingSubtitle => 'Here is what you can try today.';

  @override
  String get forceUpdateTitle => 'Update required';

  @override
  String get forceUpdateBody =>
      'A new version of the app is required to continue. Please update to keep using the app.';

  @override
  String get forceUpdateButton => 'Update now';

  @override
  String get consentTitle => 'Help us improve the app';

  @override
  String get consentBody =>
      'With your permission, the app sends usage statistics and crash reports. They never include your messages, passwords or payment details. You can change this at any time in Settings.';

  @override
  String get consentAnalytics => 'Usage statistics';

  @override
  String get consentAnalyticsDetail =>
      'Which screens and features are used, so we know what to improve.';

  @override
  String get consentCrashReports => 'Crash reports';

  @override
  String get consentCrashReportsDetail =>
      'What went wrong when the app crashes or shows an error, so we can fix it.';

  @override
  String get consentDecline => 'Don\'t allow';

  @override
  String get consentAllowAll => 'Allow all';

  @override
  String get consentChooseEach => 'Choose for each';

  @override
  String get consentSave => 'Save choices';

  @override
  String get privacySection => 'Privacy';

  @override
  String get accountSection => 'Account';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountSubtitle =>
      'Permanently delete your account and its data';

  @override
  String get biometricSetting => 'Sign in with biometrics';

  @override
  String get biometricSettingSubtitle =>
      'Use your fingerprint or face to sign in and to open the app';

  @override
  String get biometricEnableReason =>
      'Confirm it\'s you to turn on biometric sign-in';

  @override
  String get deleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get deleteAccountConfirmBody =>
      'Your account and the data stored with it will be deleted permanently, and you will be signed out on this device. This can\'t be undone.';

  @override
  String get deleteAccountFailed =>
      'Your account could not be deleted. Check your connection and try again.';

  @override
  String get accountDeleted => 'Your account has been deleted.';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get continueAsGuest => 'Continue without signing in';

  @override
  String get orSignInWith => 'or';

  @override
  String continueWith(String provider) {
    return 'Continue with $provider';
  }

  @override
  String get socialLoginRejected =>
      'That sign-in didn\'t work. Try again, or use your email and password.';

  @override
  String get socialAccountExists =>
      'This email already has an account. Sign in with your password.';

  @override
  String get purchaseFailed => 'The purchase didn\'t go through.';

  @override
  String get storeUnavailable =>
      'The store is not available right now. Try again later.';

  @override
  String get purchasePending =>
      'Waiting for your payment. The subscription starts once it\'s paid.';

  @override
  String get purchaseOfAnotherAccount =>
      'This subscription belongs to another account. Sign in with that account to use it.';

  @override
  String get purchaseBeingConfirmed =>
      'Your payment went through. We\'re confirming it; you don\'t need to pay again.';

  @override
  String get nothingToRestore => 'No subscription was found to restore.';

  @override
  String get subscriptionActive => 'Your subscription is active.';

  @override
  String get paywallTitle => 'Choose a plan';

  @override
  String get paywallRenewal =>
      'The subscription renews automatically at the price shown until you cancel. You can cancel at any time in the store.';

  @override
  String get paywallSubscribe => 'Subscribe';

  @override
  String get paywallRestore => 'Restore purchases';

  @override
  String get paywallManage => 'Manage subscription';

  @override
  String get paywallTerms => 'Terms of use';

  @override
  String get paywallPrivacy => 'Privacy policy';

  @override
  String subscriptionRenewsOn(String date) {
    return 'Renews on $date';
  }

  @override
  String subscriptionEndsOn(String date) {
    return 'Ends on $date';
  }

  @override
  String pricePerDays(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price every $count days',
      one: '$price per day',
    );
    return '$_temp0';
  }

  @override
  String pricePerWeeks(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price every $count weeks',
      one: '$price per week',
    );
    return '$_temp0';
  }

  @override
  String pricePerMonths(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price every $count months',
      one: '$price per month',
    );
    return '$_temp0';
  }

  @override
  String pricePerYears(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price every $count years',
      one: '$price per year',
    );
    return '$_temp0';
  }

  @override
  String get deleteAccountKeepsSubscription =>
      'You have a subscription. Deleting the account doesn\'t cancel it: cancel it in the store first, or you will still be charged.';
}
