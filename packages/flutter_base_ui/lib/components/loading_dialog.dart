import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

/// A custom loading dialog widget with animated bars.
/// based on Web's "Line Scale" loading animation.
/// <div><div class="h-[54px] w-[6px] m-[3px] inline-block animate-[line-scale_540ms_linear_480ms_infinite] rounded-full bg-vars-ronchi"></div><div class="h-[54px] w-[6px] m-[3px] inline-block animate-[line-scale_1150ms_linear_-150ms_infinite] rounded-full bg-vars-primary"></div><div class="h-[54px] w-[6px] m-[3px] inline-block animate-[line-scale_770ms_linear_40ms_infinite] rounded-full bg-vars-danger"></div><div class="h-[54px] w-[6px] m-[3px] inline-block animate-[line-scale_610ms_linear_120ms_infinite] rounded-full bg-vars-success"></div></div>
class LoadingDialog extends StatelessWidget {
  const LoadingDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: language.loading,
      liveRegion: true,
      child: Center(
        child: LineScaleLoader(
          barCount: 4,
          barWidth: 6,
          barHeight: 54,
          barSpacing: 3,
          colors: [
            context.theme.severityWarningColor, // ronchi
            context.theme.primaryColor, // primary
            context.theme.utilityNegativeColor, // danger
            context.theme.severityPositiveColor, // success
          ],
          durations: const [
            540, // ms
            1150,
            770,
            610,
          ],
          delays: const [
            480, // ms
            -150,
            40,
            120,
          ],
        ),
      ),
    );
  }
}

class LineScaleLoader extends StatelessWidget {
  const LineScaleLoader({
    required this.barCount,
    required this.barWidth,
    required this.barHeight,
    required this.barSpacing,
    required this.colors,
    required this.durations,
    required this.delays,
    super.key,
  });
  final int barCount;
  final double barWidth;
  final double barHeight;
  final double barSpacing;
  final List<Color> colors;
  final List<int> durations;
  final List<int> delays;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(barCount, (index) {
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: barSpacing),
          child: _AnimatedBar(
            width: barWidth,
            height: barHeight,
            color: colors[index % colors.length],
            duration: Duration(
              milliseconds: durations[index % durations.length],
            ),
            delay: Duration(milliseconds: delays[index % delays.length]),
          ),
        );
      }),
    );
  }
}

class _AnimatedBar extends StatefulWidget {
  const _AnimatedBar({
    required this.width,
    required this.height,
    required this.color,
    required this.duration,
    required this.delay,
  });
  final double width;
  final double height;
  final Color color;
  final Duration duration;
  final Duration delay;

  @override
  State<_AnimatedBar> createState() => _AnimatedBarState();
}

class _AnimatedBarState extends State<_AnimatedBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: widget.duration, vsync: this);

    _animation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1,
          end: 0.5,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.5,
          end: 1,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_controller);

    // Handle delay
    if (widget.delay.inMilliseconds >= 0) {
      Future.delayed(widget.delay, () {
        if (mounted) {
          _controller.repeat();
        }
      });
    } else {
      // Negative delay means starting at a different point in the animation
      final progress =
          widget.delay.inMilliseconds.abs() / widget.duration.inMilliseconds;
      _controller.value = progress % 1.0;
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height * _animation.value,
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(widget.width / 2),
          ),
        );
      },
    );
  }
}
