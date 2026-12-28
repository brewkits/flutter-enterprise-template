import 'package:core_bloc_base/presentation/base_bloc.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_error/error_message.dart';
import 'package:core_error/unauthorized_exception.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _Load {
  const _Load(this.fetch);
  final Future<int> Function() fetch;
}

class _CounterBloc extends BaseBloc<_Load, int> {
  _CounterBloc() {
    on<_Load>((event, emit) => requestDataInHandler(emit: emit, request: event.fetch));
  }
}

void main() {
  test('an expired session leaves the loading state', () async {
    final bloc = _CounterBloc();
    addTearDown(bloc.close);
    final effects = <BaseEffect>[];
    bloc.effectStream.listen(effects.add);
    final states = <DataState<int>>[];
    bloc.stream.listen(states.add);

    bloc.add(_Load(() async => throw UnauthorizedException()));
    await pumpEventQueue();

    expect(states, [const DataState<int>.loading(), const DataState<int>.initial()]);
    expect(effects.whereType<SessionExpiredEffect>(), hasLength(1));
  });

  test('handlers can send every effect, and choose what success and failure do', () async {
    final bloc = _FreeBloc.starting(1);
    addTearDown(bloc.close);
    expect(bloc.state, const DataState<int>.success(1));
    final effects = <BaseEffect>[];
    bloc.effectStream.listen(effects.add);
    final states = <DataState<int>>[];
    bloc.stream.listen(states.add);
    final seen = <Object>[];

    bloc
      ..add(_Run((b, emit) async {
        b
          ..showToast(message: 'saved')
          ..dispatchDialogEffect(message: 'sure?')
          ..navigateTo('/a', replacement: true)
          ..pop(3);
        b.emitErrorTo(emit, message: 'no');
      }))
      ..add(_Run((b, emit) => b.requestDataInHandler(
        emit: emit, request: () async => 5, showLoading: false, onSuccess: seen.add)))
      ..add(_Run((b, emit) => b.requestDataInHandler(
        emit: emit, request: () async => throw Exception('x'), showLoading: false, onError: seen.add)))
      ..add(_Run((b, emit) => b.requestAsInHandler<String>(
        emit: emit, request: () async => 'text', onSuccess: (s) => emit(DataState.success(s.length)))))
      ..add(_Run((b, emit) => b.requestAsInHandler<String>(
        emit: emit, request: () async => throw Exception('x'), onSuccess: seen.add)))
      ..add(_Run((b, emit) => b.requestAsInHandler<String>(
        emit: emit, request: () async => throw Exception('x'), onSuccess: seen.add, onError: seen.add)));
    await pumpEventQueue();

    expect(effects.map((e) => e.runtimeType).toSet(),
        containsAll([ShowToastEffect, ShowDialogEffect, NavigationEffect, PopEffect]));
    expect(seen.first, 5);
    expect(seen.whereType<ErrorMessage>(), hasLength(2));
    expect(states, contains(const DataState<int>.success(4)));
    expect(
      states.where((s) => s.maybeWhen(error: (_) => true, orElse: () => false)),
      hasLength(2),
    );
  });

  test('a normal load is unchanged', () async {
    final bloc = _CounterBloc();
    addTearDown(bloc.close);

    bloc.add(_Load(() async => 3));
    await pumpEventQueue();

    expect(bloc.state, const DataState<int>.success(3));
  });
}

sealed class _Event {}

class _Run extends _Event {
  _Run(this.body);
  final Future<void> Function(_FreeBloc bloc, Emitter<DataState<int>> emit) body;
}

class _FreeBloc extends BaseBloc<_Event, int> {
  _FreeBloc.starting(super.data) : super.withInitialData() {
    on<_Run>((event, emit) => event.body(this, emit));
  }
}
