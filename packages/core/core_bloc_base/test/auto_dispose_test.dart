import 'dart:async';

import 'package:core_bloc_base/mixins/auto_dispose_mixin.dart';
import 'package:core_bloc_base/mixins/cubit_auto_dispose_mixin.dart';
import 'package:core_bloc_base/mixins/disposable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _Counter extends Cubit<int> with CubitAutoDisposeMixin<int> {
  _Counter() : super(0);
}

class _Resource implements Disposable {
  bool disposed = false;
  @override
  void dispose() => disposed = true;
}

/// Has a cancel() but implements nothing: found by name.
class _Cancellable {
  bool cancelled = false;
  void cancel() => cancelled = true;
}

class _Broken implements Disposable {
  @override
  void dispose() => throw StateError('already disposed');
}

class _Page extends StatefulWidget {
  const _Page({required this.register});
  final void Function(_PageState state) register;
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> with AutoDisposeMixin<_Page> {
  @override
  void initState() {
    super.initState();
    widget.register(this);
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  group('CubitAutoDisposeMixin', () {
    test('close() releases every kind of resource it was given', () async {
      final cubit = _Counter();
      final controller = StreamController<int>();
      final source = StreamController<int>();
      cubit.autoDispose(source.stream.listen((_) {}));
      final timer = cubit.autoDispose(Timer(const Duration(days: 1), () {}));
      final resource = cubit.autoDispose(_Resource());
      final cancellable = cubit.autoDispose(_Cancellable());
      final child = cubit.autoDispose(_Counter());
      cubit.autoDispose(controller.sink);

      await cubit.close();

      expect(cubit.isClosed, isTrue);
      expect(timer.isActive, isFalse);
      expect(resource.disposed, isTrue);
      expect(cancellable.cancelled, isTrue);
      expect(child.isClosed, isTrue);
      expect(controller.isClosed, isTrue);
      expect(source.hasListener, isFalse, reason: 'subscription cancelled');
    });

    test('one resource that throws an Error does not stop the rest, nor the close', () async {
      final cubit = _Counter();
      cubit.autoDispose(_Broken());
      final timer = cubit.autoDispose(Timer(const Duration(days: 1), () {}));

      await cubit.close();

      expect(timer.isActive, isFalse);
      expect(cubit.isClosed, isTrue);
    });
  });

  group('AutoDisposeMixin', () {
    testWidgets('dispose() releases what the page registered, even after one fails', (tester) async {
      late Timer timer;
      late ValueNotifier<int> notifier;
      await tester.pumpWidget(_Page(register: (state) {
        state.autoDispose(_Broken());
        timer = state.autoDispose(Timer(const Duration(days: 1), () {}));
        notifier = state.autoDispose(ValueNotifier<int>(0));
      }));

      await tester.pumpWidget(const SizedBox()); // the page goes away

      // The failure is still reported (an assert, in debug) - after
      // everything else was released.
      expect(tester.takeException(), isAssertionError);
      expect(timer.isActive, isFalse);
      expect(() => notifier.addListener(() {}), throwsFlutterError, reason: 'disposed');
    });
  });
}
