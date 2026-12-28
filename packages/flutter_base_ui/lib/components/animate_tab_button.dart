// ============================================
// ANIMATED TAB BUTTON WIDGET
// ============================================

import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class AnimatedTabButton extends StatefulWidget {
  const AnimatedTabButton({
    required this.tabs,
    required this.selectedIndex,
    required this.onTabChanged,
    super.key,
    this.height = 50,
    this.selectedBackgroundColor,
    this.unselectedBackgroundColor,
    this.selectedTextColor,
    this.unselectedTextColor,
    this.animationDuration = const Duration(milliseconds: 250),
    this.animationCurve = Curves.easeInOut,
    this.enabled = true,
  });
  final List<String> tabs;
  final int selectedIndex;
  final void Function(int) onTabChanged;
  final double height;
  final Color? selectedBackgroundColor;
  final Color? unselectedBackgroundColor;
  final Color? selectedTextColor;
  final Color? unselectedTextColor;
  final Duration animationDuration;
  final Curve animationCurve;
  final bool enabled;

  @override
  State<AnimatedTabButton> createState() => _AnimatedTabButtonState();
}

class _AnimatedTabButtonState extends State<AnimatedTabButton> {
  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final effectiveSelectedBg =
        widget.selectedBackgroundColor ??
        theme.backgroundInvertedColorBackgroundColor;
    final effectiveUnselectedBg =
        widget.unselectedBackgroundColor ??
        theme.backgroundPrimaryBackgroundColor;
    final effectiveSelectedText =
        widget.selectedTextColor ?? theme.textOnDarkColor;
    final effectiveUnselectedText =
        widget.unselectedTextColor ?? theme.textTertiaryColor;

    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.5,
      child: Container(
        margin: EdgeInsets.zero,
        height: widget.height,
        decoration: BoxDecoration(
          color: effectiveUnselectedBg,
          borderRadius: BorderRadius.circular(widget.height / 2),
        ),
        child: Stack(
          children: [
            // Sliding Background
            AnimatedAlign(
              duration: widget.animationDuration,
              curve: widget.animationCurve,
              // From -1 (first tab) to 1 (last tab), in reading direction.
              alignment: AlignmentDirectional(
                widget.tabs.length < 2
                    ? 0
                    : 2 * widget.selectedIndex / (widget.tabs.length - 1) - 1,
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / widget.tabs.length,
                child: Container(
                  margin: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 4,
                  ),
                  decoration: BoxDecoration(
                    color: effectiveSelectedBg,
                    borderRadius: BorderRadius.circular(widget.height / 2),
                  ),
                ),
              ),
            ),

            // Tab Buttons
            Row(
              children: List.generate(widget.tabs.length, (index) {
                final isSelected = widget.selectedIndex == index;

                return Expanded(
                  child: GestureDetector(
                    onTap: widget.enabled
                        ? () => widget.onTabChanged(index)
                        : null, // Disable tap khi enabled = false
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      alignment: Alignment.center,
                      child: AnimatedDefaultTextStyle(
                        duration: widget.animationDuration,
                        curve: widget.animationCurve,
                        style: TextStyle(
                          color: isSelected
                              ? effectiveSelectedText
                              : effectiveUnselectedText,
                          fontSize: 16.ts,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                        child: Text(widget.tabs[index]),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
