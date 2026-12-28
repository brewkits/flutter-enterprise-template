import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/telemetry/event_loop_watchdog.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_test/flutter_test.dart';

class _Levels extends LogTree {
  final levels = <LogLevel>[];

  @override
  void log(LogLevel level, dynamic message,
      {DateTime? time, Object? error, StackTrace? stackTrace, String name = ''}) {
    if ('$message'.startsWith('EventLoopWatchdog')) levels.add(level);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a blocked main thread is reported, by how long it was blocked', () async {
    final tree = _Levels();
    Log.plant(tree);
    addTearDown(() => Log.uproot(tree));
    final watchdog = EventLoopWatchdog(
      interval: const Duration(milliseconds: 20),
      jankThreshold: const Duration(milliseconds: 150),
      freezeThreshold: const Duration(milliseconds: 600),
    )
      ..start()
      ..start();
    addTearDown(watchdog.stop);

    Future<void> block(int ms) async {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final busy = Stopwatch()..start();
      while (busy.elapsedMilliseconds < ms) {}
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }

    await block(300);
    expect(tree.levels, [LogLevel.warning]);
    await block(800);
    expect(tree.levels, [LogLevel.warning, LogLevel.error]);

    watchdog.stop();
    await block(300);
    expect(tree.levels, hasLength(2));
  });
}
