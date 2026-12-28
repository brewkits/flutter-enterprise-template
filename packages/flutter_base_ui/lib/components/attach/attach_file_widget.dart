import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/utils/constant.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/dialog/error_dialog.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/file_util.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

class AttachFileController extends ValueNotifier<List<File>> {
  AttachFileController() : super([]) {
    _handleAttachedFilesWidgetChange();
  }

  final List<Function(Widget?)> _attachedFilesWidgetChangeListener = [];

  void updateFiles(List<File> newFiles) {
    value = newFiles;
  }

  void addFiles(List<File> newFiles) {
    final files = List<File>.from(value);
    files.addAll(newFiles);
    value = files;
  }

  void removeFile(int index) {
    final files = List<File>.from(value);
    files.removeAt(index);
    value = files;
  }

  void clear() {
    value = [];
  }

  void addAttachedFilesWidgetChangeListener(void Function(Widget?) listener) {
    _attachedFilesWidgetChangeListener.add(listener);
  }

  void _handleAttachedFilesWidgetChange() {
    addListener(() {
      for (final listener in _attachedFilesWidgetChangeListener) {
        listener.call(
          value.isNotEmpty
              ? SizedBox(
                  height: 70.hs,
                  child: _AttachedFileListWidget(
                    files: value,
                    onRemoveFile: (file, index) {
                      removeFile(index);
                    },
                  ),
                )
              : null,
        );
      }
    });
  }

  void removeAttachedFilesWidgetChangeListener(
    void Function(Widget?) listener,
  ) {
    _attachedFilesWidgetChangeListener.remove(listener);
  }
}

class AttachFileWidget extends StatefulWidget {
  const AttachFileWidget({
    required this.controller,
    super.key,
    this.child,
    this.maxTotalSizeInMB,
    this.maxFileCount,
    this.fileUtil,
  });
  final Widget? child;

  /// Picks the files; defaults to the platform picker.
  final FileUtil? fileUtil;
  final double? maxTotalSizeInMB;
  final int? maxFileCount;
  final AttachFileController controller;

  @override
  State<StatefulWidget> createState() => _AttachFileWidgetState();
}

class _AttachFileWidgetState extends State<AttachFileWidget> {
  late final FileUtil _fileUtil = widget.fileUtil ?? FileUtil();

  // Read when the user picks, not when the screen was built: the server's
  // settings can arrive later, and a value read in initState stayed stale.
  int get maxFileCount => widget.maxFileCount ?? appSetting.numberFileAttach;

  double get maxTotalSizeInMB =>
      widget.maxTotalSizeInMB ?? appSetting.totalFileLengthAttach;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: ImageLoader.fromSvg(AppIcons.attachFile),
          onPressed: _pickFiles,
          style: IconButton.styleFrom(
            backgroundColor: context.theme.buttonSecondaryColor,
            foregroundColor: context.theme.textOnLightColor,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.all(10),
          ),
        ),
      ],
    );
  }

  Future<void> _pickFiles() async {
    // FilePicker restores focus to the previous field after returning, which
    // can cause layout recalculations while the keyboard slides back in.
    // In screens with dynamic layouts (e.g. ChatRoom), this produces incorrect
    // display. Unfocusing first prevents the keyboard from re-opening.
    _closeKeyboardIfNeeded();
    final files = await _fileUtil.pickFiles(
      allowedExtensions: Constant.fileAttachExtensions,
    );
    // The screen may have closed while the picker was open.
    if (!mounted) return;
    if (files.isNotEmpty) {
      if (widget.controller.value.length + files.length > maxFileCount) {
        if (mounted) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => ErrorDialog(
                content: language.youCanAttachUpToNumFiles(maxFileCount),
              ),
            ),
          );
        }
        return;
      }

      if (_isTotalSizeExceeded(files)) {
        if (mounted) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => ErrorDialog(
                content: language.totalSizeAttachExceedMB(
                  maxTotalSizeInMB.toInt(),
                ),
              ),
            ),
          );
        }
        return;
      }

      setState(() {
        widget.controller.addFiles(files);
      });
    }
  }

  void _closeKeyboardIfNeeded() {
    if (FocusManager.instance.primaryFocus?.hasFocus ?? false) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  bool _isTotalSizeExceeded(List<File> newFiles) {
    var currentTotalSize = 0;
    for (final file in widget.controller.value) {
      if (file.existsSync()) {
        currentTotalSize += file.lengthSync();
      }
    }

    var newFilesTotalSize = 0;
    for (final file in newFiles) {
      if (file.existsSync()) {
        newFilesTotalSize += file.lengthSync();
      }
    }

    final totalSizeInBytes = currentTotalSize + newFilesTotalSize;
    return totalSizeInBytes > (maxTotalSizeInMB * 1024 * 1024);
  }

  @override
  void dispose() {
    super.dispose();
  }
}

class _AttachedFileListWidget extends StatelessWidget {
  _AttachedFileListWidget({required this.files, required this.onRemoveFile});
  final List<File> files;
  final void Function(File, int index) onRemoveFile;
  final FileUtil fileUtil = di.get<FileUtil>();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: files.length,
      separatorBuilder: (context, index) => SizedBox(width: 8.ws),
      itemBuilder: (context, index) => _buildItem(context, files[index], index),
    );
  }

  Widget _buildItem(BuildContext context, File file, int index) {
    return Material(
      color: context.theme.backgroundPrimaryBackgroundColor,
      borderRadius: BorderRadius.circular(8.rs),
      elevation: 0.5,
      clipBehavior: Clip.antiAliasWithSaveLayer,
      child: InkWell(
        onTap: () {
          _showDialogRemoveFile(context, file, index);
        },
        child: Container(
          width: 120.ws,
          padding: EdgeInsets.symmetric(horizontal: 8.ws, vertical: 4.hs),
          height: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${file.path.split(Platform.pathSeparator).last}\n',
                style: textContentSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 4.hs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fileUtil.getFileExtension(file.path).toUpperCase(),
                    style: textContentSmall.primaryColor,
                  ),
                  SizedBox(width: 4.ws),
                  Flexible(
                    child: Text(
                      '(${fileUtil.getFileSize(file)})',
                      style: textContentSmall.placeHolder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDialogRemoveFile(BuildContext context, File file, int index) {
    cupertino.showCupertinoModalPopup(
      context: context,
      builder: (context) => cupertino.CupertinoActionSheet(
        actions: [
          cupertino.CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(context).pop(true);
              onRemoveFile(file, index);
            },
            isDestructiveAction: true,
            child: Text(
              language.delete,
              style: textContentBody.utilityNegativeColor,
            ),
          ),
        ],
        cancelButton: cupertino.CupertinoActionSheetAction(
          onPressed: () {
            Navigator.of(context).pop(true);
          },
          isDestructiveAction: true,
          child: Text(language.cancel, style: textContentBody),
        ),
      ),
    );
  }
}
