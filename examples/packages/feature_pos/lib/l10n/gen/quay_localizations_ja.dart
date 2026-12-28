// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'quay_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class QuayLocalizationsJa extends QuayLocalizations {
  QuayLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Quầy（ポップアップPOS）';

  @override
  String get fakeMoney => 'モックサーバーの架空のお金です';

  @override
  String get openShiftTitle => 'シフトを開始';

  @override
  String get openShiftHint => '今日立つ売り場を選んでください。どの売り場も同じ在庫から売ります。';

  @override
  String get openShift => 'シフト開始';

  @override
  String get closeShift => 'シフト締め';

  @override
  String get sellTitle => '販売';

  @override
  String get online => 'オンライン';

  @override
  String get offline => 'オフライン、販売は続けられます';

  @override
  String get syncNow => '今すぐ送信';

  @override
  String get menuStale => '端末に保存したメニューを使っています';

  @override
  String get emptyMenu => 'メニューがまだありません。オンラインのときに下に引いて読み込んでください。';

  @override
  String get cartEmpty => '商品をタップして注文に追加';

  @override
  String get clearCart => 'クリア';

  @override
  String get currentOrder => '現在の注文';

  @override
  String get total => '合計';

  @override
  String get soldOutBadge => '売り切れ';

  @override
  String get addOne => '1つ追加';

  @override
  String get removeOne => '1つ減らす';

  @override
  String get payTitle => '支払いを受ける';

  @override
  String get payHint => 'お客様がウォレットで読み取ります。これはデモ用アカウントの架空のコードです。';

  @override
  String get customerScanned => 'お客様が読み取りました';

  @override
  String get paying => '販売を記録しています…';

  @override
  String get ordersTitle => 'このシフトの注文';

  @override
  String get noOrders => 'このシフトの注文はまだありません';

  @override
  String get newSale => '新しい販売';

  @override
  String get viewOrders => '注文';

  @override
  String get closeShiftTitle => 'シフトを締めますか？';

  @override
  String get cancel => 'キャンセル';

  @override
  String get switchCashier => 'レジ担当を交代';

  @override
  String get switchCashierBody =>
      'サインアウトします。開いているシフトと未送信の販売はこの端末にあなたの分として残り、再びサインインしたときに送信されます。次の担当者には見えません。';

  @override
  String get noticeBody => 'タップしてシフトレポートを開き、金額を照合します。';

  @override
  String get reportTitle => 'シフトレポート';

  @override
  String get reportLocked => 'シフトの売上はレジ担当者だけが見られます。';

  @override
  String get reportUnlockReason => 'シフトの売上を見るため本人確認してください';

  @override
  String get serverCheck => 'サーバーとの照合';

  @override
  String get serverWaiting => 'まだすべて送信されていません。送信が終わると照合します。';

  @override
  String get serverUnavailable => 'サーバーに接続できませんでした。';

  @override
  String get retry => '再試行';

  @override
  String get shiftOpen => 'シフトはまだ開いています';

  @override
  String stallNamed(String name) {
    return '売り場 $name';
  }

  @override
  String pendingWritesCount(int n) {
    return '送信待ち $n 件';
  }

  @override
  String get stockNone => '売り切れ';

  @override
  String stockCount(int n) {
    return '残り $n';
  }

  @override
  String chargeAmount(String amount) {
    return '$amount を請求';
  }

  @override
  String itemCountOf(int n) {
    return '$n 品';
  }

  @override
  String shiftTotalOf(String amount) {
    return '受領 $amount';
  }

  @override
  String closeShiftBodyWaiting(int n) {
    return '$n 件がまだ送信待ちです。アプリを閉じていても自動で送信され、終わるとお知らせします。';
  }

  @override
  String get closeShiftBodyDone => 'シフトレポートを照合のためサーバーに送ります。';

  @override
  String noticeTitleAt(String stall) {
    return '$stall のシフトを送信しました';
  }

  @override
  String reportOrdersOf(int n) {
    return '$n 件の注文';
  }

  @override
  String reportPaidOf(int n) {
    return '$n 件 支払い済み';
  }

  @override
  String reportSoldOutOf(int n) {
    return '$n 件 売り切れ、請求なし';
  }

  @override
  String reportFailedOf(int n) {
    return '$n 件 失敗';
  }

  @override
  String reportQueuedOf(int n) {
    return '$n 件 送信待ち';
  }

  @override
  String serverMatchesOf(String amount, int paid) {
    return '一致：サーバーには支払い済みの注文が $paid 件、合計 $amount あります。';
  }

  @override
  String serverDiffersOf(String local, String server) {
    return '不一致：この端末は $local、サーバーは $server です。';
  }

  @override
  String get statusQueued => '送信待ち';

  @override
  String get statusPaid => '支払い済み';

  @override
  String get statusSoldOut => '売り切れ、請求なし';

  @override
  String get statusFailed => '失敗';

  @override
  String get statusDetailQueued =>
      'この端末に保存しました。ネットワークが応答すると自動で、ちょうど1回送信されます。今すぐ送るには「今すぐ送信」をタップ。';

  @override
  String get statusDetailPaid => 'お客様は支払い済み、キッチンが受け取りました。';

  @override
  String get statusDetailSoldOut =>
      '別の売り場が最後の1つを売りました。支払いは送信前に取り消されたため、お客様に請求はありません。';

  @override
  String get statusDetailFailed => '下の理由をご覧ください。';

  @override
  String get shiftNotFound =>
      'このシフトはあなたのアカウントのものではありません。販売したレジ担当者のアカウントでサインインしてください。';
}
