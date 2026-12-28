// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'cockpit_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class CockpitLocalizationsJa extends CockpitLocalizations {
  CockpitLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get title => '障害コックピット';

  @override
  String get open => '障害コックピットを開く';

  @override
  String get close => '閉じる';

  @override
  String get devOnly => '本番以外のビルドのみ、モックサーバー相手に動きます。';

  @override
  String get presets => '何かを壊す';

  @override
  String get resetAll => 'すべての障害をオフ';

  @override
  String get active => 'オン中';

  @override
  String get noFaults => 'オンの障害はありません';

  @override
  String get outbox => 'Outboxキュー';

  @override
  String get outboxEmpty => '空です：すべて送信済み';

  @override
  String get server => 'サーバー';

  @override
  String get unreachable => 'モックサーバーに接続できません。コックピットには tools/mock_server が必要です。';

  @override
  String get money => 'お金の保存';

  @override
  String get moneyOk => '合計は変わっていません：お金は生まれも消えもしていません。';

  @override
  String get moneyBroken => '合計が変わりました！';

  @override
  String get failed => 'モックサーバーが受け付けませんでした。';

  @override
  String get presetLostResponse => 'サーバーが確定した後に応答を失う';

  @override
  String get presetDropStream => 'キッチンの注文ストリームを切る';

  @override
  String get presetServerErrors => 'サーバーが3回 503 を返す';

  @override
  String get presetSlow => 'サーバーを2秒遅くする';

  @override
  String get presetClockSkew => 'サーバーの時計を10分ずらす';

  @override
  String get presetCorruptOta => 'OTA バナーを壊す（チェックサム不一致）';

  @override
  String get presetExpireTokens => 'すべてのトークンを期限切れにする';

  @override
  String get presetRevokeSessions => 'すべてのセッションを失効させる';

  @override
  String get presetForceUpdate => 'このアプリのバージョンのサポートを終了（強制アップデート）';

  @override
  String retriesCount(int n) {
    return '再試行 $n 回';
  }

  @override
  String appliedWhat(String what) {
    return 'オンにしました：$what';
  }

  @override
  String get statRequests => 'リクエスト';

  @override
  String get statIdempotentReplays => '冪等リプレイ';

  @override
  String get statChaosFailures => 'カオスによる失敗';

  @override
  String get statDroppedAfterCommit => '確定後に切られた応答';

  @override
  String get statStreamEventsReplayed => '再接続時に再送されたイベント';

  @override
  String get statOpenStreams => '開いている SSE ストリーム';

  @override
  String get statTxnCount => '取引';

  @override
  String get statRefreshCalls => 'トークン更新';

  @override
  String get statAnalyticsEvents => 'サーバーが受け取った分析イベント';
}
