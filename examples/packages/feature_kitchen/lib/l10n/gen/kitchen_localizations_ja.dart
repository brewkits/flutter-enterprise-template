// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'kitchen_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class KitchenLocalizationsJa extends KitchenLocalizations {
  KitchenLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get title => 'キッチン';

  @override
  String get live => 'ライブ';

  @override
  String get connecting => '接続中';

  @override
  String get reconnecting => '接続が切れました、再接続しています';

  @override
  String get failed => 'サーバーが注文ストリームを拒否しました';

  @override
  String get paused => '一時停止';

  @override
  String get retry => '再試行';

  @override
  String get loadFailed => '注文を読み込めませんでした。オンラインになるとボードが再読み込みします。';

  @override
  String get empty => '注文はありません';

  @override
  String get paid => '支払い済み';

  @override
  String get unpaid => '未払い';

  @override
  String get sendingNow => '送信中';

  @override
  String get moveRefused => '別の端末が先にこの注文を移動しました。ボードを更新しました。';

  @override
  String get moveFailed => '注文を移動できませんでした。もう一度お試しください。';

  @override
  String get columnAccepted => '新規';

  @override
  String get columnPreparing => '調理中';

  @override
  String get columnReady => '完成、受け取り待ち';

  @override
  String get columnCollected => '受け渡し済み';

  @override
  String get actionAccepted => '調理開始';

  @override
  String get actionPreparing => '完成';

  @override
  String get actionReady => 'お客様に渡した';

  @override
  String waitingCount(int n) {
    return '送信待ちの操作 $n 件';
  }

  @override
  String stallLetter(String letter) {
    return '売り場 $letter';
  }
}
