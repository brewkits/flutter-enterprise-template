// debounce_throttle_widgets.dart
//
// Throttle/Debounce widgets - simplified version

import 'package:flutter/material.dart';

import 'package:flutter_base_core/utils/mixins/auto_dispose_mixin.dart';
import 'package:flutter_debounce_throttle/flutter_debounce_throttle.dart';

const _kDefaultThrottleDuration = Duration(milliseconds: 500);
const _kDefaultDebounceDuration = Duration(milliseconds: 300);

VoidCallback? _wrapThrottle(Throttler throttler, VoidCallback? callback) {
  if (callback == null) return null;
  return () => throttler(() => callback());
}

/// ThrottledWrapper: Wraps any callback with throttle (used by BaseButton).
class ThrottledWidget extends StatefulWidget {
  const ThrottledWidget({
    required this.onPressed,
    required this.builder,
    super.key,
    this.duration = _kDefaultThrottleDuration,
  });
  final VoidCallback? onPressed;
  final Duration duration;
  final Widget Function(BuildContext context, VoidCallback? throttledCallback)
  builder;

  @override
  State<ThrottledWidget> createState() => _ThrottledWidgetState();
}

class _ThrottledWidgetState extends State<ThrottledWidget>
    with AutoDisposeMixin {
  late final Throttler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = autoDispose(Throttler(duration: widget.duration));
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _wrapThrottle(_throttler, widget.onPressed));
  }
}

/// @deprecated Use [ThrottledWidget] instead. This is kept for backward compatibility.
@Deprecated('Use ThrottledWrapper instead')
typedef ThrottledBuilder = ThrottledWidget;

/// DebouncedWrapper: Wraps any callback with debounce.
class DebouncedWidget extends StatefulWidget {
  const DebouncedWidget({
    required this.onChanged,
    required this.builder,
    super.key,
    this.duration = _kDefaultDebounceDuration,
  });
  final void Function(String)? onChanged;
  final Duration duration;
  final Widget Function(
    BuildContext context,
    void Function(String)? debouncedCallback,
  )
  builder;

  @override
  State<DebouncedWidget> createState() => _DebouncedWidgetState();
}

class _DebouncedWidgetState extends State<DebouncedWidget>
    with AutoDisposeMixin {
  late final Debouncer _debouncer;

  @override
  void initState() {
    super.initState();
    _debouncer = autoDispose(Debouncer(duration: widget.duration));
  }

  void Function(String)? _wrapCallback(void Function(String)? callback) {
    if (callback == null) return null;
    return (String value) => _debouncer(() => callback(value));
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _wrapCallback(widget.onChanged));
  }
}

/// ThrottledInkWell: InkWell with ripple effect + throttle (500ms).
class ThrottledButton extends StatefulWidget {
  const ThrottledButton({
    required this.onTap,
    required this.child,
    super.key,
    this.onDoubleTap,
    this.onLongPress,
    this.duration = _kDefaultThrottleDuration,
    this.borderRadius,
    this.splashColor,
    this.highlightColor,
    this.splashFactory,
  });
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final Duration duration;
  final BorderRadius? borderRadius;
  final Color? splashColor;
  final Color? highlightColor;
  final InteractiveInkFeatureFactory? splashFactory;

  @override
  State<ThrottledButton> createState() => _ThrottledButtonState();
}

class _ThrottledButtonState extends State<ThrottledButton>
    with AutoDisposeMixin {
  late final Throttler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = autoDispose(Throttler(duration: widget.duration));
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _wrapThrottle(_throttler, widget.onTap),
      onDoubleTap: _wrapThrottle(_throttler, widget.onDoubleTap),
      onLongPress: _wrapThrottle(_throttler, widget.onLongPress),
      borderRadius: widget.borderRadius,
      splashColor: widget.splashColor,
      highlightColor: widget.highlightColor,
      splashFactory: widget.splashFactory,
      child: widget.child,
    );
  }
}

/// ThrottledGestureDetector: GestureDetector without ripple + throttle (500ms).
class ThrottledGestureDetector extends StatefulWidget {
  const ThrottledGestureDetector({
    required this.onTap,
    required this.child,
    super.key,
    this.duration = _kDefaultThrottleDuration,
    this.behavior = HitTestBehavior.opaque,
  });
  final VoidCallback? onTap;
  final Widget child;
  final Duration duration;
  final HitTestBehavior behavior;

  @override
  State<ThrottledGestureDetector> createState() =>
      _ThrottledGestureDetectorState();
}

class _ThrottledGestureDetectorState extends State<ThrottledGestureDetector>
    with AutoDisposeMixin {
  late final Throttler _throttler;

  @override
  void initState() {
    super.initState();
    _throttler = autoDispose(Throttler(duration: widget.duration));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTap: _wrapThrottle(_throttler, widget.onTap),
      child: widget.child,
    );
  }
}

/// DebouncedTextField: TextField with built-in debounce (300ms).
class DebouncedTextField extends StatefulWidget {
  const DebouncedTextField({
    super.key,
    this.onChanged,
    this.duration = _kDefaultDebounceDuration,
    this.controller,
    this.focusNode,
    this.initialValue,
    this.decoration,
    this.keyboardType,
    this.textInputAction,
    this.style,
    this.textAlign = TextAlign.start,
    this.autofocus = false,
    this.obscureText = false,
    this.enabled = true,
    this.maxLines = 1,
    this.maxLength,
    this.onSubmitted,
    this.onEditingComplete,
  }) : assert(
         controller == null || initialValue == null,
         'Cannot provide both controller and initialValue',
       );
  final void Function(String)? onChanged;
  final Duration duration;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? initialValue;
  final InputDecoration? decoration;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextStyle? style;
  final TextAlign textAlign;
  final bool autofocus;
  final bool obscureText;
  final bool enabled;
  final int? maxLines;
  final int? maxLength;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;

  @override
  State<DebouncedTextField> createState() => _DebouncedTextFieldState();
}

class _DebouncedTextFieldState extends State<DebouncedTextField>
    with AutoDisposeMixin {
  late final TextEditingController _controller;
  late final Debouncer _debouncer;
  String _previousValue = '';

  @override
  void initState() {
    super.initState();
    _controller = widget.controller != null
        ? widget.controller!
        : autoDispose(TextEditingController(text: widget.initialValue));

    _previousValue = _controller.text;
    _debouncer = autoDispose(Debouncer(duration: widget.duration));
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    // The caller's controller lives on and would call back into a field that
    // is gone.
    _controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final currentValue = _controller.text;
    // Typed back to what was reported last: nothing to report any more.
    if (currentValue == _previousValue) return _debouncer.cancel();
    if (widget.onChanged != null) {
      _debouncer(() {
        _previousValue = currentValue;
        widget.onChanged?.call(currentValue);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: widget.focusNode,
      decoration: widget.decoration,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      style: widget.style,
      textAlign: widget.textAlign,
      autofocus: widget.autofocus,
      obscureText: widget.obscureText,
      enableSuggestions: !widget.obscureText,
      autocorrect: !widget.obscureText,
      enabled: widget.enabled,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      onSubmitted: widget.onSubmitted,
      onEditingComplete: widget.onEditingComplete,
    );
  }
}

/// DebouncedTextController: TextField controller with debounce (300ms).
class DebouncedTextController {
  DebouncedTextController({
    required this.onChanged,
    this.duration = _kDefaultDebounceDuration,
    TextEditingController? controller,
    String? initialValue,
  }) : assert(
         controller == null || initialValue == null,
         'Cannot provide both controller and initialValue',
       ),
       textController =
           controller ?? TextEditingController(text: initialValue) {
    _previousValue = textController.text;
    _debouncer = Debouncer(duration: duration);
    textController.addListener(_onTextChanged);
  }

  final TextEditingController textController;
  final void Function(String value) onChanged;
  final Duration duration;

  late final Debouncer _debouncer;
  String _previousValue = '';

  void _onTextChanged() {
    final currentValue = textController.text;
    if (currentValue == _previousValue) return _debouncer.cancel();
    _debouncer(() {
      _previousValue = currentValue;
      onChanged(currentValue);
    });
  }

  String get text => textController.text;

  void setText(String value, {bool triggerCallback = false}) {
    _debouncer.cancel();
    _previousValue = value;
    textController.text = value;
    if (triggerCallback) {
      onChanged(value);
    }
  }

  void clear({bool triggerCallback = true}) {
    setText('', triggerCallback: triggerCallback);
  }

  void cancel() {
    _debouncer.cancel();
  }

  void dispose() {
    textController.removeListener(_onTextChanged);
    textController.dispose();
    _debouncer.cancel();
  }
}

/// AsyncThrottledBuilder: Wraps async callback with loading state and error handling.
class AsyncThrottledBuilder extends StatefulWidget {
  const AsyncThrottledBuilder({
    required this.onPressed,
    required this.builder,
    super.key,
    this.onError,
    this.onSuccess,
    this.maxDuration,
  });
  final Future<void> Function()? onPressed;
  final void Function(Object error, StackTrace stackTrace)? onError;
  final VoidCallback? onSuccess;
  final Duration? maxDuration;
  final Widget Function(
    BuildContext context,
    VoidCallback? callback,
    bool isLoading,
  )
  builder;

  @override
  State<AsyncThrottledBuilder> createState() => _AsyncThrottledBuilderState();
}

class _AsyncThrottledBuilderState extends State<AsyncThrottledBuilder> {
  bool _isLoading = false;

  Future<void> _handlePressed() async {
    if (_isLoading || widget.onPressed == null) return;

    setState(() => _isLoading = true);

    try {
      await widget.onPressed!();
      widget.onSuccess?.call();
    } on Exception catch (error, stackTrace) {
      widget.onError?.call(error, stackTrace);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      widget.onPressed == null ? null : _handlePressed,
      _isLoading,
    );
  }
}
