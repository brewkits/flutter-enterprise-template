import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/app_global_define.dart';
import 'package:flutter_base_core/utils/i_toast_service.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ToastUtil implements IToastService {
  @override
  Future<void> showToast(
    String message, {
    Color? textColor,
    Color? backgroundColor,
    double fontSize = 16.0,
    ToastGravityWrapper gravity = ToastGravityWrapper.center,
    ToastLength length = ToastLength.short,
  }) async {
    final context = rootNavigatorKey.currentContext;
    await Fluttertoast.showToast(
      msg: message,
      toastLength: _mapToToastLength(length),
      gravity: _mapToToastGravity(gravity),
      backgroundColor:
          backgroundColor ??
          context?.theme.backgroundPrimaryBackgroundHoverColor,
      textColor: textColor ?? context?.theme.primaryColor,
      fontSize: fontSize,
    );
  }
}

ToastGravity _mapToToastGravity(ToastGravityWrapper gravity) {
  switch (gravity) {
    case ToastGravityWrapper.top:
      return ToastGravity.TOP;
    case ToastGravityWrapper.bottom:
      return ToastGravity.BOTTOM;
    case ToastGravityWrapper.center:
      return ToastGravity.CENTER;
  }
}

Toast _mapToToastLength(ToastLength length) {
  switch (length) {
    case ToastLength.short:
      return Toast.LENGTH_SHORT;
    case ToastLength.long:
      return Toast.LENGTH_LONG;
  }
}
