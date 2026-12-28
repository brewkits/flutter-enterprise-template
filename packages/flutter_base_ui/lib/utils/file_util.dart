import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/request_permission.dart';
import 'package:flutter_base_ui/components/dialog/error_dialog.dart';
import 'package:injectable/injectable.dart';
import 'package:permission_handler/permission_handler.dart';

enum MyFileType { any, media, image, video, audio, custom }

extension MyFileTypeExtension on MyFileType {
  FileType get fileType {
    switch (this) {
      case MyFileType.any:
        return FileType.any;
      case MyFileType.media:
        return FileType.media;
      case MyFileType.image:
        return FileType.image;
      case MyFileType.video:
        return FileType.video;
      case MyFileType.audio:
        return FileType.audio;
      case MyFileType.custom:
        return FileType.custom;
    }
  }
}

enum MyFilePickerStatus { picking, done }

extension MyFilePickerStatusExtension on MyFilePickerStatus {
  FilePickerStatus get filePickerStatus {
    switch (this) {
      case MyFilePickerStatus.picking:
        return FilePickerStatus.picking;
      case MyFilePickerStatus.done:
        return FilePickerStatus.done;
    }
  }
}

@injectable
class FileUtil {
  Future<List<File>> pickFiles({
    List<String>? allowedExtensions,
    bool allowMultiple = true,
    MyFileType type = MyFileType.custom,
  }) async {
    if (await requestStoragePermission()) {
      // file_picker 13 dropped `allowMultiple` from pickFiles() (which
      // always shows a multi-select UI). Use the dedicated pickFile() for
      // single-selection instead of pickFiles()+take(1) — the latter still
      // shows the multi-select picker UI, letting the user select several
      // files that then get silently discarded down to one.
      final List<PlatformFile> picked;
      if (allowMultiple) {
        picked = await FilePicker.pickFiles(
          allowedExtensions: allowedExtensions,
          type: type.fileType,
        );
      } else {
        final single = await FilePicker.pickFile(
          allowedExtensions: allowedExtensions,
          type: type.fileType,
        );
        picked = single == null ? [] : [single];
      }
      return picked
          .where((f) => f.path != null)
          .map((file) => File(file.path!))
          .toList();
    } else {
      if (Platform.isAndroid) {
        // Check if permanently denied on Android
        final status = await Permission.storage.status;
        if (status.isPermanentlyDenied) {
          _showPermissionDialog();
        }
      }
      return [];
    }
  }

  void _showPermissionDialog() {
    final context = rootNavigatorKey.currentContext;
    if (context != null) {
      showDialog(
        context: context,
        builder: (context) => ErrorDialog(
          content: language.storagePermissionDenied,
          onButtonPressed: () {
            Navigator.of(context).pop();
            openAppSettings();
          },
        ),
      );
    }
  }

  String getFileSize(File file) {
    try {
      final sizeInBytes = file.lengthSync();
      if (sizeInBytes < 1024) {
        return '$sizeInBytes B';
      } else if (sizeInBytes < 1024 * 1024) {
        return '${(sizeInBytes / 1024).toStringAsFixed(1)} KB';
      } else {
        return '${(sizeInBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
      }
    } on Exception {
      return '';
    }
  }

  String getFileExtension(String path) {
    if (path.isEmpty) return '';
    final lastDot = path.lastIndexOf('.');
    if (lastDot != -1 && lastDot < path.length - 1) {
      return path.substring(lastDot + 1).toLowerCase();
    }

    return '';
  }
}
