import 'dart:convert';

import 'package:core_utils/deep_link_policy.dart';
import 'package:core_utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// What to tell the user when a queued write is finally delivered, possibly
/// by the background task long after the app was closed.
///
/// Attach it with the request extra `outbox_notice`
/// (`OfflineWriteInterceptor.noticeExtra`). It is stored with the outbox row
/// and shown by [IOutboxNoticeSink] when the worker delivers that row. Put it
/// on the LAST write of a unit of work (rows are delivered in order), so it
/// fires once everything before it went out.
class OutboxNotice {
  const OutboxNotice({required this.title, required this.body, this.deepLink});

  /// Reads a stored notice; `null` for anything malformed.
  static OutboxNotice? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic>) return null;
      final title = j['title'];
      final body = j['body'];
      if (title is! String || body is! String) return null;
      return OutboxNotice(title: title, body: body, deepLink: j['deep_link'] as String?);
    } on Object {
      return null;
    }
  }

  final String title;
  final String body;

  /// In-app location the notification opens, e.g. `/quay/shift/42`. Checked
  /// against [DeepLinkPolicy] when tapped, like any external link.
  final String? deepLink;

  String encode() => jsonEncode(<String, dynamic>{
    'title': title,
    'body': body,
    if (deepLink != null) 'deep_link': deepLink,
  });

  @override
  String toString() => 'OutboxNotice($title, deepLink: $deepLink)';
}

/// Shows an [OutboxNotice]. The worker calls it after delivering a row that
/// carries one; a failure here never fails the delivery.
abstract interface class IOutboxNoticeSink {
  Future<void> show(OutboxNotice notice);
}

/// Logs the notice instead of showing it: the base default when no
/// notification integration is added (`flutter_base_firebase` shows it as a
/// local notification).
@LazySingleton(as: IOutboxNoticeSink)
class LogOutboxNoticeSink implements IOutboxNoticeSink {
  @override
  Future<void> show(OutboxNotice notice) async => Log.i('OutboxNotice: ${notice.title}: ${notice.body}');
}
