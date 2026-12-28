import 'package:flutter/material.dart';
import 'package:flutter_base_core/constants/enum/toast_type.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';
import 'package:toastification/toastification.dart';

/// Predefined duration constants for toast notifications.
///
/// Provides consistent timing options across the application for toast displays.
/// All durations are optimized for user experience and readability.
///
/// ## Available Durations
/// - [short]: 2 seconds - Ideal for simple confirmations and brief messages
/// - [medium]: 3 seconds - Good for informational messages that need more reading time
/// - [long]: 5 seconds - Best for error messages or important notifications
///
/// ## Usage
/// ```dart
/// Toast.show(
///   context: context,
///   message: "Quick confirmation",
///   type: ToastType.success,
///   duration: ToastDuration.short, // 2 seconds
/// );
///
/// Toast.show(
///   context: context,
///   message: "Important error message that needs attention",
///   type: ToastType.error,
///   duration: ToastDuration.long, // 5 seconds
/// );
/// ```
class ToastDuration {
  /// Short duration of 2 seconds.
  ///
  /// Recommended for:
  /// - Simple success confirmations
  /// - Brief status updates
  /// - Quick feedback messages
  static const Duration short = Duration(seconds: 2);

  /// Medium duration of 3 seconds.
  ///
  /// Recommended for:
  /// - Informational messages
  /// - Standard notifications
  /// - Messages requiring moderate reading time
  static const Duration medium = Duration(seconds: 3);

  /// Long duration of 5 seconds.
  ///
  /// Recommended for:
  /// - Error messages
  /// - Important warnings
  /// - Messages with detailed information
  static const Duration long = Duration(seconds: 5);
}

/// A customizable toast notification widget that displays temporary messages
/// with appropriate icons and styling.
///
/// The `Toast` class provides both static methods for quick toast display and
/// can be used as a regular widget for more complex layouts. It automatically
/// handles theming, animations, and positioning.
///
/// ## Key Features
/// - **Type-based icons**: Each toast type displays a corresponding icon
/// - **Theme integration**: Automatically uses app theme colors
/// - **Touch interaction**: Optional tap callback for user interaction
/// - **Smooth animations**: Fade in/out transitions
/// - **Consistent positioning**: Always appears at bottom-center
/// - **Auto-dismiss**: Automatically hides after specified duration
///
/// ## Constructor Parameters
/// - [message]: The text to display in the toast (required)
/// - [type]: The type of toast which determines the icon (required)
/// - [duration]: How long the toast should be visible (defaults to ToastDuration.short)
/// - [onPressed]: Optional callback when the toast is tapped
class Toast extends StatelessWidget {
  /// Creates a new Toast widget.
  ///
  /// ## Parameters
  /// - [message]: The text to display (required)
  /// - [type]: The toast type for icon selection (required)
  /// - [duration]: Display duration (optional, defaults to short)
  /// - [onPressed]: Tap callback (optional)
  ///
  /// ## Example
  /// ```dart
  /// Toast(
  ///   message: "File saved successfully",
  ///   type: ToastType.success,
  ///   duration: ToastDuration.medium,
  ///   onPressed: () => print('Toast was tapped'),
  /// )
  /// ```
  const Toast({
    required this.message,
    required this.type,
    super.key,
    this.duration = ToastDuration.short,
    this.onPressed,
  });

  /// The message text to display in the toast.
  final String message;

  /// The type of toast, which determines the icon and semantic meaning.
  final ToastType type;

  /// How long the toast should remain visible.
  /// Defaults to [ToastDuration.short] (2 seconds).
  final Duration duration;

  /// Optional callback function that executes when the toast is tapped.
  /// If null, the toast is not interactive.
  final VoidCallback? onPressed;

  /// Displays a toast notification with the specified parameters.
  ///
  /// This is the **recommended method** for showing toast notifications as it
  /// provides a clean, consistent API and handles all the underlying complexity.
  ///
  /// ## Parameters
  /// - [context]: The BuildContext for theme and overlay access (required)
  /// - [message]: The text to display in the toast (required)
  /// - [type]: The toast type determining icon and semantic meaning (required)
  /// - [duration]: How long to display the toast (optional, defaults to short)
  /// - [onPressed]: Callback when toast is tapped (optional)
  ///
  /// ## Features
  /// - Positions toast at bottom-center of screen
  /// - Applies fade in/out animations
  /// - Uses app theme colors automatically
  /// - Prevents dismissal by swipe gestures
  /// - Auto-dismisses after specified duration
  ///
  /// ## Examples
  ///
  /// ### Basic Success Toast
  /// ```dart
  /// Toast.show(
  ///   context: context,
  ///   message: "Changes saved successfully!",
  ///   type: ToastType.success,
  /// );
  /// ```
  ///
  /// ### Error Toast with Custom Duration
  /// ```dart
  /// Toast.show(
  ///   context: context,
  ///   message: "Network connection failed. Please try again.",
  ///   type: ToastType.error,
  ///   duration: ToastDuration.long,
  /// );
  /// ```
  ///
  /// ### Interactive Toast
  /// ```dart
  /// Toast.show(
  ///   context: context,
  ///   message: "New update available",
  ///   type: ToastType.info,
  ///   duration: ToastDuration.medium,
  ///   onPressed: () {
  ///     // Navigate to update screen
  ///     Navigator.pushNamed(context, '/update');
  ///   },
  /// );
  /// ```
  ///
  /// ### Warning Toast
  /// ```dart
  /// Toast.show(
  ///   context: context,
  ///   message: "Battery level is low",
  ///   type: ToastType.warning,
  ///   duration: ToastDuration.medium,
  /// );
  /// ```
  static void show({
    required BuildContext context,
    required String message,
    required ToastType type,
    Duration duration = ToastDuration.short,
    VoidCallback? onPressed,
  }) {
    toastification.showCustom(
      context: context,
      autoCloseDuration: duration,
      alignment: Alignment.bottomCenter,
      animationBuilder: (context, animation, alignment, child) {
        return FadeTransition(opacity: animation, child: child);
      },
      builder: (context, holder) {
        return _buildToast(onPressed, context, type, message);
      },
    );
  }

  /// Internal method that builds the toast widget with consistent styling.
  ///
  /// Creates a `GestureDetector` wrapped container with:
  /// - Rounded corners (8px border radius)
  /// - Drop shadow effect
  /// - Theme-based background color
  /// - Icon and text layout
  /// - Optional tap interaction
  ///
  /// ## Parameters
  /// - [onPressed]: Optional tap callback
  /// - [context]: BuildContext for theme access
  /// - [type]: Toast type for icon selection
  /// - [message]: Text to display
  ///
  /// ## Styling Details
  /// - **Padding**: 12px all around
  /// - **Background**: Uses `context.theme.primarySurfaceColor`
  /// - **Text Color**: Uses `context.theme.primaryTextColor`
  /// - **Font Size**: 16px with letter spacing 0.32
  /// - **Icon Size**: 24x24 pixels
  /// - **Shadow**: Subtle drop shadow with 6px blur
  ///
  /// This method is marked as private and is used internally by both
  /// [show] and [showToast] methods to ensure consistent appearance.
  static GestureDetector _buildToast(
    VoidCallback? onPressed,
    BuildContext context,
    ToastType type,
    String message,
  ) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          color: context.theme.backgroundPrimarySurfaceColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          shadows: [
            BoxShadow(
              color: context.theme.shadowBaseColor,
              blurRadius: 6,
              offset: const Offset(2, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: () {
                switch (type) {
                  case ToastType.success:
                    return ImageLoader.fromSvg(AppIcons.success);
                  case ToastType.error:
                    return ImageLoader.fromSvg(AppIcons.error);
                  case ToastType.info:
                    return ImageLoader.fromSvg(AppIcons.info);
                  case ToastType.warning:
                    return ImageLoader.fromSvg(AppIcons.warning);
                }
              }(),
            ),
            Flexible(
              child: Text(
                message,
                style: textContentBody.textPrimaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Alternative entry point for [show] — maintained for backward compatibility.
  ///
  /// Prefer [Toast.show] for new code; it has the same behaviour with a
  /// cleaner API (`message` instead of `text`).
  ///
  /// **Fixed:** Previously this method created a [Toast] widget and then
  /// wrapped it in an *additional* [GestureDetector], producing a nested
  /// double-tap detector. Now it delegates directly to [show].
  static void showToast({
    required BuildContext context,
    required ToastType type,
    required String text,
    Duration duration = ToastDuration.short,
    VoidCallback? onPressed,
  }) {
    show(
      context: context,
      message: text,
      type: type,
      duration: duration,
      onPressed: onPressed,
    );
  }

  /// Builds the toast widget when used as a regular Flutter widget.
  ///
  /// This method is called when the Toast is used as a standard widget
  /// in a widget tree, rather than through the static [show] or [showToast] methods.
  ///
  /// ## Usage as Widget
  /// ```dart
  /// Column(
  ///   children: [
  ///     Text('Some content'),
  ///     Toast(
  ///       message: 'Inline toast message',
  ///       type: ToastType.info,
  ///       onPressed: () => print('Inline toast tapped'),
  ///     ),
  ///     Text('More content'),
  ///   ],
  /// )
  /// ```
  ///
  /// **Note**: When using Toast as a widget directly, you are responsible
  /// for positioning and layout. The static methods ([show], [showToast])
  /// are recommended for typical toast notifications as they handle
  /// overlay positioning and animations automatically.
  ///
  /// ## Returns
  /// A `GestureDetector` containing the styled toast container with icon and text.
  @override
  Widget build(BuildContext context) {
    return _buildToast(onPressed, context, type, message);
  }
}
