import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

class TitleActionAppbar extends StatelessWidget implements PreferredSizeWidget {
  const TitleActionAppbar({
    super.key,
    this.title,
    this.hint,
    this.onActionPressed,
    this.actionIcon,
  });
  final String? title;
  final String? hint;
  final Widget? actionIcon;
  final void Function()? onActionPressed;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      scrolledUnderElevation: 0,
      elevation: 0,
      foregroundColor: context.theme.backgroundPrimaryBackgroundColor,
      backgroundColor: context.theme.backgroundPrimaryBackgroundColor,
      titleSpacing: 0,
      centerTitle: false,
      title: _buildLeading(),
      actions: [_buildActionButton(context)],
      actionsPadding: EdgeInsets.symmetric(horizontal: 16.ws),
    );
  }

  Widget _buildLeading() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 16.ws),
        Flexible(
          child: Text(
            title ?? '',
            style: textHeadingH1,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(BuildContext context) {
    // With large text the bar has no room for both: the title keeps it, and
    // the button shows its icon and is still read out by name.
    final iconOnly = MediaQuery.textScalerOf(context).scale(16) > 24;
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.rs),
        ),
        padding: EdgeInsets.symmetric(horizontal: 12.ws, vertical: 10.hs),
        backgroundColor: context.theme.buttonSecondaryColor,
        foregroundColor: context.theme.buttonSecondaryFocusColor,
      ),
      onPressed: () {
        onActionPressed?.call();
      },
      child: Semantics(
        label: iconOnly ? hint ?? language.search : null,
        child: Row(
          children: [
            actionIcon ?? _buildActionIcon(),
            if (!iconOnly) ...[
              SizedBox(width: 8.ws),
              _buildActionText(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionIcon() {
    return ImageLoader.fromSvg(AppIcons.search, width: 16.ws, height: 16.ws);
  }

  Widget _buildActionText() {
    return Text(hint ?? language.search, style: textContentTextInButton);
  }
}
