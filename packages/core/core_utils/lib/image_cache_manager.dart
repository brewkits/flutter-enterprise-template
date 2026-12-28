import 'package:core_utils/log_util.dart';
import 'package:flutter/painting.dart';

/// Controls Flutter's image cache to prevent OOM crashes on low-memory devices.
///
/// SDUI screens and OTA modules can load many `CachedNetworkImage` widgets.
/// Without a limit, the cache grows unbounded and crashes low-end devices (~2 GB RAM).
///
/// Call [ImageCacheManager.configure] once in [main] after [WidgetsFlutterBinding.ensureInitialized].
///
/// Recommended limits:
/// - Low-end  (~2 GB RAM): 30 images / 30 MB
/// - Mid-range (~4 GB RAM): 60 images / 50 MB  ← default
/// - High-end  (~8 GB RAM): 100 images / 100 MB
class ImageCacheManager {
  ImageCacheManager._();

  static bool _configured = false;

  /// Configures the Flutter image cache limits.
  ///
  /// [maxImages] — maximum number of decoded images kept in memory.
  /// [maxSizeBytes] — maximum total memory used by the cache, in bytes.
  static void configure({
    int maxImages = 60,
    int maxSizeBytes = 50 * 1024 * 1024,
  }) {
    if (_configured) return;
    _configured = true;

    final cache = PaintingBinding.instance.imageCache;
    cache.maximumSize = maxImages;
    cache.maximumSizeBytes = maxSizeBytes;

    Log.d(
      'ImageCacheManager: configured — '
      'max=$maxImages images / ${maxSizeBytes ~/ (1024 * 1024)} MB',
    );
  }

  /// Force-evicts a specific image URL from the cache (e.g. after an OTA update
  /// that changes the image at the same URL).
  static void evictUrl(String url) {
    final evicted = NetworkImage(url).evict();
    Log.d('ImageCacheManager: evict $url → $evicted');
  }

  /// Clears all decoded images from the cache.
  ///
  /// Call when the app goes to background and memory pressure is critical,
  /// or after navigating away from a heavy SDUI screen.
  static void clear() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    Log.d('ImageCacheManager: cache cleared');
  }

  /// Returns a human-readable snapshot of current cache usage.
  static String snapshot() {
    final c = PaintingBinding.instance.imageCache;
    final usedMb = (c.currentSizeBytes / (1024 * 1024)).toStringAsFixed(1);
    final maxMb = (c.maximumSizeBytes / (1024 * 1024)).toStringAsFixed(0);
    return '${c.currentSize}/${c.maximumSize} images, $usedMb/$maxMb MB';
  }
}
