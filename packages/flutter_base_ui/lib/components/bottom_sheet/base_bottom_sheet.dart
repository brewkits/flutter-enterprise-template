// common_widget/bottom_sheet/base_bottom_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/light_theme.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// Defines the behavior and appearance of the [showBaseBottomSheet].
enum BaseBottomSheetType {
  /// Can be dismissed by tapping the barrier, dragging, and shows a drag handle.
  /// Does not show a close ('x') button by default.
  dismissible,

  /// Cannot be dismissed by tapping or dragging.
  /// Hides the drag handle and forces the close ('x') button to be visible.
  nonDismissible,
}

/// Defines the height behavior of the [showBaseBottomSheet].
enum BaseBottomSheetHeightMode {
  /// Sheet expands to `maxHeightFraction` (default 90%) of the screen.
  /// This is the default mode.
  fullScreen,

  /// Sheet expands to 50% of the screen (Flutter's default modal height).
  halfScreen,

  /// Sheet's height wraps its content.
  /// (Uses `isScrollControlled: true` without a max height constraint).
  dynamic,
}

/// Displays a customized modal bottom sheet based on the app's design system.
///
/// This function wraps Flutter's `showModalBottomSheet` with predefined styling
/// and a standard layout, controlled by [BaseBottomSheetType] and [BaseBottomSheetHeightMode].
///
/// Parameters:
/// - `context`: The [BuildContext] from which to launch the sheet.
/// - `sheetType`: The dismiss/drag behavior of the sheet.
/// - `heightMode`: The height behavior of the sheet (full, half, or dynamic).
/// - `title`: An optional title displayed at the top of the sheet.
/// - `customHeader`: A custom header widget to replace the default title/close button layout.
/// - `child`: The primary content widget to display within the sheet.
/// - `bottomAction`: An optional widget (typically a Button) pinned to the bottom.
/// - `contentPadding`: Custom padding for the `child` area.
/// - `maxHeightFraction`: The maximum fraction of the screen height the sheet can occupy
///   (Only applies when `heightMode` is [BaseBottomSheetHeightMode.fullScreen]).
/// - `barrierColor`: Custom color for the overlay barrier.
Future<T?> showBaseBottomSheet<T>({
  required BuildContext context,
  required Widget child,
  BaseBottomSheetType sheetType = BaseBottomSheetType.dismissible,
  BaseBottomSheetHeightMode heightMode = BaseBottomSheetHeightMode.fullScreen,
  String? title,
  Widget? customHeader,
  Widget? bottomAction,
  EdgeInsetsGeometry? contentPadding,
  double maxHeightFraction = 0.9,
  Color? barrierColor,
}) {
  final theme = Theme.of(context).extension<LightTheme>();
  final defaultPadding = EdgeInsets.symmetric(
    horizontal: 16.ws,
    vertical: 24.hs,
  );

  // --- Determine behavior based on sheetType ---
  bool isDismissible, enableDrag, showDragHandle, showCloseButton;

  switch (sheetType) {
    case BaseBottomSheetType.dismissible:
      isDismissible = true;
      enableDrag = true;
      showDragHandle = true; // Show drag handle
      showCloseButton = false; // Hide 'x' button (can drag to close)
    case BaseBottomSheetType.nonDismissible:
      isDismissible = false; // Cannot tap outside
      enableDrag = false; // Cannot drag
      showDragHandle = false; // No drag handle
      showCloseButton = true; // MUST show 'x' button to close
  }
  // --- End of behavior logic ---

  // --- Determine `isScrollControlled` based on heightMode ---
  bool isScrollControlled;
  switch (heightMode) {
    case BaseBottomSheetHeightMode.fullScreen:
    case BaseBottomSheetHeightMode.dynamic:
      // fullScreen and dynamic both need isScrollControlled: true
      isScrollControlled = true;
    case BaseBottomSheetHeightMode.halfScreen:
      // This uses Flutter's default behavior (max 50% height).
      isScrollControlled = false;
  }
  // --- End of height logic ---

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    barrierColor: barrierColor,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.rs)),
    ),
    backgroundColor: theme?.backgroundPrimaryBackgroundColor ?? Colors.white,
    builder: (sheetContext) {
      Widget content = _BaseBottomSheetContent(
        title: title,
        customHeader: customHeader,
        showCloseButton: showCloseButton,
        showDragHandle: showDragHandle,
        bottomAction: bottomAction,
        contentPadding: contentPadding ?? defaultPadding,
        child: child,
      );

      // Conditionally wrap content based on heightMode
      if (heightMode == BaseBottomSheetHeightMode.fullScreen) {
        // Apply fixed height for fullScreen mode to make it fill 90% of screen
        final height = MediaQuery.of(context).size.height * maxHeightFraction;
        content = SizedBox(height: height, child: content);
      }
      // For 'dynamic', content is returned as-is (isScrollControlled=true + MainAxisSize.min handles wrapping)
      // For 'halfScreen', content is returned as-is (isScrollControlled=false handles 50% max)
      return content;
    },
  );
}

/// Internal widget that builds the layout inside the BaseBottomSheet.
class _BaseBottomSheetContent extends StatelessWidget {
  const _BaseBottomSheetContent({
    required this.title,
    required this.customHeader,
    required this.showCloseButton,
    required this.showDragHandle,
    required this.bottomAction,
    required this.contentPadding,
    required this.child,
  });
  final String? title;
  final Widget? customHeader;
  final bool showCloseButton;
  final bool showDragHandle;
  final Widget? bottomAction;
  final EdgeInsetsGeometry contentPadding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Padding(
      // Handle keyboard overlay
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          // This allows 'dynamic' height
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Drag Handle ---
            // Conditionally displayed based on sheetType
            if (showDragHandle)
              Center(
                child: Container(
                  margin: EdgeInsets.only(top: 12.hs, bottom: 8.hs),
                  width: 40.ws,
                  height: 4.hs,
                  decoration: BoxDecoration(
                    color: theme.utilityUiBorderColor,
                    borderRadius: BorderRadius.circular(2.rs),
                  ),
                ),
              ),

            // --- Header Row (Title + Close Button OR Custom Header) ---
            if (customHeader != null)
              customHeader!
            else
              Padding(
                padding: EdgeInsetsDirectional.only(
                  top: 8.hs,
                  start: 16.ws,
                  end: showCloseButton ? 8.ws : 16.ws,
                  bottom: 8.hs,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (title != null)
                      Expanded(
                        child: Text(
                          title!,
                          style: textHeadingH3.copyWith(
                            color: theme.textPrimaryTextColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (title == null && showCloseButton) const Spacer(),

                    if (showCloseButton)
                      IconButton(
                        icon: ImageLoader.fromSvg(
                          AppIcons.close,
                          width: 32.ws,
                          height: 32.hs,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                  ],
                ),
              ),

            Flexible(
              child: SingleChildScrollView(
                padding: contentPadding,
                child: child,
              ),
            ),

            if (bottomAction != null)
              Padding(
                padding: EdgeInsets.only(
                  left: 16.ws,
                  right: 16.ws,
                  top: 16.hs,
                  bottom: 16.hs,
                ),
                child: bottomAction,
              ),
          ],
        ),
      ),
    );
  }
}

/// Base class for stateful bottom sheet content widgets.
///
/// Extend this class when your bottom sheet needs state management
/// (e.g., form controllers, validation, dynamic UI).
///
/// Example:
/// ```dart
/// class MyBottomSheetContent extends BaseBottomSheetContent {
///   @override
///   State<MyBottomSheetContent> createState() => _MyBottomSheetContentState();
/// }
///
/// class _MyBottomSheetContentState extends State<MyBottomSheetContent> {
///   final _controller = TextEditingController();
///
///   @override
///   Widget build(BuildContext context) {
///     return Column(children: [...]);
///   }
/// }
/// ```
abstract class BaseBottomSheetContent extends StatefulWidget {
  const BaseBottomSheetContent({super.key});
}
