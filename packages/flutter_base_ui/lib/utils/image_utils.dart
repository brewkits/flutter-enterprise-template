import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_base_core/constants/enum/image_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';
import 'package:image_picker/image_picker.dart' as picker;
import 'package:permission_handler/permission_handler.dart';

// ============================================================================
// LIBRARY MIGRATION GUIDE
// ============================================================================
//
// This file wraps the third-party image picker library to isolate our codebase
// from direct dependencies. All public APIs use our own types (File, enums, etc.)
// instead of library-specific types (XFile, ImageSource, etc.).
//
// ## How to swap image picker libraries:
//
// 1. Replace the import at line 4:
//    - Current: import 'package:image_picker/image_picker.dart' as picker;
//    - Example: import 'package:wechat_assets_picker/wechat_assets_picker.dart' as picker;
//
// 2. Update the implementation of _pickSingleImage() and _pickMultipleImages()
//    - These are the ONLY methods that interact with the third-party library
//    - Keep the same public API (pickImage, pickImages)
//    - Convert library-specific types to our wrapper types
//
// 3. Update _mapSource() if new library uses different source enum
//
// 4. Test thoroughly - no changes needed in UI code!
//
// ============================================================================

/// Source for picking images
enum ImagePickSource { camera, gallery }

/// Errors that can occur during image picking
enum ImagePickError {
  invalidExtension,
  cancelled,
  permissionDenied,
  permissionPermanentlyDenied,
  unknown,
}

/// Result of picking a single image
///
/// IMPORTANT: Uses File (dart:io) instead of library-specific types
/// to avoid third-party dependency leaking
class ImagePickResult {
  const ImagePickResult({this.file, this.error});
  final File? file;
  final ImagePickError? error;

  bool get hasError => error != null;

  bool get hasFile => file != null;
}

/// Result of picking multiple images
///
/// IMPORTANT: Uses `List<File>` instead of library-specific types
/// to avoid third-party dependency leaking
class MultiImagePickResult {
  const MultiImagePickResult({this.files = const [], this.error});
  final List<File> files;
  final ImagePickError? error;

  bool get hasError => error != null;

  bool get hasFiles => files.isNotEmpty;

  int get count => files.length;
}

/// Utility class for image-related operations
class ImageUtils {
  ImageUtils._();

  static final picker.ImagePicker _picker = picker.ImagePicker();

  // ==================== Permission Management ====================

  /// Check if permission is granted for the specified source
  static Future<bool> hasPermission(ImagePickSource source) async {
    final permission = _getPermission(source);
    final status = await permission.status;
    return status.isGranted;
  }

  /// Request permission for the specified source
  static Future<bool> requestPermission(ImagePickSource source) async {
    final permission = _getPermission(source);
    final status = await permission.request();
    return status.isGranted;
  }

  static Permission _getPermission(ImagePickSource source) {
    switch (source) {
      case ImagePickSource.camera:
        return Permission.camera;
      case ImagePickSource.gallery:
        return Permission.photos;
    }
  }

  // ==================== Single Image Picking ====================

  /// Pick a single image
  ///
  /// IMPORTANT: Check/request permission before calling this method
  static Future<ImagePickResult> pickImage({
    required ImagePickSource source,
    List<ImageExtension> allowedExtensions = ImageExtension.all,
    double maxWidth = 1000,
    double maxHeight = 1000,
    int imageQuality = 85,
  }) async {
    try {
      // Pick image from third-party library
      final filePath = await _pickSingleImage(
        source: source,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        imageQuality: imageQuality,
      );

      if (filePath == null) {
        return const ImagePickResult(error: ImagePickError.cancelled);
      }

      if (!_isValidExtension(filePath, allowedExtensions)) {
        return const ImagePickResult(error: ImagePickError.invalidExtension);
      }

      return ImagePickResult(file: File(filePath));
    } on PlatformException catch (e) {
      return ImagePickResult(error: _mapPlatformError(e));
    } on Exception {
      return const ImagePickResult(error: ImagePickError.unknown);
    }
  }

  /// Wrapper for third-party library - ONLY place that uses library-specific types
  ///
  /// Returns: File path string (null if cancelled)
  /// Modify this method when switching libraries
  static Future<String?> _pickSingleImage({
    required ImagePickSource source,
    required double maxWidth,
    required double maxHeight,
    required int imageQuality,
  }) async {
    final result = await _picker.pickImage(
      source: _mapSource(source),
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );
    return result?.path;
  }

  // ==================== Multiple Images Picking ====================

  /// Pick multiple images from gallery
  ///
  /// IMPORTANT: Check/request permission before calling this method
  /// Note: Only works with gallery, not camera
  static Future<MultiImagePickResult> pickImages({
    required ImagePickSource source,
    int maxImages = 10,
    List<ImageExtension> allowedExtensions = ImageExtension.all,
    double maxWidth = 1000,
    double maxHeight = 1000,
    int imageQuality = 85,
  }) async {
    try {
      // Multiple selection only works from gallery
      if (source == ImagePickSource.camera) {
        return const MultiImagePickResult(error: ImagePickError.unknown);
      }

      // Pick images from third-party library
      final filePaths = await _pickMultipleImages(
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        imageQuality: imageQuality,
      );

      if (filePaths.isEmpty) {
        return const MultiImagePickResult(error: ImagePickError.cancelled);
      }

      // Limit and validate
      final validFiles = <File>[];
      for (final path in filePaths.take(maxImages)) {
        if (_isValidExtension(path, allowedExtensions)) {
          validFiles.add(File(path));
        }
      }

      if (validFiles.isEmpty) {
        return const MultiImagePickResult(
          error: ImagePickError.invalidExtension,
        );
      }

      return MultiImagePickResult(files: validFiles);
    } on PlatformException catch (e) {
      return MultiImagePickResult(error: _mapPlatformError(e));
    } on Exception {
      return const MultiImagePickResult(error: ImagePickError.unknown);
    }
  }

  /// Wrapper for third-party library - ONLY place that uses library-specific types
  ///
  /// Returns: List of file path strings (empty if cancelled)
  /// Modify this method when switching libraries
  static Future<List<String>> _pickMultipleImages({
    required double maxWidth,
    required double maxHeight,
    required int imageQuality,
  }) async {
    final results = await _picker.pickMultiImage(
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );
    return results.map((xfile) => xfile.path).toList();
  }

  // ==================== Helper Methods ====================

  /// The picker reports a refused permission with these codes (iOS and
  /// Android). Reported as [ImagePickError.permissionDenied] so the page can
  /// send the user to Settings; it used to be `unknown`.
  static ImagePickError _mapPlatformError(PlatformException e) => switch (e.code) {
    'camera_access_denied' || 'photo_access_denied' => ImagePickError.permissionDenied,
    _ => ImagePickError.unknown,
  };

  /// Map our source enum to library-specific enum
  /// Modify this when switching libraries
  static picker.ImageSource _mapSource(ImagePickSource source) {
    switch (source) {
      case ImagePickSource.camera:
        return picker.ImageSource.camera;
      case ImagePickSource.gallery:
        return picker.ImageSource.gallery;
    }
  }

  static bool _isValidExtension(String filePath, List<ImageExtension> allowed) {
    final ext = _getFileExtension(filePath);
    if (ext == null || ext.isEmpty) return false;
    return ImageExtension.isValid(ext, allowedExtensions: allowed);
  }

  static String? _getFileExtension(String filePath) {
    final parts = filePath.toLowerCase().split('.');
    if (parts.length < 2) return null;
    return parts.last;
  }

  // ============================================================================
  // THIRD-PARTY ISOLATION SUMMARY
  // ============================================================================
  //
  // Methods that interact with third-party library (need modification when swapping):
  // - _pickSingleImage()    : Returns String? (file path)
  // - _pickMultipleImages() : Returns List<String> (file paths)
  // - _mapSource()          : Maps ImagePickSource to library-specific enum
  // - _getPermission()      : Uses permission_handler (may need update)
  //
  // Public API (NO changes needed when swapping library):
  // - pickImage()           : Returns ImagePickResult with File
  // - pickImages()          : Returns MultiImagePickResult with List<File>
  // - hasPermission()       : Returns bool
  // - requestPermission()   : Returns bool
  //
  // All public APIs use only Dart/Flutter types:
  // - File (dart:io)
  // - String, bool, int
  // - Our own enums/classes (ImagePickSource, ImagePickError, etc.)
  //
  // ============================================================================
}

/// Helper function to load SVG icon with specified dimensions
Widget svgIcon(
  String path, {
  double width = 24,
  double height = 24,
  double? size,
}) {
  if (size != null) {
    width = size;
    height = size;
  }
  return ImageLoader.fromSvg(path, width: width, height: height);
}
