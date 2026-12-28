// common_widget/button/app_buttons.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';

// =============================================================================
// TEXT + ICON BUTTON CONVENIENCE WIDGETS
// =============================================================================

/// A convenience widget for a [BaseButton] with [AppButtonStyle.primary].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default to prevent spam taps.
/// Set [enableThrottle] to false if you need to disable it.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.text,
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.width,
    this.height = BaseButton.kDefaultButtonHeight,
    this.widthBehavior = ButtonWidthBehavior.full,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
  });
  final String text;
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double? width;
  final double height;
  final ButtonWidthBehavior widthBehavior;
  final bool enableThrottle;
  final Duration throttleDuration;

  @override
  Widget build(BuildContext context) {
    return BaseButton(
      text: text,
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      width: width,
      height: height,
      widthBehavior: widthBehavior,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
    );
  }
}

/// A convenience widget for a [BaseButton] with [AppButtonStyle.secondary].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.text,
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.width,
    this.height = BaseButton.kDefaultButtonHeight,
    this.widthBehavior = ButtonWidthBehavior.full,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
  });
  final String text;
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double? width;
  final double height;
  final ButtonWidthBehavior widthBehavior;
  final bool enableThrottle;
  final Duration throttleDuration;

  @override
  Widget build(BuildContext context) {
    return BaseButton(
      text: text,
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      width: width,
      height: height,
      widthBehavior: widthBehavior,
      buttonStyle: AppButtonStyle.secondary,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
    );
  }
}

/// A convenience widget for a [BaseButton] with [AppButtonStyle.destructive].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class DestructiveButton extends StatelessWidget {
  const DestructiveButton({
    required this.text,
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.width,
    this.height = BaseButton.kDefaultButtonHeight,
    this.widthBehavior = ButtonWidthBehavior.full,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
  });
  final String text;
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double? width;
  final double height;
  final ButtonWidthBehavior widthBehavior;
  final bool enableThrottle;
  final Duration throttleDuration;

  @override
  Widget build(BuildContext context) {
    return BaseButton(
      text: text,
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      width: width,
      height: height,
      widthBehavior: widthBehavior,
      buttonStyle: AppButtonStyle.destructive,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
    );
  }
}

/// A convenience widget for a [BaseButton] with [AppButtonStyle.outline].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class OutlineButton extends StatelessWidget {
  const OutlineButton({
    required this.text,
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.width,
    this.height = BaseButton.kDefaultButtonHeight,
    this.widthBehavior = ButtonWidthBehavior.full,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
  });
  final String text;
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double? width;
  final double height;
  final ButtonWidthBehavior widthBehavior;
  final bool enableThrottle;
  final Duration throttleDuration;

  @override
  Widget build(BuildContext context) {
    return BaseButton(
      text: text,
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      width: width,
      height: height,
      widthBehavior: widthBehavior,
      buttonStyle: AppButtonStyle.outline,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
    );
  }
}

/// A convenience widget for a [BaseButton] with [AppButtonStyle.ghost].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class GhostButton extends StatelessWidget {
  const GhostButton({
    required this.text,
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.width,
    this.height = BaseButton.kDefaultButtonHeight,
    this.widthBehavior = ButtonWidthBehavior.full,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
  });
  final String text;
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double? width;
  final double height;
  final ButtonWidthBehavior widthBehavior;
  final bool enableThrottle;
  final Duration throttleDuration;

  @override
  Widget build(BuildContext context) {
    return BaseButton(
      text: text,
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      width: width,
      height: height,
      widthBehavior: widthBehavior,
      buttonStyle: AppButtonStyle.ghost,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
    );
  }
}

// =============================================================================
// ICON-ONLY BUTTON CONVENIENCE WIDGETS
// =============================================================================

/// A convenience widget for an icon-only [BaseButton] with [AppButtonStyle.primary].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class PrimaryIconButton extends StatelessWidget {
  const PrimaryIconButton({
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.size = BaseButton.kDefaultButtonHeight,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
    this.semanticLabel,
  });
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double size;
  final bool enableThrottle;
  final Duration throttleDuration;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return BaseButton.iconOnly(
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      size: size,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
      semanticLabel: semanticLabel,
    );
  }
}

/// A convenience widget for an icon-only [BaseButton] with [AppButtonStyle.secondary].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class SecondaryIconButton extends StatelessWidget {
  const SecondaryIconButton({
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.size = BaseButton.kDefaultButtonHeight,
    this.iconSize = const Size(22, 22),
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
    this.semanticLabel,
  });
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double size;
  final Size iconSize;
  final bool enableThrottle;
  final Duration throttleDuration;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return BaseButton.iconOnly(
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      size: size,
      iconSize: iconSize,
      buttonStyle: AppButtonStyle.secondary,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
      semanticLabel: semanticLabel,
    );
  }
}

/// A convenience widget for an icon-only [BaseButton] with [AppButtonStyle.destructive].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class DestructiveIconButton extends StatelessWidget {
  const DestructiveIconButton({
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.size = BaseButton.kDefaultButtonHeight,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
    this.semanticLabel,
  });
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;

  final bool isDisabled;
  final bool isLoading;
  final double size;
  final bool enableThrottle;
  final Duration throttleDuration;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return BaseButton.iconOnly(
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      size: size,
      buttonStyle: AppButtonStyle.destructive,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
      semanticLabel: semanticLabel,
    );
  }
}

/// A convenience widget for an icon-only [BaseButton] with [AppButtonStyle.ghost].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class GhostIconButton extends StatelessWidget {
  const GhostIconButton({
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.size = BaseButton.kDefaultButtonHeight,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
    this.semanticLabel,
  });
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double size;
  final bool enableThrottle;
  final Duration throttleDuration;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return BaseButton.iconOnly(
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      size: size,
      buttonStyle: AppButtonStyle.ghost,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
      semanticLabel: semanticLabel,
    );
  }
}

/// A convenience widget for an icon-only [BaseButton] with [AppButtonStyle.outline].
///
/// Supports both [icon] (IconData) and [iconPath] (String path to SVG).
///
/// Throttle is enabled by default. Set [enableThrottle] to false to disable it.
class OutlineIconButton extends StatelessWidget {
  const OutlineIconButton({
    super.key,
    this.icon,
    this.iconPath,
    this.onPressed,
    this.isDisabled = false,
    this.isLoading = false,
    this.size = BaseButton.kDefaultButtonHeight,
    this.enableThrottle = true,
    this.throttleDuration = const Duration(milliseconds: 500),
    this.semanticLabel,
  });
  final IconData? icon;
  final String? iconPath;
  final VoidCallback? onPressed;
  final bool isDisabled;
  final bool isLoading;
  final double size;
  final bool enableThrottle;
  final Duration throttleDuration;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return BaseButton.iconOnly(
      icon: icon,
      iconPath: iconPath,
      onPressed: onPressed,
      isDisabled: isDisabled,
      isLoading: isLoading,
      size: size,
      buttonStyle: AppButtonStyle.outline,
      enableThrottle: enableThrottle,
      throttleDuration: throttleDuration,
      semanticLabel: semanticLabel,
    );
  }
}
