import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_ui/components/shimmer/shimmer_placeholder.dart';

typedef LibraryLoader = Future<void> Function();
typedef WidgetBuilder = Widget Function();

/// A widget that loads a library asynchronously before rendering.
///
/// This is the foundation for Flutter "Deferred Components", allowing
/// us to split the app into smaller chunks and load features on-demand.
class DeferredWidget extends StatefulWidget {
  const DeferredWidget({
    required this.loader,
    required this.builder,
    this.placeholder,
    super.key,
  });

  /// The library loader (e.g. `() => feature_module.loadLibrary()`).
  final LibraryLoader loader;

  /// Builder for the widget once the library is loaded.
  final WidgetBuilder builder;

  /// Optional placeholder shown while loading.
  final Widget? placeholder;

  @override
  State<DeferredWidget> createState() => _DeferredWidgetState();
}

class _DeferredWidgetState extends State<DeferredWidget> {
  bool _isLoaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await widget.loader();
      if (mounted) {
        setState(() {
          _isLoaded = true;
        });
      }
    } on Exception catch (e, stack) {
      Log.e('DeferredWidget: library failed to load', error: e, stackTrace: stack);
      if (mounted) {
        setState(() {
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoaded) return widget.builder();

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(height: 8),
            // The error itself goes to the log; it means nothing to a user.
            Text(language.moduleLoadFailed, textAlign: TextAlign.center),
            TextButton(onPressed: _load, child: Text(language.retry)),
          ],
        ),
      );
    }

    return widget.placeholder ?? const ShimmerPlaceholder();
  }
}
