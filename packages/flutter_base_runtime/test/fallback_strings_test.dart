import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('crash and update screens follow the language, English otherwise', () {
    expect(FallbackStrings.forLanguage('vi').crashTitle, 'Đã có lỗi xảy ra');
    expect(FallbackStrings.forLanguage('vi_VN').send, 'Gửi báo cáo');
    expect(FallbackStrings.forLanguage('ja').skip, 'スキップ');
    expect(FallbackStrings.forLanguage('de').crashTitle, 'Something went wrong');
  });
}
