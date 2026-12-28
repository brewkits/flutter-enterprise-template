import 'package:flutter/material.dart';

enum ToastGravityWrapper { top, bottom, center }

enum ToastLength { short, long }

abstract class IToastService {
  Future<void> showToast(
    String message, {
    Color? textColor,
    Color? backgroundColor,
    double fontSize = 16.0,
    ToastGravityWrapper gravity = ToastGravityWrapper.center,
    ToastLength length = ToastLength.short,
  });
}
