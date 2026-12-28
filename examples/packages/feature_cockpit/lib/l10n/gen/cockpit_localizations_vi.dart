// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'cockpit_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class CockpitLocalizationsVi extends CockpitLocalizations {
  CockpitLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get title => 'Buồng lái sự cố';

  @override
  String get open => 'Mở buồng lái sự cố';

  @override
  String get close => 'Đóng';

  @override
  String get devOnly => 'Chỉ có ở bản dev, chỉ chạy với mock server.';

  @override
  String get presets => 'Làm hỏng một thứ';

  @override
  String get resetAll => 'Tắt hết lỗi';

  @override
  String get active => 'Đang bật';

  @override
  String get noFaults => 'Không có lỗi nào đang bật';

  @override
  String get outbox => 'Hàng đợi outbox';

  @override
  String get outboxEmpty => 'Trống: mọi lệnh đã gửi';

  @override
  String get server => 'Server';

  @override
  String get unreachable =>
      'Không thấy mock server. Buồng lái cần tools/mock_server.';

  @override
  String get money => 'Bảo toàn tiền';

  @override
  String get moneyOk =>
      'Tổng tiền không đổi: không đồng nào sinh ra hay mất đi.';

  @override
  String get moneyBroken => 'Tổng tiền đã thay đổi!';

  @override
  String get failed => 'Mock server không nhận lệnh.';

  @override
  String get presetLostResponse => 'Mất phản hồi sau khi server đã ghi';

  @override
  String get presetDropStream => 'Cắt luồng đơn của bếp';

  @override
  String get presetServerErrors => 'Server lỗi 503 ba lần';

  @override
  String get presetSlow => 'Server chậm 2 giây';

  @override
  String get presetClockSkew => 'Đồng hồ server lệch 10 phút';

  @override
  String get presetCorruptOta => 'Hỏng banner OTA (sai checksum)';

  @override
  String get presetExpireTokens => 'Làm hết hạn mọi token';

  @override
  String get presetRevokeSessions => 'Thu hồi mọi phiên đăng nhập';

  @override
  String get presetForceUpdate =>
      'Ngừng hỗ trợ bản app này (bắt buộc cập nhật)';

  @override
  String retriesCount(int n) {
    return 'thử $n lần';
  }

  @override
  String appliedWhat(String what) {
    return 'Đã bật: $what';
  }

  @override
  String get statRequests => 'Request';

  @override
  String get statIdempotentReplays => 'Lần trả lại theo idempotency';

  @override
  String get statChaosFailures => 'Lỗi do chaos';

  @override
  String get statDroppedAfterCommit => 'Phản hồi bị cắt sau khi ghi';

  @override
  String get statStreamEventsReplayed => 'Sự kiện phát lại khi nối lại';

  @override
  String get statOpenStreams => 'Luồng SSE đang mở';

  @override
  String get statTxnCount => 'Giao dịch';

  @override
  String get statRefreshCalls => 'Lần làm mới token';

  @override
  String get statAnalyticsEvents => 'Sự kiện analytics server đã nhận';
}
