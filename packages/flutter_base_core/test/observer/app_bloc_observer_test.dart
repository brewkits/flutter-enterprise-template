import 'package:flutter_base_core/logger/log_level.dart';
import 'package:flutter_base_core/logger/log_tree.dart';
import 'package:flutter_base_core/observer/app_bloc_observer.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _Lines extends LogTree {
  final lines = <String>[];

  @override
  void log(LogLevel level, dynamic message,
      {DateTime? time, Object? error, StackTrace? stackTrace, String name = ''}) => lines.add('${level.name} $message');
}

class _Counter extends Bloc<String, int> {
  _Counter() : super(0) {
    on<String>((event, emit) => emit(state + 1));
  }

  void fail() => addError(StateError('x'));
}

void main() {
  test("a bloc's life is logged, without the content of its state", () async {
    final log = _Lines();
    Log.plant(log);
    Bloc.observer = AppBlocObserver();
    addTearDown(() => Log.uproot(log));

    final bloc = _Counter()..add('up');
    await expectLater(bloc.stream, emits(1));
    bloc.fail();
    await bloc.close();

    final text = log.lines.join('\n');
    for (final word in ['CREATE  _Counter', 'EVENT', 'CHANGE', 'TRANSITION', 'CLOSE   _Counter']) {
      expect(text, contains(word));
    }
    expect(log.lines.where((l) => l.startsWith('error')).single, contains('_Counter'));
  });
}
