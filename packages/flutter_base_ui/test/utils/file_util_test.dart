import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_base_ui/utils/file_util.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal concrete [PlatformFile] — the real class is abstract in
/// file_picker_platform_interface 4.x (constructed only by internal,
/// non-exported platform implementations), so tests need their own.
final class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile({required this.name, this.filePath});

  @override
  final String name;

  final String? filePath;

  @override
  Uri get uri => filePath == null ? Uri() : Uri.file(filePath!);

  @override
  XFile get xFile => XFile(filePath ?? '');

  @override
  int? lengthSync() => 0;

  @override
  Future<int?> length() async => 0;

  @override
  Future<Uint8List> readAsBytes() async => Uint8List(0);

  @override
  Stream<Uint8List> readAsByteStream() => const Stream.empty();
}

/// Controllable fake for the `file_picker` platform channel —
/// `FilePickerPlatform.instance` is the package's own federated-plugin test
/// seam. Records which method was called so tests can assert the correct
/// native picker UI (single- vs multi-select) was actually invoked.
class _FakeFilePickerPlatform extends FilePickerPlatform {
  List<PlatformFile> filesToReturnFromPickFiles = [];
  PlatformFile? fileToReturnFromPickFile;
  bool pickFileCalled = false;
  bool pickFilesCalled = false;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    pickFileCalled = true;
    return fileToReturnFromPickFile;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    pickFilesCalled = true;
    return filesToReturnFromPickFiles;
  }
}

PlatformFile _fakePlatformFile(String path) =>
    _FakePlatformFile(name: path.split('/').last, filePath: path);

void main() {
  late _FakeFilePickerPlatform fakePlatform;
  late FilePickerPlatform originalPlatform;
  late FileUtil fileUtil;

  setUp(() {
    originalPlatform = FilePickerPlatform.instance;
    fakePlatform = _FakeFilePickerPlatform();
    FilePickerPlatform.instance = fakePlatform;
    fileUtil = FileUtil();
  });

  tearDown(() {
    FilePickerPlatform.instance = originalPlatform;
  });

  group('FileUtil.pickFiles —', () {
    test(
      'allowMultiple: false calls the dedicated single-select pickFile(), '
      'not pickFiles() + truncate — the latter still shows a multi-select '
      'UI that lets the user pick several files, silently discarding all '
      'but one',
      () async {
        fakePlatform.fileToReturnFromPickFile = _fakePlatformFile('/tmp/a.txt');

        final result = await fileUtil.pickFiles(allowMultiple: false);

        expect(fakePlatform.pickFileCalled, isTrue);
        expect(fakePlatform.pickFilesCalled, isFalse);
        expect(result.map((f) => f.path), ['/tmp/a.txt']);
      },
    );

    test('allowMultiple: false with no selection returns an empty list', () async {
      fakePlatform.fileToReturnFromPickFile = null;

      final result = await fileUtil.pickFiles(allowMultiple: false);

      expect(result, isEmpty);
    });

    test('allowMultiple: true (default) calls pickFiles(), not pickFile()', () async {
      fakePlatform.filesToReturnFromPickFiles = [
        _fakePlatformFile('/tmp/a.txt'),
        _fakePlatformFile('/tmp/b.txt'),
      ];

      final result = await fileUtil.pickFiles();

      expect(fakePlatform.pickFilesCalled, isTrue);
      expect(fakePlatform.pickFileCalled, isFalse);
      expect(result.map((f) => f.path), ['/tmp/a.txt', '/tmp/b.txt']);
    });

    test('filters out results with a null path', () async {
      fakePlatform.filesToReturnFromPickFiles = [
        _fakePlatformFile('/tmp/a.txt'),
        _FakePlatformFile(name: 'no-path.txt'),
      ];

      final result = await fileUtil.pickFiles();

      expect(result.map((f) => f.path), ['/tmp/a.txt']);
    });
  });
}
