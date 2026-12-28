import 'package:flutter_base_core/utils/url_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _Launcher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <String, PreferredLaunchMode>{};

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened[url] = options.mode;
    return true;
  }
}

void main() {
  late _Launcher launcher;
  setUp(() => UrlLauncherPlatform.instance = launcher = _Launcher());

  test('web addresses open outside the app; mail and phone in their own', () async {
    await openUrl(' https://example.com/a ');
    await openUrl('tel:+84123');
    expect(launcher.opened, {
      'https://example.com/a': PreferredLaunchMode.externalApplication,
      'tel:+84123': PreferredLaunchMode.platformDefault,
    });
  });

  test('refuses other schemes and malformed addresses', () async {
    for (final url in ['javascript:alert(1)', 'file:///etc/passwd', 'intent://x', 'otherapp://pay', '/relative', '::bad']) {
      await openUrl(url);
    }
    expect(launcher.opened, isEmpty);
  });

  test('an app can allow its own scheme', () async {
    await openUrl('myapp://pay', allowedSchemes: {'myapp'});
    expect(launcher.opened.keys, ['myapp://pay']);
  });
}
