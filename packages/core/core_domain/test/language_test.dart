import 'package:core_domain/constants/enum/language.dart';
import 'package:test/test.dart';

void main() {
  tearDown(() => Language.supported = Language.values);

  test('a code gives its language, in any case; an unknown one English', () {
    expect(Language.fromCode('VI'), Language.vietnamese);
    expect(Language.fromCode('xx'), Language.english);
  });

  test("an app's own languages replace the base's", () {
    const korean = Language(code: 'ko', name: '한국어');
    Language.supported = const [korean, Language.japanese];
    expect(Language.fromCode('ko'), korean);
    // No English in this app: its first language.
    expect(Language.fromCode('en'), korean);
  });
}
