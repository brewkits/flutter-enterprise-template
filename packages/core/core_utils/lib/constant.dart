class Constant {
  static const int timeResendOtp = 180; // seconds
  static const int defaultPageSize = 30;
  static const double defaultMoreRange = 400;
  static const double defaultShowScrollToTopRange = 200;
  static const double defaultItemSpacing = 1;

  /// Badge count limit for display (shows "99+" when count exceeds this)
  static const int badgeCountLimit = 99;
  static const String badgeCountLimitDisplay = '99+';

  /// Update Profile Image Constants
  /// Maximum width for profile image (pixels)
  static const int profileImageMaxWidth = 1000;

  /// Maximum height for profile image (pixels)
  static const int profileImageMaxHeight = 1000;

  /// Image quality for profile image (0-100)
  static const int profileImageQuality = 85;

  /// Maximum character length for profile name fields
  static const int profileFieldMaxLength = 50;

  /// File types that can be attached.
  static const fileAttachExtensions = [
    'pdf',
    'doc',
    'docx',
    'txt',
    'rtf',
    'odt',
    'xls',
    'xlsx',
    'png',
    'jpg',
    'jpeg',
    'gif',
    'zip',
    'rar',
  ];
}
