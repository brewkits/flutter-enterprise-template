import 'package:core_domain/domain/app_setting.dart';
import 'package:core_domain/domain/core_user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppSetting', () {
    test('reads the server key/value list, skipping what it does not know or cannot parse', () {
      final setting = AppSetting.fromListFields([
        {'key': 'cloud_front_url', 'value': 'https://cdn.example.com'},
        {'key': 'number_file_attach', 'value': '5'},
        {'key': 'total_file_length_attach', 'value': 'not a number'},
        {'key': 'something_new', 'value': 1},
        'not a map',
      ]);

      expect(setting.cloudFrontUrl, 'https://cdn.example.com');
      expect(setting.numberFileAttach, 5);
      expect(setting.totalFileLengthAttach, 0);
    });

    test('a key the server leaves out, or sends unreadable, keeps the given default', () {
      // Before: a missing key became 0, and "attach at most 0 files" blocked
      // every attachment.
      final defaults = AppSetting(cloudFrontUrl: 'https://env-cdn', numberFileAttach: 10, totalFileLengthAttach: 20);
      final setting = AppSetting.fromListFields([
        {'key': 'number_file_attach', 'value': '3'},
        {'key': 'total_file_length_attach', 'value': 'not a number'},
      ], defaults: defaults);

      expect(setting.numberFileAttach, 3);
      expect(setting.totalFileLengthAttach, 20);
      expect(setting.cloudFrontUrl, 'https://env-cdn');
    });

    test('an empty list gives the defaults; JSON round-trips', () {
      final empty = AppSetting.fromListFields(const []);
      expect(empty.cloudFrontUrl, '');
      expect(empty.numberFileAttach, 0);

      final setting = AppSetting(cloudFrontUrl: 'u', numberFileAttach: 3, totalFileLengthAttach: 2.5);
      final read = AppSetting.fromJson(setting.toJson());
      expect(read.cloudFrontUrl, 'u');
      expect(read.numberFileAttach, 3);
      expect(read.totalFileLengthAttach, 2.5);
    });
  });

  group('CoreUser', () {
    test('JSON round-trips, optional fields included', () {
      const user = CoreUser(id: 7, name: 'Alice', email: 'a@example.com', avatarPath: 'a.png');
      expect(CoreUser.fromJson(user.toJson()), user);
      expect(CoreUser.fromJson(const {'id': 8, 'name': 'Bob'}).email, isNull);
    });

    test('toString leaves out the avatar path', () {
      expect(
        const CoreUser(id: 1, name: 'A', avatarPath: 'secret/path.png').toString(),
        isNot(contains('secret')),
      );
    });
  });
}
