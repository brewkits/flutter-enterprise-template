import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_base_ui/resources/icons.dart';

class AppBarBackButton extends StatelessWidget {
  const AppBarBackButton({
    super.key,
    this.onPressed,
  });
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SecondaryIconButton(
      iconPath: AppIcons.back,
      size: 40.rs,
      iconSize: Size(15.ws, 12.hs),
      semanticLabel: 'Back',
      onPressed:
          onPressed ??
          () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          },
    );
  }
}
