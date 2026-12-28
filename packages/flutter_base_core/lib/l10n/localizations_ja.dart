// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get settings => '設定';

  @override
  String get language => '言語';

  @override
  String get darkMode => 'ダークモード';

  @override
  String get theme => 'テーマ';

  @override
  String get english => '英語';

  @override
  String get japanese => '日本語';

  @override
  String get vietnamese => 'ベトナム語';

  @override
  String get apiUnknowErrorMessage => '不明なエラーが発生しました。しばらくしてからもう一度お試しください。';

  @override
  String get apiNoNetworkErrorMessage => 'インターネットに接続されていません。ネットワークをご確認ください。';

  @override
  String get apiTimeoutErrorMessage => 'リクエストがタイムアウトしました。もう一度お試しください。';

  @override
  String get apiInternalServerErrorMessage =>
      'サーバー内部エラーが発生しました。サポートにお問い合わせください。';

  @override
  String get internalServerError => 'システムで問題が発生しました。しばらくしてからもう一度お試しください。';

  @override
  String get serviceUnavailable => '現在サービスが混み合っています。しばらくしてからもう一度お試しください。';

  @override
  String get unprocessableEntity => '入力内容の一部を受け付けられませんでした。確認してもう一度お試しください。';

  @override
  String get notFound => 'お探しの内容が見つかりませんでした。';

  @override
  String get forbidden => 'この操作を行う権限がありません。';

  @override
  String get unauthorized => 'うまくいきませんでした。入力内容を確認してもう一度お試しください。';

  @override
  String get badRequest => 'リクエストを完了できませんでした。確認してもう一度お試しください。';

  @override
  String get sessionExpired => 'セッションの有効期限が切れました。再度ログインしてください。';

  @override
  String get networkError => 'インターネットに接続されていません。接続を確認してもう一度お試しください。';

  @override
  String get integrityCheckFailed => 'セキュリティチェックに失敗しました。この端末は安全でない可能性があります。';

  @override
  String get biometricNotSetUp => '生体認証ログインが設定されていません。先にパスワードでログインしてください。';

  @override
  String get biometricLoginLabel => '生体認証でログイン';

  @override
  String get biometricAuthReason => 'ログインするには認証してください';

  @override
  String get dateYear => '年';

  @override
  String get dateMonth => '月';

  @override
  String get dateDay => '日';

  @override
  String get relativeToday => '今日';

  @override
  String get relativeYesterday => '昨日';

  @override
  String get relativeTomorrow => '明日';

  @override
  String get birthDateSuffix => '生';

  @override
  String ageYearsOld(int age) {
    return '$age歳';
  }

  @override
  String get weekdayMonday => '月曜日';

  @override
  String get weekdayTuesday => '火曜日';

  @override
  String get weekdayWednesday => '水曜日';

  @override
  String get weekdayThursday => '木曜日';

  @override
  String get weekdayFriday => '金曜日';

  @override
  String get weekdaySaturday => '土曜日';

  @override
  String get weekdaySunday => '日曜日';

  @override
  String get storagePermissionDenied => 'ストレージへのアクセスが許可されていません。';

  @override
  String get downloadLinkExpired => 'ダウンロードリンクの有効期限が切れました。';

  @override
  String get downloadServerError => 'ダウンロードサーバーでエラーが発生しました。';

  @override
  String get downloadInvalidResponse => 'サーバーからの応答が不正です。';

  @override
  String get downloadEmptyFile => 'ダウンロードしたファイルが空です。';

  @override
  String get downloadTimeout => 'ダウンロードがタイムアウトしました。';

  @override
  String get downloadNetworkError => 'ダウンロード中にネットワークエラーが発生しました。';

  @override
  String get downloadFailed => 'ダウンロードに失敗しました。';

  @override
  String get duplicateError => 'すでに存在します。';

  @override
  String get emailAddress => 'メールアドレス';

  @override
  String get hintEmail => 'name@company.com';

  @override
  String get pleaseInputValidEmail => '有効なメールアドレスを入力してください';

  @override
  String get password => 'パスワード';

  @override
  String get hintPassword => '********';

  @override
  String get requiredPassword => 'パスワードを入力してください';

  @override
  String get login => 'ログイン';

  @override
  String get homePage => 'ホーム';

  @override
  String get homeShortcutsTitle => 'ショートカット';

  @override
  String get logout => 'ログアウト';

  @override
  String get logoutSubtitle => '未送信の変更はこの端末に残り、再度サインインしたときに送信されます。';

  @override
  String get others => 'その他';

  @override
  String get unknown => '不明';

  @override
  String get ok => 'OK';

  @override
  String get noData => 'データがありません';

  @override
  String get retry => '再試行';

  @override
  String get confirm => '確認';

  @override
  String get cancel => 'キャンセル';

  @override
  String get search => '検索';

  @override
  String get delete => '削除';

  @override
  String get copy => 'コピー';

  @override
  String get reset => 'リセット';

  @override
  String get time => '時刻';

  @override
  String get searchViewText => '検索...';

  @override
  String get unarchive_message => 'アーカイブ解除';

  @override
  String get archive_message => 'アーカイブ';

  @override
  String youCanAttachUpToNumFiles(int max) {
    return '添付できるファイルは最大 $max 件です。';
  }

  @override
  String totalSizeAttachExceedMB(int mb) {
    return 'ファイルの合計サイズは ${mb}MB を超えられません。';
  }

  @override
  String get loading => '読み込み中';

  @override
  String get pushNotificationsUnavailable =>
      'プッシュ通知が利用できない可能性があります。必要に応じてアプリを再起動してください。';

  @override
  String get moduleLoadFailed => 'この部分を読み込めませんでした。';

  @override
  String get campaignUnavailable => '現在表示できるキャンペーンはありません。';

  @override
  String get conflict => '他の場所で変更されました。再読み込みしてもう一度お試しください。';

  @override
  String get tooManyRequests => '試行回数が多すぎます。少し待ってからもう一度お試しください。';

  @override
  String get savedWillSync => '保存しました。オンラインに戻ると自動で送信されます。';

  @override
  String get sslPinningFailed => '安全な接続を確立できませんでした。アプリを更新してください。';

  @override
  String get userNotExisted => 'メールアドレスまたはパスワードが正しくありません。';

  @override
  String get invalidParameters => '入力内容を確認してください。';

  @override
  String get emailRequired => 'メールアドレスを入力してください。';

  @override
  String get passwordRequired => 'パスワードを入力してください。';

  @override
  String get biometricLockedOut => '試行回数が多すぎます。パスワードを使うか、しばらくしてからお試しください。';

  @override
  String get biometricEnrollmentChanged =>
      '指紋または顔認証の登録が変更されました。パスワードで再度ログインしてください。';

  @override
  String get biometricFailed => '認証に失敗しました。もう一度お試しください。';

  @override
  String get biometricUnavailable => 'この端末では生体認証が設定されていません。';

  @override
  String get biometricGateLocked => 'このコンテンツを表示するには認証してください';

  @override
  String get biometricGateUnlock => 'ロック解除';

  @override
  String get passwordTooShort => '8文字以上で入力してください。';

  @override
  String get passwordNeedsUppercase => '大文字を1文字以上含めてください。';

  @override
  String get passwordNeedsLowercase => '小文字を1文字以上含めてください。';

  @override
  String get passwordNeedsDigit => '数字を1文字以上含めてください。';

  @override
  String get fieldRequired => 'この項目は必須です。';

  @override
  String get invalidPhone => '有効な電話番号を入力してください。';

  @override
  String get otpRequired => '送信されたコードを入力してください。';

  @override
  String get invalidOtp => 'コードは数字のみです。確認してもう一度お試しください。';

  @override
  String get loginTitle => 'おかえりなさい';

  @override
  String get loginSubtitle => '続けるにはアカウントにサインインしてください。';

  @override
  String homeUnreadNotifications(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '未読の通知 $count 件',
      zero: '未読の通知はありません',
    );
    return '$_temp0';
  }

  @override
  String get homeGreetingSubtitle => '今日試せる機能はこちらです。';

  @override
  String get forceUpdateTitle => 'アップデートが必要です';

  @override
  String get forceUpdateBody => '続行するには新しいバージョンのアプリが必要です。アップデートしてご利用ください。';

  @override
  String get forceUpdateButton => '今すぐアップデート';

  @override
  String get consentTitle => 'アプリの改善にご協力ください';

  @override
  String get consentBody =>
      '許可していただくと、アプリは利用統計とクラッシュレポートを送信します。メッセージ、パスワード、支払い情報が含まれることはありません。設定からいつでも変更できます。';

  @override
  String get consentAnalytics => '利用統計';

  @override
  String get consentAnalyticsDetail => 'どの画面や機能が使われているかを把握し、改善に役立てます。';

  @override
  String get consentCrashReports => 'クラッシュレポート';

  @override
  String get consentCrashReportsDetail => 'アプリが停止したりエラーが出たときの状況を把握し、修正に役立てます。';

  @override
  String get consentDecline => '許可しない';

  @override
  String get consentAllowAll => 'すべて許可';

  @override
  String get consentChooseEach => '項目ごとに選ぶ';

  @override
  String get consentSave => '選択を保存';

  @override
  String get privacySection => 'プライバシー';

  @override
  String get accountSection => 'アカウント';

  @override
  String get deleteAccount => 'アカウントを削除';

  @override
  String get deleteAccountSubtitle => 'アカウントとデータを完全に削除します';

  @override
  String get biometricSetting => '生体認証でログイン';

  @override
  String get biometricSettingSubtitle => '指紋または顔でログインし、アプリを開きます';

  @override
  String get biometricEnableReason => '生体認証ログインを有効にするため、本人確認をしてください';

  @override
  String get deleteAccountConfirmTitle => 'アカウントを削除しますか？';

  @override
  String get deleteAccountConfirmBody =>
      'アカウントと関連データは完全に削除され、この端末からサインアウトします。この操作は元に戻せません。';

  @override
  String get deleteAccountFailed => 'アカウントを削除できませんでした。接続を確認して、もう一度お試しください。';

  @override
  String get accountDeleted => 'アカウントを削除しました。';

  @override
  String get showPassword => 'パスワードを表示';

  @override
  String get hidePassword => 'パスワードを隠す';

  @override
  String get continueAsGuest => 'ログインせずに続ける';

  @override
  String get orSignInWith => 'または';

  @override
  String continueWith(String provider) {
    return '$providerで続ける';
  }

  @override
  String get socialLoginRejected =>
      'ログインできませんでした。もう一度試すか、メールアドレスとパスワードを使用してください。';

  @override
  String get socialAccountExists => 'このメールアドレスのアカウントは既にあります。パスワードでログインしてください。';

  @override
  String get purchaseFailed => '購入を完了できませんでした。';

  @override
  String get storeUnavailable => '現在ストアを利用できません。後でもう一度お試しください。';

  @override
  String get purchasePending => 'お支払いを待っています。支払いが完了すると開始されます。';

  @override
  String get purchaseOfAnotherAccount =>
      'この定期購入は別のアカウントのものです。そのアカウントでログインしてください。';

  @override
  String get purchaseBeingConfirmed => 'お支払いは完了しています。確認中のため、再度支払う必要はありません。';

  @override
  String get nothingToRestore => '復元できる定期購入が見つかりませんでした。';

  @override
  String get subscriptionActive => '定期購入は有効です。';

  @override
  String get paywallTitle => 'プランを選択';

  @override
  String get paywallRenewal => '解約するまで、表示価格で自動更新されます。ストアでいつでも解約できます。';

  @override
  String get paywallSubscribe => '登録する';

  @override
  String get paywallRestore => '購入を復元';

  @override
  String get paywallManage => '定期購入を管理';

  @override
  String get paywallTerms => '利用規約';

  @override
  String get paywallPrivacy => 'プライバシーポリシー';

  @override
  String subscriptionRenewsOn(String date) {
    return '$dateに更新';
  }

  @override
  String subscriptionEndsOn(String date) {
    return '$dateに終了';
  }

  @override
  String pricePerDays(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price/$count日',
      one: '$price/日',
    );
    return '$_temp0';
  }

  @override
  String pricePerWeeks(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price/$count週',
      one: '$price/週',
    );
    return '$_temp0';
  }

  @override
  String pricePerMonths(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price/$countか月',
      one: '$price/月',
    );
    return '$_temp0';
  }

  @override
  String pricePerYears(int count, String price) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$price/$count年',
      one: '$price/年',
    );
    return '$_temp0';
  }

  @override
  String get deleteAccountKeepsSubscription =>
      '定期購入があります。アカウントを削除しても解約されません。先にストアで解約しないと、請求が続きます。';
}
