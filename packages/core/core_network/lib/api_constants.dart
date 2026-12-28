class ApiConstants {
  static const int pageSize = 30;

  // api path
  static const List<String> pathsToIgnoreCheckRefreshToken = [
    '/v1/auth/login',
    '/v1/auth/token/refresh',
    '/v1/auth/logout',
    '/v1/auth/biometric/login',
    '/v1/auth/social/login',
    '/v1/auth/biometric/revoke',
  ];

  // demo categories
  static const String profilePath = '/v1/demo/profile';
  static const String settingsPath = '/v1/demo/settings';
  static const String itemsPath = '/v1/demo/items';
  static const String itemDetailPath = '/v1/demo/items/%d';

  // existing constants that can be kept generic
  static const String appSettings = '/v1/setting/app_settings';
}
