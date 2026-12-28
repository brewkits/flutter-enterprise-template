import 'package:flutter/services.dart';
import 'package:flutter_base_ui/utils/image_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Picker extends ImagePickerPlatform with MockPlatformInterfaceMixin {
  Exception? error;
  List<String> paths = const [];

  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async {
    if (error != null) throw error!;
    return paths.isEmpty ? null : XFile(paths.first);
  }

  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions options = const MultiImagePickerOptions()}) async {
    if (error != null) throw error!;
    return paths.map(XFile.new).toList();
  }
}

void main() {
  late _Picker picker;

  setUp(() => ImagePickerPlatform.instance = picker = _Picker());

  test('a refused permission is reported as such, so the page can point to Settings', () async {
    picker.error = PlatformException(code: 'camera_access_denied');
    expect((await ImageUtils.pickImage(source: ImagePickSource.camera)).error, ImagePickError.permissionDenied);

    picker.error = PlatformException(code: 'photo_access_denied');
    expect((await ImageUtils.pickImages(source: ImagePickSource.gallery)).error, ImagePickError.permissionDenied);

    picker.error = PlatformException(code: 'something_else');
    expect((await ImageUtils.pickImage(source: ImagePickSource.gallery)).error, ImagePickError.unknown);
  });

  test('the extension is read from the file name, not from a dotted directory', () async {
    picker.paths = ['/data/user/0/com.example.app/cache/IMG_1'];
    expect((await ImageUtils.pickImage(source: ImagePickSource.gallery)).error, ImagePickError.invalidExtension);

    picker.paths = ['/data/user/0/com.example.app/cache/photo.PNG'];
    expect((await ImageUtils.pickImage(source: ImagePickSource.gallery)).hasFile, isTrue);
  });

  test('cancel, and the multi-image limit and filter', () async {
    expect((await ImageUtils.pickImage(source: ImagePickSource.gallery)).error, ImagePickError.cancelled);

    picker.paths = ['/a/1.jpg', '/a/2.gif', '/a/3.png', '/a/4.jpeg'];
    final result = await ImageUtils.pickImages(source: ImagePickSource.gallery, maxImages: 3);
    expect(result.files.map((f) => f.path), ['/a/1.jpg', '/a/3.png']);
  });
}
