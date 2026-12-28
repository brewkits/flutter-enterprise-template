import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';

// ── SSL Pinning Error Screen ────────────────────────────────────────────────

/// Shown when SSL certificate pinning fails in production.
/// Instructs the user to update the app rather than showing a generic crash.
class SslPinningErrorApp extends StatelessWidget {
  const SslPinningErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = FallbackStrings.current();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.security_update_warning,
                  color: Colors.orangeAccent,
                  size: 64,
                ),
                const SizedBox(height: 24),
                Text(
                  s.updateTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  s.updateBody,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Environment Configuration Error Screen ──────────────────────────────────

/// Shown when [EnvironmentValidator.validate] fails at startup.
/// Prevents the app from running in a misconfigured state.
class EnvErrorApp extends StatelessWidget {
  const EnvErrorApp({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.redAccent,
                  size: 64,
                ),
                const SizedBox(height: 24),
                const Text(
                  'Configuration Error',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when start-up fails (dependency setup, a database that cannot be
/// opened, the router). Without it the native splash stays up forever and
/// the user has no way forward. [onRetry] restarts the app in place.
///
/// Built outside the app's theme and localizations, which may be what
/// failed, so its few strings follow the device language here.
class BootstrapErrorApp extends StatelessWidget {
  const BootstrapErrorApp({required this.onRetry, super.key});

  final VoidCallback onRetry;

  static const _strings = {
    'en': ('The app could not start', 'Check your connection and try again.', 'Try again'),
    'vi': ('Không khởi động được ứng dụng', 'Kiểm tra kết nối rồi thử lại.', 'Thử lại'),
    'ja': ('アプリを起動できませんでした', '接続を確認して、もう一度お試しください。', '再試行'),
  };

  @override
  Widget build(BuildContext context) {
    final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final (title, body, retry) = _strings[code] ?? _strings['en']!;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 56),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(body, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: onRetry, child: Text(retry)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Crash Feedback Screen ────────────────────────────────────────────────────

/// Shown by [ErrorWidget.builder] instead of the red-screen-of-death.
///
/// Lets the user optionally describe what they were doing before the crash,
/// then hands it to the crash-reporting integrations
/// (`FlutterBaseIntegration.recordUserFeedback`) the user allows.
class CrashFeedbackScreen extends StatefulWidget {
  const CrashFeedbackScreen({required this.details, super.key});

  final FlutterErrorDetails details;

  @override
  State<CrashFeedbackScreen> createState() => _CrashFeedbackScreenState();
}

class _CrashFeedbackScreenState extends State<CrashFeedbackScreen> {
  final _controller = TextEditingController();
  bool _submitted = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Holds the screen when there is no Overlay above it (see [build]).
  late final OverlayEntry _overlayEntry = OverlayEntry(builder: _buildScreen);

  Future<void> _submit() async {
    final comments = _controller.text.trim();
    if (comments.isNotEmpty) {
      await sendUserFeedbackToIntegrations(comments);
    }
    _finish();
  }

  void _finish() {
    if (!mounted) return;
    setState(() => _submitted = true);
    // An OverlayEntry is not rebuilt with its parent.
    if (_overlayEntry.mounted) _overlayEntry.markNeedsBuild();
  }

  /// Below this size the error replaced a small widget (a list item, a
  /// button): a short notice fits there, the feedback form does not.
  static const _formMinSize = Size(240, 320);

  @override
  Widget build(BuildContext context) {
    // As ErrorWidget.builder this replaces whichever widget failed to build,
    // anywhere in the tree: above MaterialApp there is no MediaQuery, no
    // Localizations, no text direction and no Overlay, and the TextField
    // below needs all of them. Without them the error screen threw an error
    // of its own.
    var screen = Overlay.maybeOf(context) == null
        ? Overlay(initialEntries: [_overlayEntry])
        : Builder(builder: _buildScreen);
    if (Localizations.of<MaterialLocalizations>(context, MaterialLocalizations) == null) {
      screen = Localizations(
        locale: const Locale('en'),
        delegates: const [
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: screen,
      );
    }
    if (Directionality.maybeOf(context) == null) {
      screen = Directionality(textDirection: TextDirection.ltr, child: screen);
    }
    if (MediaQuery.maybeOf(context) == null) {
      screen = MediaQuery.fromView(view: View.of(context), child: screen);
    }
    return screen;
  }

  Widget _buildScreen(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < _formMinSize.width ||
            constraints.maxHeight < _formMinSize.height;
        return Material(
          color: const Color(0xFF1A1A2E),
          child: compact
              ? _buildCompact()
              : SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: _submitted ? _buildThanks() : _buildForm(),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildCompact() {
    final s = FallbackStrings.current();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Color(0xFFE94560), size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                s.crashTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm() {
    final s = FallbackStrings.current();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.bug_report_outlined,
          color: Color(0xFFE94560),
          size: 48,
        ),
        const SizedBox(height: 16),
        Text(
          s.crashTitle,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.crashBody,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _controller,
          maxLines: 4,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: s.crashHint,
            hintStyle: const TextStyle(color: Colors.white70),
            filled: true,
            fillColor: const Color(0xFF16213E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _submit,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC32840),
              foregroundColor: Colors.white,
            ),
            child: Text(s.send),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: _finish,
            child: Text(s.skip, style: const TextStyle(color: Colors.white70)),
          ),
        ),
      ],
    );
  }

  Widget _buildThanks() {
    final s = FallbackStrings.current();
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.check_circle_outline,
          color: Color(0xFF4CAF50),
          size: 64,
        ),
        const SizedBox(height: 16),
        Text(
          s.thanksTitle,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.thanksBody,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
      ],
    );
  }
}

// ── Strings ─────────────────────────────────────────────────────────────────

/// Text for the screens above. They can appear before the app's
/// localizations are loaded (or because loading them failed), so they carry
/// their own small table in the base app's three languages, picked from the
/// language the user chose in the app when it is known, else the device's.
enum FallbackStrings {
  en(
    updateTitle: 'Update required',
    updateBody:
        'A security update is required to continue. '
        'Please update the app to the latest version.',
    crashTitle: 'Something went wrong',
    crashBody:
        'Our team has been notified. Describe what happened to help us fix '
        'it faster.',
    crashHint: 'What were you doing when this happened?',
    send: 'Send report',
    skip: 'Skip',
    thanksTitle: 'Thank you!',
    thanksBody:
        'Your feedback helps us improve. Please restart the app to continue.',
  ),
  vi(
    updateTitle: 'Cần cập nhật',
    updateBody:
        'Cần một bản cập nhật bảo mật để tiếp tục. '
        'Vui lòng cập nhật ứng dụng lên phiên bản mới nhất.',
    crashTitle: 'Đã có lỗi xảy ra',
    crashBody:
        'Chúng tôi đã nhận được báo lỗi. Bạn kể lại chuyện gì đã xảy ra để '
        'chúng tôi sửa nhanh hơn nhé.',
    crashHint: 'Lúc đó bạn đang làm gì?',
    send: 'Gửi báo cáo',
    skip: 'Bỏ qua',
    thanksTitle: 'Cảm ơn bạn!',
    thanksBody:
        'Góp ý của bạn giúp chúng tôi làm tốt hơn. '
        'Vui lòng mở lại ứng dụng để tiếp tục.',
  ),
  ja(
    updateTitle: 'アップデートが必要です',
    updateBody: '続行するにはセキュリティアップデートが必要です。アプリを最新バージョンに更新してください。',
    crashTitle: '問題が発生しました',
    crashBody: '開発チームに通知しました。何が起きたかを教えていただくと、より早く修正できます。',
    crashHint: 'そのとき何をしていましたか？',
    send: 'レポートを送信',
    skip: 'スキップ',
    thanksTitle: 'ありがとうございます',
    thanksBody: 'いただいたご意見は改善に役立てます。アプリを再起動してください。',
  );

  const FallbackStrings({
    required this.updateTitle,
    required this.updateBody,
    required this.crashTitle,
    required this.crashBody,
    required this.crashHint,
    required this.send,
    required this.skip,
    required this.thanksTitle,
    required this.thanksBody,
  });

  final String updateTitle;
  final String updateBody;
  final String crashTitle;
  final String crashBody;
  final String crashHint;
  final String send;
  final String skip;
  final String thanksTitle;
  final String thanksBody;

  static FallbackStrings current() => forLanguage(
    languageOrNull?.localeName ??
        PlatformDispatcher.instance.locale.languageCode,
  );

  static FallbackStrings forLanguage(String code) =>
      switch (code.split(RegExp('[-_]')).first) {
        'vi' => vi,
        'ja' => ja,
        _ => en,
      };
}
