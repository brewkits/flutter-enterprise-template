import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';

/// A mixin that adds a semi-transparent loading overlay to any [State],
/// covering the page's own navigator.
///
/// Call [showLoading] when an async operation starts and [hideLoading] when it
/// finishes. The overlay is automatically removed on [dispose] so there is no
/// risk of a dangling overlay if the widget is removed while loading.
///
/// **UX improvement:** The overlay is shown with a 300 ms delay so that fast
/// operations (< 300 ms) never flash a spinner. [hideLoading] cancels the timer
/// instantly, so the overlay is never shown for operations that finish quickly.
///
/// Usage: mixed in automatically via [BasePageState]:
/// ```dart
/// class _MyPageState extends BasePageState<MyPage, MyData, MyCubit> {
///   // showLoading() / hideLoading() are available automatically.
/// }
/// ```
mixin LoadingExtension<T extends StatefulWidget> on State<T> {
  OverlayEntry? _loadingOverlay;
  Timer? _showLoadingTimer;

  static const _kShowDelay = Duration(milliseconds: 300);

  /// Shows a full-screen semi-transparent loading overlay after a 300 ms delay.
  /// Safe to call multiple times — only one overlay is inserted at a time.
  void showLoading() {
    if (_loadingOverlay != null || !mounted) return;
    _showLoadingTimer ??= Timer(_kShowDelay, _insertOverlay);
  }

  void _insertOverlay() {
    if (!mounted || _loadingOverlay != null) return;
    _loadingOverlay = OverlayEntry(builder: (_) => const _LoadingOverlay());
    // The nearest overlay, not the root one: a page inside a nested navigator
    // (a tab, a sheet) blocks only its own area, and the overlay goes away
    // with that navigator instead of covering the whole app.
    Overlay.of(context).insert(_loadingOverlay!);
  }

  /// Removes the loading overlay immediately (even if the delay timer has not
  /// fired yet). Safe to call even if no overlay is showing.
  void hideLoading() {
    _showLoadingTimer?.cancel();
    _showLoadingTimer = null;
    _loadingOverlay?.remove();
    _loadingOverlay = null;
  }

  @override
  void dispose() {
    // Ensure overlay + timer are cleaned up even if hideLoading() was missed.
    _showLoadingTimer?.cancel();
    _showLoadingTimer = null;
    _loadingOverlay?.remove();
    _loadingOverlay = null;
    super.dispose();
  }
}

class _LoadingOverlay extends StatefulWidget {
  const _LoadingOverlay();

  @override
  State<_LoadingOverlay> createState() => _LoadingOverlayState();
}

class _LoadingOverlayState extends State<_LoadingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Screen readers announce the loading state, and BlockSemantics hides
    // the controls underneath, which cannot be tapped while this is shown.
    return BlockSemantics(
      child: Semantics(
        label: languageOrNull?.loading,
        liveRegion: true,
        container: true,
        child: FadeTransition(
          opacity: _opacity,
          child: const ColoredBox(
            color: Color(0x55000000),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
    );
  }
}
