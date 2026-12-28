import 'package:flutter/material.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// Basic Usage:
/// ```dart
/// // Simple avatar with image URL
/// AvatarWidget(
///   imageUrl: 'https://example.com/avatar.jpg',
/// )
///
/// // Avatar with custom size
/// AvatarWidget(
///   imageUrl: 'https://example.com/avatar.jpg',
///   size: 64.0,
/// )
///
/// // Avatar with name overlay
/// AvatarWidget(
///   imageUrl: 'https://example.com/avatar.jpg',
///   name: 'John Doe',
///   size: 80.0,
/// )
///
/// // Avatar with placeholder for missing image
/// AvatarWidget(
///   imageUrl: null,
///   name: 'JD',
///   size: 48.0,
/// )
///
/// // Avatar with tap handler
/// AvatarWidget(
///   imageUrl: 'https://example.com/avatar.jpg',
///   onPressed: () {
///     print('Avatar tapped');
///   },
/// )
/// ```
class Avatar extends StatelessWidget {
  const Avatar({
    required this.imageLoader,
    super.key,
    this.size = 48.0,
    this.name,
    this.overlayHeight,
    this.fit = BoxFit.cover,
    this.onPressed,
  });

  /// A circular avatar widget that displays an image with an optional name overlay.
  ///
  /// The avatar is always square with equal width and height.
  /// Default size is 48x48 pixels.

  /// The size of the avatar (both width and height).
  final double size;

  /// ImageLoader widget to display.
  /// using ImageLoader utility class to load images from various sources.
  final Widget imageLoader;

  /// Optional name to be displayed as an overlay on the avatar.
  final String? name;

  /// Optional custom height for the name overlay. If null, defaults to 0.375 * size
  final double? overlayHeight;

  /// The fit parameter for the image.
  final BoxFit fit;

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final avatarWidget = SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: Stack(
          children: [
            imageLoader,
            if (name != null && name!.isNotEmpty)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  alignment: Alignment.center,
                  height: overlayHeight ?? (0.375 * size),
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 2, 2, 4),
                  // Semi-transparent dark scrim to ensure text legibility over any image.
                  decoration: const BoxDecoration(
                    color: Color(0x30000000),
                  ),
                  child: Text(
                    name!,
                    style: textContentSmall.copyWith(
                      color: context.theme.textColorOnInvertColor,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (onPressed != null) {
      return Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: avatarWidget,
        ),
      );
    }

    return avatarWidget;
  }
}
