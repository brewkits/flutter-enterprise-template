import 'package:flutter/material.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_link_policy.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:go_router/go_router.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:url_launcher/url_launcher.dart';

class SDUIActionHandler {
  SDUIActionHandler._();

  static void handle(dynamic action, BuildContext context) {
    if (action == null) return;

    if (action is Map<String, dynamic>) {
      // Server content: a field of another type is ignored, not a crash.
      final type = action['type'];
      final props = action['props'];
      String? text(String key) {
        final value = props is Map ? props[key] : null;
        return value is String ? value : null;
      }

      switch (type) {
        case 'navigate':
          final path = text('path');
          if (path != null && _allowedRoute(path)) GoRouter.of(context).go(path);
        case 'push':
          final path = text('path');
          if (path != null && _allowedRoute(path)) GoRouter.of(context).push(path);
        case 'back':
          if (context.canPop()) context.pop();
        case 'toast':
          final message = text('message');
          if (message != null) Fluttertoast.showToast(msg: message);
        case 'url':
          final url = text('url');
          if (url != null) {
            if (SduiLinkPolicy.allowsUrl(url)) {
              _launchUrl(url);
            } else {
              Log.w('SDUIActionHandler: blocked link from SDUI: $url');
            }
          }
      }
    }
  }

  /// Server-driven routes are checked like incoming deep links.
  static bool _allowedRoute(String path) {
    if (SduiLinkPolicy.allowsRoute(path)) return true;
    Log.w('SDUIActionHandler: blocked route from SDUI: $path');
    return false;
  }

  static Future<void> _launchUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception catch (e) {
      Log.e('SDUIActionHandler: Failed to launch URL $url', error: e);
    }
  }
}
