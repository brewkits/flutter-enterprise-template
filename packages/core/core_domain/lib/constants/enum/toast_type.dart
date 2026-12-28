enum ToastType { success, error, info, warning }

class ToastDuration {
  const ToastDuration._();
  static const Duration short = Duration(seconds: 2);
  static const Duration medium = Duration(seconds: 4);
  static const Duration long = Duration(seconds: 6);
}
