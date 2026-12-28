import 'package:core_utils/image_cache_manager.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('limits decoded images once; later calls keep the limit', (tester) async {
    ImageCacheManager.configure(maxImages: 5, maxSizeBytes: 2 * 1024 * 1024);
    ImageCacheManager.configure();
    expect(PaintingBinding.instance.imageCache.maximumSize, 5);
    ImageCacheManager.evictUrl('https://example.com/a.png');
    ImageCacheManager.clear();
    expect(ImageCacheManager.snapshot(), '0/5 images, 0.0/2 MB');
  });
}
