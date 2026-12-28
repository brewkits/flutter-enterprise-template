import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

class InputTextField extends StatefulWidget {
  const InputTextField({
    required this.controller,
    super.key,
    this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.autovalidateMode,
    this.suffixIcon,
    this.prefixIcon,
    this.enabledBorder,
    this.focusedBorder,
    this.errorBorder,
    this.focusedErrorBorder,
    this.style,
    this.title,
    this.hintText,
    this.hintStyle,
    this.contentPadding,
    this.showValidatorIcon = false,
    this.showEmptyValidatorIcon = false,
    this.onValidatorIconShowed,
    this.backgroundColor,
    this.filledBackGroundColor = true,
    this.focusNode,
    this.textInputAction,
    this.onFieldSubmitted,
    this.onChanged,
  });
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final AutovalidateMode? autovalidateMode;
  final OutlineInputBorder? enabledBorder;
  final OutlineInputBorder? focusedBorder;
  final OutlineInputBorder? errorBorder;
  final OutlineInputBorder? focusedErrorBorder;
  final TextStyle? style;
  final String? hintText;
  final TextStyle? hintStyle;
  final EdgeInsetsGeometry? contentPadding;
  final void Function(String)? onChanged;

  final Color? backgroundColor;

  /// If true the decoration's container is filled with [backgroundColor].
  final bool filledBackGroundColor;

  // if set obscureText = true, suffixIcon will not show and it will be show Obscured icon
  // else suffixIcon will be show
  final Widget? suffixIcon;

  /// Leading icon inside the field, e.g. a mail or lock icon.
  final Widget? prefixIcon;

  // use for show Validator icon
  final bool showValidatorIcon;

  // use for show empty Validator icon when validator value null
  final bool showEmptyValidatorIcon;

  // function use for check Validator Icon show or not
  final Function(bool isValidatorIconShowed)? onValidatorIconShowed;

  // Focus and input action handling
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final void Function(String)? onFieldSubmitted;

  final String? title;

  @override
  State<InputTextField> createState() => _InputTextFieldState();
}

class _InputTextFieldState extends State<InputTextField> {
  final _errorTextNotifier = ValueNotifier<String?>(null);
  late bool _isTextObscured;

  @override
  void initState() {
    super.initState();
    _isTextObscured = widget.obscureText;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _errorTextNotifier,
      builder: (context, errorMessage, child) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.title?.isNotEmpty ?? false)
            _buildTitle(widget.title ?? ''),
          Row(
            children: [
              Expanded(child: _buildInputText()),
              if (widget.showValidatorIcon)
                _buildIconValidator(errorMessage?.isEmpty),
            ],
          ),
          if (errorMessage?.isNotEmpty ?? false)
            _buildErrorMessage(errorMessage ?? ''),
        ],
      ),
    );
  }

  Widget _buildTitle(String title) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Excluded from semantics: _buildInputText wraps the field in
        // Semantics(label: title), so leaving this visible Text in the tree
        // makes a screen reader read the title twice — once as loose text and
        // again as the field's name.
        ExcludeSemantics(child: Text(title, style: _titleStyle)),
        SizedBox(height: 8.hs),
      ],
    );
  }

  Widget _buildInputText() {
    final title = widget.title;
    final needsExplicitName = title != null && title.isNotEmpty;

    // Only name the field explicitly when a title is drawn outside the
    // decoration. Flutter already surfaces InputDecoration.hintText as the
    // field's accessible name, so wrapping it in Semantics(label: hintText)
    // produced a second, identical text-field node — a plain
    // TextField(hintText: 'Search') yields one node where this widget yielded
    // two.
    final field = _buildTextFormField();
    if (!needsExplicitName) return field;
    return Semantics(textField: true, label: title, child: field);
  }

  Widget _buildTextFormField() {
    return TextFormField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        keyboardType: widget.keyboardType,
        obscureText: _isTextObscured,
        // By the field's purpose, not by what the eye icon shows: a keyboard
        // must not learn a password while it is visible.
        enableSuggestions: !widget.obscureText,
        autocorrect: !widget.obscureText,
        autovalidateMode: widget.autovalidateMode,
        textInputAction: widget.textInputAction,
        onFieldSubmitted: widget.onFieldSubmitted,
        style: widget.style ?? defaultTextStyle,
        onChanged: widget.onChanged,
        validator: (value) {
          final errorMessage = widget.validator?.call(value);
          // Schedule the notifier update post-frame to avoid calling
          // setState() inside a build phase (triggered by autovalidateMode).
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _errorTextNotifier.value = errorMessage ?? '';
            widget.onValidatorIconShowed?.call(widget.showValidatorIcon);
          });
          return errorMessage;
        },
        // Borders, fill and padding come from the app's InputDecorationTheme
        // unless a caller overrides them.
        decoration: InputDecoration(
          fillColor: widget.backgroundColor,
          filled: widget.filledBackGroundColor,
          enabledBorder: widget.enabledBorder,
          hintText: widget.hintText,
          hintStyle: widget.hintStyle,
          contentPadding: widget.contentPadding,
          isDense: true,
          focusedBorder: widget.focusedBorder,
          errorBorder: widget.errorBorder,
          focusedErrorBorder: widget.focusedErrorBorder,
          errorStyle: const TextStyle(height: 0, fontSize: 0),
          prefixIcon: widget.prefixIcon,
          suffixIcon: _buildObscureIcon(),
          suffixIconConstraints: widget.obscureText
              ? null
              : BoxConstraints(maxHeight: 40.hs, maxWidth: 44.ws),
      ),
    );
  }

  Widget? _buildObscureIcon() {
    if (widget.obscureText) {
      // 48 x 48, the smallest target a finger hits reliably.
      return IconButton(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        tooltip: _isTextObscured ? language.showPassword : language.hidePassword,
        icon: Icon(
          _isTextObscured
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          color: context.theme.textTertiaryColor,
          size: 20,
        ),
        onPressed: () => setState(() => _isTextObscured = !_isTextObscured),
      );
    }
    return widget.suffixIcon;
  }

  Widget _buildIconValidator(bool? isVerified) {
    final icon = switch (isVerified) {
      true => AppIcons.circleCheck,
      false => AppIcons.circleExclamation,
      null => null,
    };

    return icon != null
        ? Padding(
            padding: EdgeInsetsDirectional.only(start: 8.ws),
            child: ImageLoader.fromSvg(icon, height: 20.ws, width: 20.ws),
          )
        : widget.showEmptyValidatorIcon
        ? SizedBox(width: 28.ws)
        : const SizedBox();
  }

  Widget _buildErrorMessage(String errorMessage) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 8.hs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ImageLoader.fromSvg(
              AppIcons.messageFailed,
              width: 16.ws,
              height: 16.ws,
            ),
            SizedBox(width: 4.ws),
            Expanded(
              // Excluded from semantics: the validator also returns this
              // string to TextFormField, so InputDecoration emits its own
              // errorText node for it (kept in the tree, merely styled to
              // zero size by errorStyle below). That node sits with the
              // field, which is where a screen reader should meet the error,
              // so this visible copy would only announce it a second time.
              child: ExcludeSemantics(
                child: Text(
                  errorMessage,
                  style: textContentSmall.severityNegativeColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  TextStyle get defaultTextStyle =>
      textContentTextInButton.copyWith(color: context.theme.textPrimaryTextColor);

  TextStyle get _titleStyle => textContentCaption.copyWith(
    fontWeight: FontWeight.w500,
    color: context.theme.textSecondaryTextColor,
  );

  @override
  void dispose() {
    _errorTextNotifier.dispose();
    super.dispose();
  }
}
