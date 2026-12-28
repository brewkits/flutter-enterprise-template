import 'package:flutter_base_core/utils/log_util.dart';
import 'package:url_launcher/url_launcher.dart';

/// What [openUrl] opens unless told otherwise. Not `javascript:`, `file:`,
/// `intent:` or another app's scheme: the address often comes from a server
/// or a message.
const Set<String> defaultUrlSchemes = {'https', 'http', 'mailto', 'tel', 'sms'};

/// Opens [url] in the app that handles it. Does nothing, and logs, when it is
/// malformed, its scheme is not in [allowedSchemes], or no app can open it.
Future<void> openUrl(String url, {Set<String> allowedSchemes = defaultUrlSchemes}) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !allowedSchemes.contains(uri.scheme)) {
    Log.w('openUrl: refused an address with the scheme "${uri?.scheme}"');
    return;
  }
  try {
    if (!await canLaunchUrl(uri)) {
      Log.e('openUrl: no app can open a ${uri.scheme} address');
      return;
    }
    await launchUrl(
      uri,
      mode: uri.isScheme('http') || uri.isScheme('https')
          ? LaunchMode.externalApplication
          : LaunchMode.platformDefault,
    );
  } on Exception catch (e, stack) {
    Log.e('openUrl: could not open a ${uri.scheme} address', error: e, stackTrace: stack);
  }
}
