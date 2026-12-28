// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'kitchen_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class KitchenLocalizationsVi extends KitchenLocalizations {
  KitchenLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get title => 'Bếp';

  @override
  String get live => 'Trực tiếp';

  @override
  String get connecting => 'Đang kết nối';

  @override
  String get reconnecting => 'Mất kết nối, đang nối lại';

  @override
  String get failed => 'Máy chủ từ chối luồng đơn';

  @override
  String get paused => 'Tạm dừng';

  @override
  String get retry => 'Thử lại';

  @override
  String get loadFailed => 'Chưa tải được đơn. Bảng tự tải lại khi có mạng.';

  @override
  String get empty => 'Chưa có đơn';

  @override
  String get paid => 'Đã thu';

  @override
  String get unpaid => 'Chưa thu';

  @override
  String get sendingNow => 'Đang gửi';

  @override
  String get moveRefused =>
      'Đơn này vừa được máy khác chuyển. Bảng đã cập nhật.';

  @override
  String get moveFailed => 'Chưa chuyển được đơn, thử lại nhé.';

  @override
  String get columnAccepted => 'Mới';

  @override
  String get columnPreparing => 'Đang làm';

  @override
  String get columnReady => 'Xong, chờ lấy';

  @override
  String get columnCollected => 'Đã giao';

  @override
  String get actionAccepted => 'Bắt đầu làm';

  @override
  String get actionPreparing => 'Làm xong';

  @override
  String get actionReady => 'Đã giao khách';

  @override
  String waitingCount(int n) {
    return '$n thao tác chờ gửi';
  }

  @override
  String stallLetter(String letter) {
    return 'Quầy $letter';
  }
}
