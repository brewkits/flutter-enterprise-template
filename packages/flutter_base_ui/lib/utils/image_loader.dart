
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/infrastructure/media/media_repository.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A utility class for loading images from various sources (SVG, local assets, remote URLs).
///
/// This class centralizes image loading logic, making it easy to display different
/// image types with consistent parameters and error handling.
class ImageLoader {
  /// Splits `packages/<name>/<path>` (how the generated AppImages/AppIcons
  /// name a package asset) into the path and the package Flutter expects.
  ///
  /// The same in tests as in the app: this used to drop the package when
  /// FLUTTER_TEST was set, which only worked for tests inside this package;
  /// a feature package's widget test could not load any of these assets.
  static (String, String?) _resolve(String assetPath, String? package) {
    if (package == null && assetPath.startsWith('packages/')) {
      final parts = assetPath.split('/');
      if (parts.length > 2) return (parts.skip(2).join('/'), parts[1]);
    }
    return (assetPath, package);
  }

  /// Loads an SVG image from a local asset path.
  ///
  /// The [assetPath] is the path to the SVG file, for example, `'assets/icons/my_icon.svg'`.
  /// The [width] and [height] parameters specify the size of the image.
  /// The [color] parameter applies a color filter to the SVG image.
  /// The [fit] parameter determines how the image should be inscribed into the box.
  static Widget fromSvg(
    String assetPath, {
    double? width,
    double? height,
    Color? color,
    BoxFit fit = BoxFit.contain,
    String? package,
  }) {
    final (finalPath, finalPackage) = _resolve(assetPath, package);

    return SvgPicture.asset(
      finalPath,
      width: width,
      height: height,
      colorFilter: color != null
          ? ColorFilter.mode(color, BlendMode.srcIn)
          : null,
      fit: fit,
      package: finalPackage,
      // An arrow points the other way in a right-to-left language.
      matchTextDirection: AppIcons.pointsAlongText.contains(assetPath),
    );
  }

  /// Loads a raster image (e.g., PNG, JPEG) from a local asset path.
  ///
  /// The [assetPath] is the path to the image file, for example, `'assets/images/my_image.png'`.
  /// The [width] and [height] parameters specify the size of the image.
  /// The [fit] parameter determines how the image should be inscribed into the box.
  static Widget fromAssetImage(
    String assetPath, {
    double? width,
    double? height,
    BoxFit fit = BoxFit.contain,
    String? package,
  }) {
    final (finalPath, finalPackage) = _resolve(assetPath, package);

    return Image.asset(
      finalPath,
      width: width,
      height: height,
      fit: fit,
      package: finalPackage,
    );
  }

  /// Loads an image from a remote URL.
  ///
  /// This method uses the `cached_network_image`  to handle image caching,
  /// which improves performance and reduces data usage on subsequent loads.
  ///
  /// The [imageUrl] is the URL of the image to be displayed.
  /// The [width] and [height] parameters specify the size of the image.
  /// The [fit] parameter determines how the image should be inscribed into the box.
  /// It also includes a [placeholder] for the loading state and an [errorWidget]
  /// for handling image loading failures.
  static Widget fromRemote(
    String imageUrl, {
    double? width,
    double? height,
    BoxFit? fit,
    Widget Function(BuildContext context, String url) placeholder =
        _defaultPlaceholderBuilder,
    Widget Function(BuildContext context, String url, Object error)
        errorWidget =
        _defaultErrorWidgetBuilder,
  }) {
    final displayUrl = imageUrl.length > 100
        ? '${imageUrl.substring(0, 100)}...'
        : imageUrl;
    Log.d('[ImageLoader] Loading remote image from: $displayUrl');

    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: _cacheWidth(width, height),
      // Only when no width is known: with both, the picture is decoded to
      // exactly that shape and comes out stretched.
      memCacheHeight: width == null ? _cachePixels(height) : null,
      placeholder: (context, url) {
        Log.d('[ImageLoader] loading image...');
        return placeholder(context, url);
      },
      errorWidget: (context, url, error) {
        Log.e('[ImageLoader] failed to load image: $error');
        return errorWidget(context, url, error);
      },
    );
  }

  /// Twice the logical size: sharp enough, and there is no BuildContext here
  /// to ask the screen's own ratio. Null (the picture's own size) for a size
  /// that is not a number of pixels, such as double.infinity.
  static int? _cachePixels(double? size) =>
      size != null && size.isFinite && size > 0 ? (size * 2).ceil() : null;

  /// The longer side of the box, so that a wide picture covering a tall box
  /// keeps its detail.
  static int? _cacheWidth(double? width, double? height) {
    final w = _cachePixels(width);
    final h = _cachePixels(height);
    return w == null || h == null || w > h ? w : h;
  }

  static Widget _defaultPlaceholderBuilder(BuildContext context, String url) {
    return const Center(child: CircularProgressIndicator());
  }

  static Widget _defaultErrorWidgetBuilder(
    BuildContext context,
    String url,
    Object error,
  ) {
    return const Icon(Icons.error);
  }

  /// Loads the image stored at [s3Path] (for example `avatars/1.png`) from the
  /// CDN in `cloudFrontUrl`.
  static Widget fromS3Path(
    String s3Path, {
    double? width,
    double? height,
    BoxFit? fit,
    Widget Function(BuildContext context, String url) placeholder =
        _defaultPlaceholderBuilder,
    Widget Function(BuildContext context, String url, Object error)
        errorWidget =
        _defaultErrorWidgetBuilder,
  }) {
    return _S3Image(
      s3Path,
      (url) => fromRemote(
        url,
        width: width,
        height: height,
        fit: fit,
        placeholder: placeholder,
        errorWidget: errorWidget,
      ),
      placeholder: (context) => placeholder(context, ''),
      failed: (context, error) => errorWidget(context, '', error),
    );
  }
}

/// Asks for the address of [s3Path] once, not on every rebuild of the parent.
class _S3Image extends StatefulWidget {
  const _S3Image(this.s3Path, this.image, {required this.placeholder, required this.failed});

  final String s3Path;
  final Widget Function(String url) image;
  final WidgetBuilder placeholder;
  final Widget Function(BuildContext context, Object error) failed;

  @override
  State<_S3Image> createState() => _S3ImageState();
}

class _S3ImageState extends State<_S3Image> {
  late Future<String> _url = _load();

  Future<String> _load() => di.get<MediaRepository>().getImageUrl(widget.s3Path);

  @override
  void didUpdateWidget(_S3Image oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.s3Path != widget.s3Path) _url = _load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: _url,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return widget.placeholder(context);
      final url = snapshot.data;
      if (url != null && url.isNotEmpty) return widget.image(url);
      Log.e('[ImageLoader] cannot load S3 image: ${snapshot.error ?? 'no address'}');
      return widget.failed(context, snapshot.error ?? 'no address');
    },
  );
}
