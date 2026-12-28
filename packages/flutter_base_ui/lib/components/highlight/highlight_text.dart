import 'package:flutter/material.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class HighlightText extends StatelessWidget {
  const HighlightText({
    required this.text,
    required this.textStyle,
    super.key,
    this.keyword,
    this.highlightTextStyle,
    this.highlightBackgroundColor,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  });
  final String text;
  final String? keyword;
  final TextStyle textStyle;
  final TextStyle? highlightTextStyle;
  final Color? highlightBackgroundColor;
  final int? maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    final finalHighlightBackgroundColor =
        highlightBackgroundColor ?? context.theme.utilityInfoBackgroundColor;
    return _buildHighlightText(
      text: text,
      keyword: keyword ?? '',
      textStyle: textStyle,
      highlightTextStyle: highlightTextStyle ?? textStyle,
      highlightBackgroundColor: finalHighlightBackgroundColor,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  Widget _buildHighlightText({
    required String text,
    required String keyword,
    required TextOverflow overflow,
    TextStyle? textStyle,
    TextStyle? highlightTextStyle,
    Color? highlightBackgroundColor,
    int? maxLines,
  }) {
    if (keyword.isEmpty) {
      return Text(text, style: textStyle, maxLines: maxLines, overflow: overflow);
    }

    final finalHighlightStyle =
        (highlightTextStyle ?? textStyle ?? const TextStyle()).copyWith(
          backgroundColor: highlightBackgroundColor,
        );
    // Matched in the text itself: a lower-case copy can have another length
    // ('İ' becomes two characters), and its positions then point elsewhere.
    final spans = <TextSpan>[];
    text.splitMapJoin(
      RegExp(RegExp.escape(keyword), caseSensitive: false, unicode: true),
      onMatch: (match) {
        spans.add(TextSpan(text: match[0], style: finalHighlightStyle));
        return '';
      },
      onNonMatch: (rest) {
        if (rest.isNotEmpty) spans.add(TextSpan(text: rest));
        return '';
      },
    );

    // Text.rich, not RichText: it follows the user's text size.
    return Text.rich(
      TextSpan(children: spans),
      style: textStyle,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
