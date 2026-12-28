import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_core/utils/mixins/auto_dispose_mixin.dart';
import 'package:flutter_base_ui/components/debounce_throttle/timer_controller.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

class FixedSearchBar extends StatefulWidget implements PreferredSizeWidget {
  const FixedSearchBar({
    super.key,
    this.focusNode,
    this.onSearchChanged,
    this.hintText,
    this.textController,
    this.onBackPressed,
  });
  final FocusNode? focusNode;
  final TextEditingController? textController;
  final String? hintText;
  final void Function(String)? onSearchChanged;
  final void Function()? onBackPressed;

  @override
  State<StatefulWidget> createState() => _FixedSearchBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _FixedSearchBar extends State<FixedSearchBar> with AutoDisposeMixin {
  late final FocusNode _focusNode;
  late final TextEditingController _controller;
  late final Debouncer _debouncer;
  String _previousText = '';

  bool _isShowClear = false;
  bool _isSkipDebounce = false;

  @override
  void initState() {
    super.initState();
    _controller = autoDispose(widget.textController ?? TextEditingController());
    _focusNode = autoDispose(widget.focusNode ?? FocusNode());
    _debouncer = autoDispose(Debouncer());

    _previousText = _controller.text;
    _controller.addListener(_onTextChanged);
    _isShowClear = _controller.text.isNotEmpty;
  }

  void _onTextChanged() {
    final currentText = _controller.text;
    setState(() {
      _isShowClear = currentText.isNotEmpty;
    });

    if (!_isSkipDebounce) {
      if (_previousText != currentText) {
        _debouncer(() => _applySearchChanged(currentText));
      }
    } else {
      _applySearchChanged(currentText);
      _isSkipDebounce = false;
    }
  }

  void _applySearchChanged(String text) {
    if (mounted) {
      widget.onSearchChanged?.call(text);
      _previousText = text;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      scrolledUnderElevation: 0,
      elevation: 0,
      foregroundColor: context.theme.backgroundPrimaryBackgroundColor,
      backgroundColor: context.theme.backgroundPrimaryBackgroundColor,
      titleSpacing: 0,
      leading: _buildLeading(),
      title: _buildSearchBody(),
    );
  }

  Widget _buildLeading() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 16.ws),
        _buildBackButton(),
      ],
    );
  }

  Widget _buildBackButton() {
    return Material(
      color: context.theme.buttonSecondaryColor,
      borderRadius: BorderRadius.circular(20.rs),
      clipBehavior: Clip.antiAliasWithSaveLayer,
      child: InkWell(
        onTap: () {
          if (widget.onBackPressed != null) {
            widget.onBackPressed!();
          } else {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          }
        },
        child: Container(
          width: 40.ws,
          padding: EdgeInsets.symmetric(
            horizontal: 12.5.ws,
            vertical: 13.75.hs,
          ),
          height: 40.ws,
          child: ImageLoader.fromSvg(
            AppIcons.back,
            color: context.theme.textOnLightColor,
            width: 15.ws,
            height: 13.ws,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBody() {
    return Container(
      height: 40.hs,
      margin: EdgeInsets.symmetric(horizontal: 16.ws),
      padding: EdgeInsets.symmetric(horizontal: 12.ws),
      decoration: BoxDecoration(
        color: context.theme.surfaceSubBackgroundColor,
        borderRadius: BorderRadius.circular(8.rs),
        border: Border.all(color: context.theme.textOnLightColor),
      ),
      child: Row(
        children: [
          ImageLoader.fromSvg(
            AppIcons.search,
            color: context.theme.textOnLightColor,
            width: 13.ws,
            height: 13.ws,
          ),
          SizedBox(width: 8.ws),
          Expanded(child: _buildSearchTextField()),
          SizedBox(width: 8.ws),
          if (_isShowClear) _buildClearButton(),
        ],
      ),
    );
  }

  Widget _buildSearchTextField() {
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      cursorColor: context.theme.primaryColor,
      cursorHeight: 20.hs,
      style: textContentTextInButton,
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: textContentTextInButton.placeHolder,
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
    );
  }

  Widget _buildClearButton() {
    return SizedBox(
      height: 16.hs,
      width: 16.ws,
      child: InkWell(
        onTap: () {
          _isSkipDebounce = true;
          _controller.clear();
        },
        child: Icon(
          Icons.cancel,
          color: context.theme.utilityIconColor,
          size: 16.ws,
        ),
      ),
    );
  }
}
