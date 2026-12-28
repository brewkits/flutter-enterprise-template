import 'package:flutter/material.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_base_core/presentation/base/bloc_relay.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _Cubit extends Cubit<DataState<String>> with EffectRelay {
  _Cubit() : super(const DataState.initial());

  @override
  Future<void> close() {
    closeRelay();
    return super.close();
  }
}

class _Page extends StatefulWidget {
  const _Page({required this.cubit});

  final _Cubit cubit;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends BasePageState<_Page, String, _Cubit> {
  @override
  _Cubit provideCubit() => widget.cubit;

  @override
  Widget buildContentState(BuildContext context, DataState<String> state) =>
      const Text('first page');
}

/// The real effect handling (no override): an effect the cubit sent before
/// the page was mounted — from its constructor, or a request started before
/// the route was built — is carried out once the page is on screen.
void main() {
  testWidgets('a navigation sent before the page mounted is carried out', (tester) async {
    final cubit = _Cubit()..dispatchEffect(const NavigationEffect(route: '/next'));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => _Page(cubit: cubit)),
        GoRoute(path: '/next', builder: (_, __) => const Text('next page')),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('next page'), findsOneWidget);
  });

  testWidgets('a pop sent before the page mounted is carried out', (tester) async {
    final cubit = _Cubit()..dispatchEffect(const PopEffect());
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Text('home'),
          routes: [GoRoute(path: 'child', builder: (_, __) => _Page(cubit: cubit))],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/child');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('home'), findsOneWidget);
  });
}
