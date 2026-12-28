import 'package:flutter/material.dart';
import 'package:flutter_base_ui/resources/images.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// The logo on the splash and sign-in pages: the base's own until the app
/// sets one (`AppExtensions.logo`).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.width, this.height});

  /// Builds the app's logo. It is scaled down to fit the page's space.
  static WidgetBuilder? builder;

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final build = builder;
    if (build == null) return ImageLoader.fromAssetImage(AppImages.logo, width: width, height: height);
    return SizedBox(width: width, height: height, child: FittedBox(child: build(context)));
  }
}
