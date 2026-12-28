// common_widget/app_bar/base_app_bar.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// A pure base AppBar widget that accepts only Widget parameters.
///
/// This is the foundation for all app bar styles.
/// Do not use this directly - use the factory constructors in app_app_bars.dart instead.
class BaseAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Internal constructor for [BaseAppBar].
  /// Use factory constructors in app_app_bars.dart instead.
  const BaseAppBar({
    required Widget? leading,
    required Widget? title,
    required List<Widget>? actions,
    required bool centerTitle,
    required Color? backgroundColor,
    required Color? foregroundColor,
    required double elevation,
    required Size preferredSize,
    super.key,
    double? titleSpacing,
    this.flexibleSpace, // Added
    double? scrolledUnderElevation = 0,
  }) : _leading = leading,
       _title = title,
       _actions = actions,
       _centerTitle = centerTitle,
       _backgroundColor = backgroundColor,
       _foregroundColor = foregroundColor,
       _elevation = elevation,
       _titleSpacing = titleSpacing,
       _preferredSize = preferredSize,
       _scrolledUnderElevation = scrolledUnderElevation;
  // --- Internal properties populated by factories ---
  final Widget? _leading;
  final Widget? _title;
  final List<Widget>? _actions;
  final bool _centerTitle;
  final Color? _backgroundColor;
  final Color? _foregroundColor;
  final double _elevation;
  final double? _titleSpacing;
  final double? _scrolledUnderElevation;

  // Added flexibleSpace for Style 2 layout
  final Widget? flexibleSpace;

  /// The height required by this specific AppBar style.
  final Size _preferredSize;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return AppBar(
      leading: _leading,
      title: _title,
      actions: _actions,
      centerTitle: _centerTitle,
      backgroundColor:
          _backgroundColor ?? context.theme.backgroundPrimaryBackgroundColor,
      foregroundColor: _foregroundColor ?? theme.textPrimaryTextColor,
      elevation: _elevation,
      titleSpacing: _titleSpacing,
      scrolledUnderElevation: _scrolledUnderElevation,
      automaticallyImplyLeading: false,
      flexibleSpace: flexibleSpace, // Pass flexibleSpace if available
    );
  }

  @override
  Size get preferredSize => _preferredSize;
}
