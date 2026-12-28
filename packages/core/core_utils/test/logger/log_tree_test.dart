import 'package:core_domain/logging/core_log.dart';
import 'package:core_utils/log_util.dart';
import 'package:core_utils/logger/log_level.dart';
import 'package:core_utils/logger/log_tree.dart';
import 'package:core_utils/logger/pii_redacting_tree.dart';
import 'package:flutter_test/flutter_test.dart';

/// Recording tree for testing — captures all log calls with their level.
class RecordingTree extends LogTree {
  final List<String> logs = [];

  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    logs.add('${level.name}/$message');
  }
}

/// Captures what a [CrashlyticsLogTree] forwards to its external sink.
class RecordingSink implements LogSink {
  final List<String> breadcrumbs = [];

  @override
  void onBreadcrumb(String message, {String category = 'log'}) {
    breadcrumbs.add('$category/$message');
  }

  @override
  void onError(Object? error, StackTrace? stackTrace, {required String message}) {}
}

/// A second distinct tree class for multi-tree broadcast tests.
class SecondRecordingTree extends LogTree {
  final List<String> logs = [];

  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    logs.add('${level.name}/$message');
  }
}

/// A tree that throws on every log call — for fail-safe testing.
class ThrowingTree extends LogTree {
  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {
    throw Exception('Tree exploded');
  }
}

void main() {
  group('LogLevel', () {
    test('has correct ordering', () {
      expect(LogLevel.debug.value, 0);
      expect(LogLevel.info.value, 1);
      expect(LogLevel.warning.value, 2);
      expect(LogLevel.error.value, 3);
    });

    test('debug < info < warning < error', () {
      expect(LogLevel.debug.compareTo(LogLevel.info), lessThan(0));
      expect(LogLevel.info.compareTo(LogLevel.warning), lessThan(0));
      expect(LogLevel.warning.compareTo(LogLevel.error), lessThan(0));
    });

    test('has all required values', () {
      expect(LogLevel.values.length, 4);
    });
  });

  group('Log tree pattern', () {
    late RecordingTree tree;

    setUp(() {
      Log.uprootAll();
      tree = RecordingTree();
      Log.plant(tree);
    });

    tearDown(Log.uprootAll);

    test('planted tree receives debug logs', () {
      Log.d('hello');
      expect(tree.logs, ['debug/hello']);
    });

    test('planted tree receives all log levels', () {
      Log.d('debug msg');
      Log.i('info msg');
      Log.w('warn msg');
      Log.e('error msg');
      expect(tree.logs, [
        'debug/debug msg',
        'info/info msg',
        'warning/warn msg',
        'error/error msg',
      ]);
    });

    test('no trees means no crash', () {
      Log.uprootAll();
      Log.e('silent', error: Exception('boom'));
      expect(tree.logs, isEmpty);
    });

    test('multiple trees each receive the log', () {
      final tree2 = SecondRecordingTree();
      Log.plant(tree2);

      Log.d('broadcast');
      expect(tree.logs, ['debug/broadcast']);
      expect(tree2.logs, ['debug/broadcast']);
    });

    test('planting a duplicate tree class is idempotent', () {
      Log.plant(RecordingTree()); // same class → deduped
      Log.d('once');
      // Only the first RecordingTree receives it
      expect(tree.logs.length, 1);
      expect(Log.treeCount(), 1); // same class deduped → still 1
    });

    test('decorators around different trees are both kept', () {
      Log.plant(PiiRedactingTree(SecondRecordingTree()));
      Log.plant(PiiRedactingTree(ThrowingTree()));
      expect(Log.treeCount(), 3);

      // The same decorator around the same kind of tree is still deduped.
      Log.plant(PiiRedactingTree(SecondRecordingTree()));
      expect(Log.treeCount(), 3);
    });

    test('treeCount reflects planted trees', () {
      expect(Log.treeCount(), 1);
      Log.plant(SecondRecordingTree());
      expect(Log.treeCount(), 2);
      Log.uprootAll();
      expect(Log.treeCount(), 0);
    });

    test('uproot removes a specific tree', () {
      Log.uproot(tree);
      Log.d('gone');
      expect(tree.logs, isEmpty);
      expect(Log.treeCount(), 0);
    });

    test('throwing tree does not crash other trees', () {
      final goodTree = SecondRecordingTree();
      Log.plant(ThrowingTree());
      Log.plant(goodTree);

      // Should not throw, and goodTree should still receive the log
      Log.e('important');
      expect(goodTree.logs, ['error/important']);
    });
  });

  group('Log.sanitize backward compatibility', () {
    test('masks sensitive fields in Map', () {
      final input = {
        'username': 'alice',
        'password': 'secret_password_123',
        'token': 'bearer.eyj123456',
        'meta': {'info': 'public'},
      };

      final sanitized = Log.sanitize(input) as Map;

      expect(sanitized['username'], 'alice');
      expect(sanitized['password'], '***MASKED***');
      expect(sanitized['token'], '***MASKED***');
      expect((sanitized['meta'] as Map)['info'], 'public');
    });

    test('masks sensitive fields in nested List/Map', () {
      final input = [
        {'id': 1, 'otp': '123456'},
        {'id': 2, 'pin': '0000'},
      ];

      final sanitized = Log.sanitize(input) as List;

      expect((sanitized[0] as Map)['otp'], '***MASKED***');
      expect((sanitized[1] as Map)['pin'], '***MASKED***');
    });

    test('masks potential JWT strings', () {
      const jwt =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';

      final sanitized = Log.sanitize(jwt);

      expect(sanitized, '***JWT_TOKEN***');
    });
  });

  group('Log.formatForSecurity backward compatibility', () {
    test('redacts JWT tokens', () {
      const jwt =
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c';
      expect(Log.formatForSecurity(jwt), '***JWT_TOKEN***');
    });

    test('redacts API key prefixes', () {
      expect(Log.formatForSecurity('sk_live_abc123'), '***API_KEY***');
      expect(Log.formatForSecurity('pk_test_xyz'), '***API_KEY***');
    });

    test('passes through normal strings', () {
      expect(Log.formatForSecurity('hello world'), 'hello world');
    });
  });

  group('Log.captureCoreLogs', () {
    tearDown(Log.uprootAll);

    test('routes CoreLog lines from the core_* packages into the planted trees by level', () {
      Log.uprootAll();
      final tree = RecordingTree();
      Log.plant(tree);
      Log.captureCoreLogs();

      CoreLog.log('network down', level: 1000);
      CoreLog.log('slow response', level: 900);

      expect(tree.logs, ['error/network down', 'warning/slow response']);
    });
  });

  group('decorator unwrapping', () {
    tearDown(Log.uprootAll);

    test(
      'Log.addBreadcrumb reaches a LogContextTree sitting behind a decorator '
      '(the crash-reporting trees are planted inside PiiRedactingTree)',
      () {
        Log.uprootAll();
        final tree = _ContextTree();
        Log.plant(PiiRedactingTree(tree));

        Log.addBreadcrumb('user tapped login', category: 'ui');

        expect(tree.breadcrumbs, ['ui/user tapped login']);
      },
    );

    test('LogTree.delegate is null by default and set for a decorator', () {
      final leaf = RecordingTree();
      expect(leaf.delegate, isNull);
      expect(PiiRedactingTree(leaf).delegate, same(leaf));
    });
  });
}

class _ContextTree extends LogTree implements LogContextTree {
  final breadcrumbs = <String>[];

  @override
  void log(
    LogLevel level,
    dynamic message, {
    DateTime? time,
    Object? error,
    StackTrace? stackTrace,
    String name = '',
  }) {}

  @override
  void addBreadcrumb(String message, {String category = 'navigation'}) => breadcrumbs.add('$category/$message');

  @override
  void setScreen(String screenName) {}

  @override
  void setUserId(String? userId) {}
}
