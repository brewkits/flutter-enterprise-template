// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get settings => 'Cài đặt';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get darkMode => 'Chế độ tối';

  @override
  String get theme => 'Giao diện';

  @override
  String get english => 'Tiếng Anh';

  @override
  String get japanese => 'Tiếng Nhật';

  @override
  String get vietnamese => 'Tiếng Việt';

  @override
  String get apiUnknowErrorMessage =>
      'Đã xảy ra lỗi không xác định. Vui lòng thử lại sau.';

  @override
  String get apiNoNetworkErrorMessage =>
      'Không có kết nối internet. Vui lòng kiểm tra mạng.';

  @override
  String get apiTimeoutErrorMessage =>
      'Yêu cầu hết thời gian. Vui lòng thử lại.';

  @override
  String get apiInternalServerErrorMessage =>
      'Lỗi máy chủ nội bộ. Vui lòng liên hệ hỗ trợ.';

  @override
  String get internalServerError =>
      'Hệ thống đang gặp sự cố. Bạn thử lại sau ít phút nhé.';

  @override
  String get serviceUnavailable =>
      'Dịch vụ đang bận. Bạn thử lại sau ít phút nhé.';

  @override
  String get unprocessableEntity =>
      'Một số thông tin chưa hợp lệ. Bạn kiểm tra lại rồi thử lại nhé.';

  @override
  String get notFound => 'Không tìm thấy nội dung bạn cần.';

  @override
  String get forbidden => 'Bạn không có quyền thực hiện thao tác này.';

  @override
  String get unauthorized =>
      'Chưa thực hiện được. Bạn kiểm tra lại thông tin rồi thử lại nhé.';

  @override
  String get badRequest =>
      'Không thực hiện được yêu cầu. Bạn kiểm tra lại rồi thử lại nhé.';

  @override
  String get sessionExpired =>
      'Phiên làm việc hết hạn. Vui lòng đăng nhập lại.';

  @override
  String get networkError =>
      'Không có kết nối mạng. Bạn kiểm tra internet rồi thử lại nhé.';

  @override
  String get integrityCheckFailed =>
      'Kiểm tra bảo mật thất bại. Thiết bị có thể đã bị xâm phạm.';

  @override
  String get biometricNotSetUp =>
      'Chưa thiết lập đăng nhập sinh trắc học. Vui lòng đăng nhập bằng mật khẩu trước.';

  @override
  String get biometricLoginLabel => 'Đăng nhập bằng sinh trắc học';

  @override
  String get biometricAuthReason => 'Vui lòng xác thực để đăng nhập';

  @override
  String get dateYear => 'Năm';

  @override
  String get dateMonth => 'Tháng';

  @override
  String get dateDay => 'Ngày';

  @override
  String get relativeToday => 'Hôm nay';

  @override
  String get relativeYesterday => 'Hôm qua';

  @override
  String get relativeTomorrow => 'Ngày mai';

  @override
  String get birthDateSuffix => ' ';

  @override
  String ageYearsOld(int age) {
    return '$age tuổi';
  }

  @override
  String get weekdayMonday => 'Thứ Hai';

  @override
  String get weekdayTuesday => 'Thứ Ba';

  @override
  String get weekdayWednesday => 'Thứ Tư';

  @override
  String get weekdayThursday => 'Thứ Năm';

  @override
  String get weekdayFriday => 'Thứ Sáu';

  @override
  String get weekdaySaturday => 'Thứ Bảy';

  @override
  String get weekdaySunday => 'Chủ Nhật';

  @override
  String get storagePermissionDenied => 'Quyền truy cập bộ nhớ bị từ chối.';

  @override
  String get downloadLinkExpired => 'Liên kết tải xuống hết hạn.';

  @override
  String get downloadServerError => 'Lỗi máy chủ tải xuống.';

  @override
  String get downloadInvalidResponse => 'Phản hồi không hợp lệ từ máy chủ.';

  @override
  String get downloadEmptyFile => 'Tệp tải xuống trống.';

  @override
  String get downloadTimeout => 'Tải xuống quá thời gian.';

  @override
  String get downloadNetworkError => 'Lỗi mạng khi tải xuống.';

  @override
  String get downloadFailed => 'Tải xuống thất bại.';

  @override
  String get duplicateError => 'Mục này đã tồn tại.';

  @override
  String get emailAddress => 'Địa chỉ Email';

  @override
  String get hintEmail => 'name@company.com';

  @override
  String get pleaseInputValidEmail => 'Vui lòng nhập địa chỉ email hợp lệ';

  @override
  String get password => 'Mật khẩu';

  @override
  String get hintPassword => '********';

  @override
  String get requiredPassword => 'Mật khẩu là bắt buộc';

  @override
  String get login => 'Đăng nhập';

  @override
  String get homePage => 'Trang chủ';

  @override
  String get homeShortcutsTitle => 'LỐI TẮT';

  @override
  String get logout => 'Đăng xuất';

  @override
  String get logoutSubtitle =>
      'Thay đổi chưa gửi được giữ trên máy, và sẽ gửi khi bạn đăng nhập lại.';

  @override
  String get others => 'Khác';

  @override
  String get unknown => 'Không xác định';

  @override
  String get ok => 'OK';

  @override
  String get noData => 'Không có dữ liệu';

  @override
  String get retry => 'Thử lại';

  @override
  String get confirm => 'Xác nhận';

  @override
  String get cancel => 'Hủy';

  @override
  String get search => 'Tìm kiếm';

  @override
  String get delete => 'Xóa';

  @override
  String get copy => 'Sao chép';

  @override
  String get reset => 'Đặt lại';

  @override
  String get time => 'Thời gian';

  @override
  String get searchViewText => 'Tìm kiếm...';

  @override
  String get unarchive_message => 'Bỏ lưu trữ';

  @override
  String get archive_message => 'Lưu trữ';

  @override
  String youCanAttachUpToNumFiles(int max) {
    return 'Bạn có thể đính kèm tối đa $max tệp.';
  }

  @override
  String totalSizeAttachExceedMB(int mb) {
    return 'Tổng dung lượng tệp không được vượt quá ${mb}MB.';
  }

  @override
  String get loading => 'Đang tải';

  @override
  String get pushNotificationsUnavailable =>
      'Thông báo đẩy có thể không hoạt động. Vui lòng khởi động lại ứng dụng nếu cần.';

  @override
  String get moduleLoadFailed => 'Không tải được phần này của ứng dụng.';

  @override
  String get campaignUnavailable => 'Hiện chưa có nội dung chiến dịch.';

  @override
  String get conflict =>
      'Dữ liệu vừa được thay đổi ở nơi khác. Bạn tải lại rồi thử lại nhé.';

  @override
  String get tooManyRequests =>
      'Bạn thử quá nhiều lần. Chờ một lát rồi thử lại nhé.';

  @override
  String get savedWillSync => 'Đã lưu. Có mạng lại là tự gửi đi.';

  @override
  String get sslPinningFailed =>
      'Không tạo được kết nối an toàn. Bạn cập nhật ứng dụng nhé.';

  @override
  String get userNotExisted => 'Email hoặc mật khẩu chưa đúng.';

  @override
  String get invalidParameters => 'Bạn kiểm tra lại thông tin đã nhập nhé.';

  @override
  String get emailRequired => 'Bạn nhập email nhé.';

  @override
  String get passwordRequired => 'Bạn nhập mật khẩu nhé.';

  @override
  String get biometricLockedOut =>
      'Bạn đã thử quá nhiều lần. Hãy dùng mật khẩu, hoặc thử lại sau nhé.';

  @override
  String get biometricEnrollmentChanged =>
      'Vân tay hoặc khuôn mặt trên máy đã thay đổi. Bạn đăng nhập lại bằng mật khẩu nhé.';

  @override
  String get biometricFailed => 'Xác thực không thành công. Bạn thử lại nhé.';

  @override
  String get biometricUnavailable => 'Thiết bị này chưa cài đặt sinh trắc học.';

  @override
  String get biometricGateLocked => 'Xác thực để xem nội dung này';

  @override
  String get biometricGateUnlock => 'Mở khoá';

  @override
  String get passwordTooShort => 'Bạn dùng ít nhất 8 ký tự nhé.';

  @override
  String get passwordNeedsUppercase => 'Bạn thêm ít nhất một chữ hoa nhé.';

  @override
  String get passwordNeedsLowercase => 'Bạn thêm ít nhất một chữ thường nhé.';

  @override
  String get passwordNeedsDigit => 'Bạn thêm ít nhất một chữ số nhé.';

  @override
  String get fieldRequired => 'Bạn điền mục này nhé.';

  @override
  String get invalidPhone => 'Bạn nhập số điện thoại hợp lệ nhé.';

  @override
  String get otpRequired => 'Bạn nhập mã vừa được gửi tới bạn nhé.';

  @override
  String get invalidOtp => 'Mã chỉ gồm chữ số. Bạn kiểm tra rồi thử lại nhé.';

  @override
  String get loginTitle => 'Chào mừng trở lại';

  @override
  String get loginSubtitle => 'Đăng nhập vào tài khoản để tiếp tục.';

  @override
  String homeUnreadNotifications(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count thông báo chưa đọc',
      zero: 'Không có thông báo chưa đọc',
    );
    return '$_temp0';
  }

  @override
  String get homeGreetingSubtitle => 'Đây là những gì bạn có thể thử hôm nay.';

  @override
  String get forceUpdateTitle => 'Cần cập nhật';

  @override
  String get forceUpdateBody =>
      'Cần phiên bản mới của ứng dụng để tiếp tục. Vui lòng cập nhật để dùng tiếp.';

  @override
  String get forceUpdateButton => 'Cập nhật ngay';

  @override
  String get consentTitle => 'Giúp chúng tôi cải thiện ứng dụng';

  @override
  String get consentBody =>
      'Nếu bạn cho phép, ứng dụng sẽ gửi số liệu sử dụng và báo cáo lỗi. Các báo cáo này không bao giờ chứa tin nhắn, mật khẩu hay thông tin thanh toán của bạn. Bạn có thể đổi lựa chọn bất cứ lúc nào trong Cài đặt.';

  @override
  String get consentAnalytics => 'Số liệu sử dụng';

  @override
  String get consentAnalyticsDetail =>
      'Màn hình và tính năng nào được dùng, để biết nên cải thiện chỗ nào.';

  @override
  String get consentCrashReports => 'Báo cáo lỗi';

  @override
  String get consentCrashReportsDetail =>
      'Chuyện gì xảy ra khi ứng dụng bị treo hoặc báo lỗi, để sửa cho nhanh.';

  @override
  String get consentDecline => 'Không cho phép';

  @override
  String get consentAllowAll => 'Cho phép tất cả';

  @override
  String get consentChooseEach => 'Chọn từng mục';

  @override
  String get consentSave => 'Lưu lựa chọn';

  @override
  String get privacySection => 'Quyền riêng tư';

  @override
  String get accountSection => 'Tài khoản';

  @override
  String get deleteAccount => 'Xoá tài khoản';

  @override
  String get deleteAccountSubtitle =>
      'Xoá vĩnh viễn tài khoản và dữ liệu của bạn';

  @override
  String get biometricSetting => 'Đăng nhập bằng sinh trắc học';

  @override
  String get biometricSettingSubtitle =>
      'Dùng vân tay hoặc khuôn mặt để đăng nhập và mở ứng dụng';

  @override
  String get biometricEnableReason =>
      'Xác nhận là bạn để bật đăng nhập bằng sinh trắc học';

  @override
  String get deleteAccountConfirmTitle => 'Xoá tài khoản của bạn?';

  @override
  String get deleteAccountConfirmBody =>
      'Tài khoản và dữ liệu đi kèm sẽ bị xoá vĩnh viễn, và bạn sẽ bị đăng xuất trên máy này. Không thể hoàn tác.';

  @override
  String get deleteAccountFailed =>
      'Chưa xoá được tài khoản. Kiểm tra kết nối rồi thử lại.';

  @override
  String get accountDeleted => 'Tài khoản của bạn đã được xoá.';

  @override
  String get showPassword => 'Hiện mật khẩu';

  @override
  String get hidePassword => 'Ẩn mật khẩu';

  @override
  String get continueAsGuest => 'Tiếp tục không cần đăng nhập';

  @override
  String get orSignInWith => 'hoặc';

  @override
  String continueWith(String provider) {
    return 'Tiếp tục với $provider';
  }

  @override
  String get socialLoginRejected =>
      'Đăng nhập không thành công. Hãy thử lại hoặc dùng email và mật khẩu.';

  @override
  String get socialAccountExists =>
      'Email này đã có tài khoản. Hãy đăng nhập bằng mật khẩu.';

  @override
  String get purchaseFailed => 'Giao dịch không thành công.';

  @override
  String get storeUnavailable =>
      'Hiện không kết nối được với cửa hàng. Hãy thử lại sau.';

  @override
  String get purchasePending =>
      'Đang chờ bạn thanh toán. Gói sẽ bắt đầu khi thanh toán xong.';

  @override
  String get purchaseOfAnotherAccount =>
      'Gói này thuộc về tài khoản khác. Hãy đăng nhập tài khoản đó để dùng.';

  @override
  String get purchaseBeingConfirmed =>
      'Bạn đã thanh toán. Chúng tôi đang xác nhận, bạn không cần trả lại.';

  @override
  String get nothingToRestore => 'Không tìm thấy gói nào để khôi phục.';

  @override
  String get subscriptionActive => 'Gói của bạn đang hoạt động.';

  @override
  String get paywallTitle => 'Chọn gói';

  @override
  String get paywallRenewal =>
      'Gói tự động gia hạn theo giá hiển thị cho đến khi bạn hủy. Bạn có thể hủy bất cứ lúc nào trong cửa hàng ứng dụng.';

  @override
  String get paywallSubscribe => 'Đăng ký';

  @override
  String get paywallRestore => 'Khôi phục giao dịch';

  @override
  String get paywallManage => 'Quản lý gói';

  @override
  String get paywallTerms => 'Điều khoản sử dụng';

  @override
  String get paywallPrivacy => 'Chính sách quyền riêng tư';

  @override
  String subscriptionRenewsOn(String date) {
    return 'Gia hạn ngày $date';
  }

  @override
  String subscriptionEndsOn(String date) {
    return 'Kết thúc ngày $date';
  }

  @override
  String pricePerDays(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price mỗi $count ngày',
      one: '$price/ngày',
    );
    return '$_temp0';
  }

  @override
  String pricePerWeeks(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price mỗi $count tuần',
      one: '$price/tuần',
    );
    return '$_temp0';
  }

  @override
  String pricePerMonths(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price mỗi $count tháng',
      one: '$price/tháng',
    );
    return '$_temp0';
  }

  @override
  String pricePerYears(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price mỗi $count năm',
      one: '$price/năm',
    );
    return '$_temp0';
  }

  @override
  String get deleteAccountKeepsSubscription =>
      'Bạn đang có gói trả phí. Xóa tài khoản không hủy gói: hãy hủy trong cửa hàng ứng dụng trước, nếu không bạn vẫn bị tính tiền.';
}
