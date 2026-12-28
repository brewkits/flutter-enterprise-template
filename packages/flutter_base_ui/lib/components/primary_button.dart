import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    required this.title,
    required this.onPressed,
    super.key,
    this.radius = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.backgroundColor,
    this.disabledBackgroundColor,
    this.textColor,
    this.disabledTextColor,
    this.enabled = true,
    this.width,
    this.height,
  });
  final String title;
  final VoidCallback? onPressed;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? disabledBackgroundColor;
  final Color? textColor;
  final Color? disabledTextColor;
  final bool enabled;
  final double? width;
  final double? height;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  /// Real [Timer] used for debouncing — unlike [Future.delayed], a [Timer]
  /// can be cancelled in [dispose] so the closure is never called after the
  /// widget is removed from the tree, eliminating GC pressure from dangling
  /// closures on long-lived widget lists.
  Timer? _debounceTimer;

  /// [ButtonStyle] computed once per theme change (in [didChangeDependencies])
  /// or widget-property change (in [didUpdateWidget]).
  ///
  /// Building [WidgetStateProperty] closures on every [build] call is
  /// wasteful when there are many buttons on screen. Caching here means
  /// style objects are only recreated when something meaningful changes.
  late ButtonStyle _style;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _style = _buildStyle();
  }

  @override
  void didUpdateWidget(PrimaryButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final needsRebuild =
        oldWidget.backgroundColor != widget.backgroundColor ||
        oldWidget.disabledBackgroundColor != widget.disabledBackgroundColor ||
        oldWidget.textColor != widget.textColor ||
        oldWidget.disabledTextColor != widget.disabledTextColor ||
        oldWidget.radius != widget.radius ||
        oldWidget.padding != widget.padding;
    if (needsRebuild) _style = _buildStyle();
  }

  ButtonStyle _buildStyle() {
    final theme = context.theme;
    final enabledBg = widget.backgroundColor ?? theme.buttonPrimaryColor;
    final disabledBg =
        widget.disabledBackgroundColor ??
        theme.backgroundDisabledBackgroundColor;
    final enabledFg = widget.textColor ?? AppThemeData.readableOn(enabledBg);
    final disabledFg = widget.disabledTextColor ?? theme.textDisabledTextColor;

    return ButtonStyle(
      padding: WidgetStateProperty.all(widget.padding),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return disabledBg;
        return enabledBg;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return disabledFg;
        return enabledFg;
      }),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
      elevation: WidgetStateProperty.resolveWith<double?>((states) {
        if (states.contains(WidgetState.disabled)) return 0;
        return 2;
      }),
    );
  }

  void _handlePressed() {
    if (!widget.enabled || widget.onPressed == null) return;
    if (_debounceTimer != null) return; // within debounce window — ignore

    widget.onPressed!.call();

    // Block further taps for 300 ms. The timer is cancelled in dispose() if
    // the widget is removed before the window expires, so the closure never
    // runs on a dead widget — no `mounted` check needed here.
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _debounceTimer = null;
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel(); // prevents closure from running after removal
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width ?? double.infinity,
      height: widget.height,
      child: ElevatedButton(
        onPressed: widget.enabled ? _handlePressed : null,
        style: _style,
        child: Semantics(
          button: true,
          label: widget.title,
          enabled: widget.enabled,
          child: Text(widget.title),
        ),
      ),
    );
  }
}
