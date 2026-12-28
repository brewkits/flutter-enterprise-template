import 'package:core_utils/count_down_timer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('counts down to the end, and a new start counts again', (tester) async {
    final ticks = <int>[];
    final timer = CountDownTimer(startValue: 2, onTick: ticks.add)..start();
    await tester.pump(const Duration(seconds: 5));
    expect(ticks, [2, 1, 0]);

    timer.start(); // "Resend OTP"
    await tester.pump(const Duration(seconds: 5));
    expect(ticks, [2, 1, 0, 2, 1, 0]);
    timer.dispose();
  });

  testWidgets('time in the background counts, also with ticks shorter than a second', (tester) async {
    final ticks = <int>[];
    final timer = CountDownTimer(
      startValue: 1000,
      duration: const Duration(milliseconds: 20),
      onTick: ticks.add,
    )..start();
    timer.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    timer.didChangeAppLifecycleState(AppLifecycleState.inactive);
    timer.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 20));
    expect(ticks.single, lessThanOrEqualTo(995));
    timer.dispose();
  });

  testWidgets('run out in the background: says so on return', (tester) async {
    final ticks = <int>[];
    final timer = CountDownTimer(startValue: 2, duration: const Duration(milliseconds: 10), onTick: ticks.add)
      ..start()
      ..didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    timer.didChangeAppLifecycleState(AppLifecycleState.resumed);
    expect(ticks, [0]);
  });
}
