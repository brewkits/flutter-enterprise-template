// common_widget/search/base_search_view.dart

import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_core/utils/mixins/auto_dispose_mixin.dart';
import 'package:flutter_base_ui/components/debounce_throttle/timer_controller.dart';
import 'package:flutter_base_ui/components/search/base_search_view_controller.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// A search input widget that animates between a compact button-like state
/// and an expanded state, aligned to the end (right).
class BaseSearchView extends StatefulWidget {
  const BaseSearchView({
    required this.onSearchChanged,
    super.key,
    this.debounceDuration = const Duration(milliseconds: 300),
    this.hintText,
    this.initialValue,
    this.height = 40.0,
    this.expandedWidth,
    this.textController,
    this.viewController,
    this.onTap,
    this.focusNode,
  });
  final void Function(String) onSearchChanged;
  final Duration debounceDuration;
  final String? hintText;
  final String? initialValue;
  final double height;
  final double? expandedWidth;
  final TextEditingController? textController;
  final BaseSearchViewController? viewController;
  final VoidCallback? onTap;
  final FocusNode? focusNode;

  @override
  State<BaseSearchView> createState() => _BaseSearchViewState();
}

class _BaseSearchViewState extends State<BaseSearchView> with AutoDisposeMixin {
  late final FocusNode _focusNode;
  late final bool _isExternalFocusNode;
  late final TextEditingController _controller;
  late final bool _isExternalController;
  bool _hasFocus = false;
  late final Debouncer _debouncer;
  bool _isExpanded = false;
  String _previousText = '';

  // Cached result of _calculateButtonWidth — recomputed only when hintText changes.
  double? _cachedCollapsedWidth;
  String? _cachedHintText;

  @override
  void initState() {
    super.initState();
    _isExternalController = widget.textController != null;
    _controller = _isExternalController
        ? widget.textController!
        : autoDispose(TextEditingController(text: widget.initialValue));

    _isExternalFocusNode = widget.focusNode != null;
    _focusNode = _isExternalFocusNode
        ? widget.focusNode!
        : autoDispose(FocusNode());

    _debouncer = autoDispose(Debouncer(duration: widget.debounceDuration));

    _previousText = _controller.text;
    _focusNode.addListener(_onFocusChanged);
    _controller.addListener(_onTextChanged);

    // Start collapsed unless there's initial text
    _isExpanded = _controller.text.isNotEmpty;
    _hasFocus = _focusNode.hasFocus;
    widget.viewController?.addListener(_onViewControllerChanged);
  }

  void _onViewControllerChanged() {
    final shouldExpand = widget.viewController?.isExpanded ?? false;
    if (shouldExpand != _isExpanded) {
      if (shouldExpand) {
        expand();
      } else {
        collapse();
      }
    }
  }

  @override
  void dispose() {
    widget.viewController?.removeListener(_onViewControllerChanged);
    _focusNode.removeListener(_onFocusChanged);
    _controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    final currentlyHasFocus = _focusNode.hasFocus;
    if (currentlyHasFocus != _hasFocus) {
      setState(() {
        _hasFocus = currentlyHasFocus;
        // Only auto-expand on focus, don't auto-collapse when losing focus
        if (_hasFocus) {
          _isExpanded = true;
        }
      });
      // Don't trigger search when just gaining focus
    }
  }

  void _onTextChanged() {
    // Auto-expand when typing, and trigger rebuild to show/hide clear button
    if (_controller.text.isNotEmpty && !_isExpanded) {
      setState(() {
        _isExpanded = true;
      });
    } else if (_isExpanded) {
      // Trigger rebuild to update clear button visibility when text changes
      setState(() {});
    }
    // Only trigger search when text actually changes
    _startDebounce();
  }

  void _startDebounce() {
    final text = _controller.text;
    // Only debounce when the text has actually changed — prevents redundant
    // onSearchChanged calls (and downstream API requests) when the controller
    // fires a notification without a content change.
    if (text == _previousText) return;
    _debouncer(() {
      if (mounted) {
        widget.onSearchChanged(text);
        _previousText = text;
      }
    });
  }

  void _clearTextAndCollapse() {
    _controller.clear();
    collapse();
  }

  void collapse() {
    _focusNode.unfocus();
    setState(() {
      _isExpanded = false;
    });
    // Sync with ViewController to keep state consistent
    if (widget.viewController?.isExpanded ?? false) {
      widget.viewController?.collapse();
    }
  }

  void expand() {
    if (!_isExpanded) {
      setState(() {
        _isExpanded = true;
      });
      // Sync with ViewController to keep state consistent
      if (!(widget.viewController?.isExpanded ?? true)) {
        widget.viewController?.expand();
      }
      Future.delayed(const Duration(milliseconds: 50), () {
        if (mounted) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  void _requestFocusAndExpand() {
    // Call onTap callback if provided (for ViewController), otherwise expand directly
    if (widget.onTap != null) {
      widget.onTap!.call();
    } else {
      expand();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final hasText = _controller.text.isNotEmpty;

    // Measure button width for collapsed state
    final collapsedWidth = _calculateButtonWidth(context);

    const animationDuration = Duration(milliseconds: 350);
    final effectiveHintText = widget.hintText ?? language.searchViewText;

    return LayoutBuilder(
      builder: (context, constraints) {
        // expandedWidth wins when supplied; otherwise fill the slot. Falling
        // back to collapsedWidth on an unbounded slot matters: this view can
        // expand itself (it starts open when it has initial text), and in an
        // unbounded Row slot — the collapsed SearchAppBar layout — taking
        // constraints.maxWidth would set width: Infinity and assert during
        // layout.
        final double targetWidth;
        if (!_isExpanded) {
          targetWidth = collapsedWidth;
        } else {
          targetWidth =
              widget.expandedWidth ??
              (constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : collapsedWidth);
        }

        return Align(
          alignment: AlignmentDirectional.centerEnd,
          // Use AnimatedContainer for smooth width animation
          child: AnimatedContainer(
            duration: animationDuration,
            curve: Curves.easeInOut,
            width: targetWidth,
            height: widget.height.hs,
            decoration: BoxDecoration(
              color: theme.buttonSecondaryColor,
              borderRadius: BorderRadius.circular(8.rs),
              border: _isExpanded
                  ? Border.all(color: theme.textOnLightColor)
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isExpanded ? null : _requestFocusAndExpand,
                borderRadius: BorderRadius.circular(8.rs),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.ws),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Icon (always visible)
                      ImageLoader.fromSvg(
                        AppIcons.search,
                        color: _isExpanded
                            ? theme.textSecondaryTextColor
                            : theme.textOnLightColor,
                        width: 20.rs,
                        height: 20.hs,
                      ),
                      SizedBox(width: 8.ws),

                      // Animated content area
                      Expanded(
                        child: _isExpanded
                            ? TextField(
                                controller: _controller,
                                focusNode: _focusNode,
                                cursorColor: theme.primaryColor,
                                cursorHeight: 20.hs,
                                style: textContentBody.textPrimaryTextColor
                                    .copyWith(fontSize: 20.ts),
                                decoration: InputDecoration(
                                  hintText: effectiveHintText,
                                  hintStyle: textContentBody.textInputColor
                                      .copyWith(fontSize: 20.ts),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              )
                            : Text(
                                effectiveHintText,
                                style: textContentBody.textOnLightColor
                                    .copyWith(fontSize: 20.ts),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),

                      // Clear button (only when expanded and has text)
                      if (_isExpanded)
                        SizedBox(
                          width: 28.ws, // Fixed width to prevent layout shift
                          height: 28.hs,
                          child: AnimatedOpacity(
                            opacity: hasText ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 150),
                            child: IgnorePointer(
                              ignoring: !hasText,
                              child: InkWell(
                                onTap: _clearTextAndCollapse,
                                customBorder: const CircleBorder(),
                                child: Center(
                                  child: Icon(
                                    Icons.cancel,
                                    color: theme.utilityIconColor,
                                    size: 20.rs,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Calculates the collapsed button width, caching the result so that
  /// [TextPainter.layout] is only called when [hintText] changes — not on
  /// every frame.
  double _calculateButtonWidth(BuildContext context) {
    final effectiveHintText = widget.hintText ?? language.searchViewText;

    if (_cachedCollapsedWidth != null && _cachedHintText == effectiveHintText) {
      return _cachedCollapsedWidth!;
    }

    // Approximate calculation:
    // Icon (20) + Spacing (8+16ws) + Text width + Horizontal padding (12ws * 2)
    final textPainter = TextPainter(
      text: TextSpan(text: effectiveHintText, style: textContentTextInButton),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();

    _cachedHintText = effectiveHintText;
    _cachedCollapsedWidth = 20.rs + 16.ws + textPainter.width + (12.ws * 2);
    return _cachedCollapsedWidth!;
  }
}
