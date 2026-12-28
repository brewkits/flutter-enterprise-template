// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'quay_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class QuayLocalizationsVi extends QuayLocalizations {
  QuayLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'Quầy';

  @override
  String get fakeMoney => 'Tiền giả, từ mock server';

  @override
  String get openShiftTitle => 'Mở ca bán';

  @override
  String get openShiftHint =>
      'Chọn quầy bạn đứng hôm nay. Mỗi quầy bán từ cùng một kho.';

  @override
  String get openShift => 'Mở ca';

  @override
  String get closeShift => 'Chốt ca';

  @override
  String get sellTitle => 'Bán hàng';

  @override
  String get online => 'Có mạng';

  @override
  String get offline => 'Mất mạng, vẫn bán được';

  @override
  String get syncNow => 'Gửi ngay';

  @override
  String get menuStale => 'Menu đang dùng bản lưu trên máy';

  @override
  String get emptyMenu => 'Chưa có menu. Kéo xuống để tải khi có mạng.';

  @override
  String get cartEmpty => 'Chạm món để thêm vào đơn';

  @override
  String get clearCart => 'Xoá đơn';

  @override
  String get currentOrder => 'Đơn hiện tại';

  @override
  String get total => 'Tổng cộng';

  @override
  String get soldOutBadge => 'Hết hàng';

  @override
  String get addOne => 'Thêm một';

  @override
  String get removeOne => 'Bớt một';

  @override
  String get payTitle => 'Thu tiền';

  @override
  String get payHint =>
      'Khách quét mã bằng ví. Đây là mã giả của tài khoản demo.';

  @override
  String get customerScanned => 'Khách đã quét';

  @override
  String get paying => 'Đang ghi đơn…';

  @override
  String get ordersTitle => 'Đơn trong ca';

  @override
  String get noOrders => 'Chưa có đơn nào trong ca';

  @override
  String get newSale => 'Bán đơn mới';

  @override
  String get viewOrders => 'Xem đơn';

  @override
  String get closeShiftTitle => 'Chốt ca?';

  @override
  String get cancel => 'Thôi';

  @override
  String get switchCashier => 'Đổi thu ngân';

  @override
  String get switchCashierBody =>
      'Bạn sẽ đăng xuất. Ca đang mở và các đơn chưa gửi được giữ trên máy cho bạn, và sẽ gửi khi bạn đăng nhập lại. Người sau không thấy chúng.';

  @override
  String get noticeBody => 'Chạm để xem báo cáo ca và đối chiếu tiền.';

  @override
  String get reportTitle => 'Báo cáo ca';

  @override
  String get reportLocked => 'Doanh thu ca chỉ người thu ngân xem được.';

  @override
  String get reportUnlockReason => 'Xác nhận là bạn để xem doanh thu ca';

  @override
  String get serverCheck => 'Đối chiếu với server';

  @override
  String get serverWaiting =>
      'Ca chưa gửi xong. Đối chiếu khi mọi lệnh đã lên server.';

  @override
  String get serverUnavailable => 'Chưa liên lạc được server.';

  @override
  String get retry => 'Thử lại';

  @override
  String get shiftOpen => 'Ca đang mở';

  @override
  String stallNamed(String name) {
    return 'Quầy $name';
  }

  @override
  String pendingWritesCount(int n) {
    return '$n lệnh chờ gửi';
  }

  @override
  String get stockNone => 'Hết';

  @override
  String stockCount(int n) {
    return 'Còn $n';
  }

  @override
  String chargeAmount(String amount) {
    return 'Thu $amount';
  }

  @override
  String itemCountOf(int n) {
    return '$n món';
  }

  @override
  String shiftTotalOf(String amount) {
    return 'Đã thu $amount';
  }

  @override
  String closeShiftBodyWaiting(int n) {
    return '$n lệnh còn chờ gửi. Máy sẽ tự gửi, kể cả khi bạn tắt app, và báo bạn khi xong.';
  }

  @override
  String get closeShiftBodyDone =>
      'Máy gửi báo cáo ca lên server để đối chiếu.';

  @override
  String noticeTitleAt(String stall) {
    return 'Đã gửi xong ca $stall';
  }

  @override
  String reportOrdersOf(int n) {
    return '$n đơn';
  }

  @override
  String reportPaidOf(int n) {
    return '$n đơn đã thu';
  }

  @override
  String reportSoldOutOf(int n) {
    return '$n đơn hết hàng, không thu tiền';
  }

  @override
  String reportFailedOf(int n) {
    return '$n đơn không thành công';
  }

  @override
  String reportQueuedOf(int n) {
    return '$n đơn còn chờ gửi';
  }

  @override
  String serverMatchesOf(String amount, int paid) {
    return 'Khớp: server ghi nhận $paid đơn đã thu, tổng $amount.';
  }

  @override
  String serverDiffersOf(String local, String server) {
    return 'Lệch: máy ghi $local, server ghi $server.';
  }

  @override
  String get statusQueued => 'Chờ gửi';

  @override
  String get statusPaid => 'Đã thu';

  @override
  String get statusSoldOut => 'Hết hàng, không thu tiền';

  @override
  String get statusFailed => 'Không thành công';

  @override
  String get statusDetailQueued =>
      'Đơn đã lưu trên máy và tự gửi khi mạng ổn, mỗi đơn đúng một lần. Bấm Gửi ngay để gửi luôn.';

  @override
  String get statusDetailPaid => 'Khách đã trả, bếp đã nhận đơn.';

  @override
  String get statusDetailSoldOut =>
      'Quầy khác đã bán món cuối. Thanh toán bị huỷ trước khi gửi nên khách không mất tiền.';

  @override
  String get statusDetailFailed => 'Xem lý do bên dưới.';

  @override
  String get shiftNotFound =>
      'Ca này không thuộc tài khoản của bạn. Hãy đăng nhập bằng tài khoản thu ngân đã bán ca này.';
}
