import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/error/error_text.dart';
import 'package:flutter_base_core/app/core_context.dart' show language;
import 'package:flutter_base_core/constants/enum/toast_type.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/error/error_message.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_base_core/presentation/base/bloc_relay.dart';
import 'package:flutter_base_core/utils/extension/loading_extension.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_ui/components/dialog/error_dialog.dart';
import 'package:flutter_base_ui/components/empty_widget.dart';
import 'package:flutter_base_ui/components/error_widget.dart';
import 'package:flutter_base_ui/components/toast/toast_widget.dart'
    hide ToastDuration;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

abstract class BasePageState<
  W extends StatefulWidget,
  T,
  C extends BlocBase<DataState<T>>
>
    extends State<W>
    with LoadingExtension<W> {
  C get cubit => _cubit;
  C get bloc => _cubit; // the same, for pages that use a Bloc
  late C _cubit;
  StreamSubscription<BaseEffect>? _effectSubscription;

  C provideCubit();

  /// Whether this page owns and is responsible for closing [cubit].
  ///
  /// Default is `true`, which is correct for `@injectable` (factory) Cubits
  /// created fresh for each page visit — their `StreamController`s must be
  /// released on `dispose()` to prevent memory leaks.
  ///
  /// Override to `false` when [provideCubit] returns a GetIt **singleton**
  /// (e.g. `AuthenticationCubit`, `ThemeCubit`). Singletons outlive any single
  /// page and must never be closed here; closing them would crash the next
  /// screen that tries to emit state.
  bool get ownsCubit => true;

  /// Method to build empty state
  Widget buildEmptyState(BuildContext context) => const EmptyWidget();

  @override
  void initState() {
    super.initState();
    _cubit = provideCubit();
    _subscribeToEffects();
    Log.addBreadcrumb('Navigated to ${widget.runtimeType}');
    Log.setScreen(widget.runtimeType.toString());
  }

  /// GoRouter calls a route's builder again whenever the router refreshes
  /// (for example on every auth-state change), and the builders create the
  /// page with `di.get<SomeCubit>()`. Each rebuild therefore hands this State
  /// a NEW factory cubit that it never uses: this page keeps the cubit it
  /// started with, so the new one would never be closed. Close it here.
  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!ownsCubit) return;
    final offered = provideCubit();
    if (!identical(offered, _cubit) && !offered.isClosed) {
      offered.close();
    }
  }

  void _subscribeToEffects() {
    if (_cubit is EffectRelay) {
      final relay = _cubit as EffectRelay;
      // After the first frame, not in initState: an effect handled here
      // navigates, pops or shows a toast, which during the first build threw
      // "setState() or markNeedsBuild() called during build" and was lost.
      // Until then the relay keeps buffering, so replaying the buffer and
      // then listening delivers every effect once, in order.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || relay.isRelayClosed) return;
        // Replay any effects that were dispatched before this subscriber
        // attached (e.g. cubit initialization or early requestData calls).
        relay.drainBufferedEffects(handleBaseEffect);
        _effectSubscription = relay.effectStream.listen(handleBaseEffect);
      });
    }
  }

  @override
  void dispose() {
    _effectSubscription?.cancel();
    // Only close factory Cubits. Singletons (global state) must stay alive.
    if (ownsCubit) {
      _debugAssertNotSingleton();
      _cubit.close();
    }
    super.dispose();
  }

  /// In debug builds: asserts that we are NOT about to close a GetIt singleton.
  ///
  /// When [ownsCubit] is `true` (the default), the page will call `_cubit.close()`
  /// on dispose. If [C] happens to be a lazySingleton (e.g. [AuthenticationCubit],
  /// [ThemeCubit]), closing it here kills it for the entire app — the next screen
  /// that tries to use the same Cubit will crash with a "Stream closed" error.
  ///
  /// **How to fix when this assertion fires:**
  /// ```dart
  /// @override
  /// bool get ownsCubit => false; // Cubit is a GetIt singleton — don't close it
  /// ```
  void _debugAssertNotSingleton() {
    if (!kDebugMode) return;
    try {
      // Asks GetIt whether this exact instance is a registered singleton,
      // without resolving C. Resolving it (`di.get<C>()`) built a brand-new
      // cubit for every factory registration each time a page closed, and
      // that cubit's constructor could start requests.
      if (di.isRegistered<C>(instance: _cubit)) {
        throw FlutterError.fromParts([
          ErrorSummary(
            'BasePageState: closing a GetIt singleton/lazySingleton.',
          ),
          ErrorDescription(
            'Cubit $C is registered as a singleton/lazySingleton in GetIt.\n'
            'Calling close() on it will destroy it for the entire app context.\n'
            'To fix this, override ownsCubit to false in ${widget.runtimeType}: \n'
            '  @override\n'
            '  bool get ownsCubit => false;',
          ),
        ]);
      }
    } on Exception catch (e) {
      Log.w('BasePageState: failed to assert singleton check', error: e);
    }
  }

  /// The user-facing text for [error]. The table lives in core
  /// (`errorTextFor`) so pages, toasts and widgets outside a page all show
  /// the same words for the same code.
  String resolveLocalizedMessage(ErrorMessage error) =>
      errorTextFor(error, language);

  void handleBaseEffect(BaseEffect effect) {
    // FIX [MED-04]: Guard against effects firing after the Widget is disposed.
    if (!mounted) return;

    switch (effect) {
      case final ShowToastEffect toastEffect:
        final text = toastEffect.errorData != null
            ? resolveLocalizedMessage(toastEffect.errorData!)
            : toastEffect.message;
        showToast(
          type: toastEffect.type,
          text: text,
          duration: toastEffect.duration ?? ToastDuration.short,
        );
      case final ShowDialogEffect dialogEffect:
        showErrorDialog(dialogEffect.message);
      case final NavigationEffect navEffect:
        // Use the widget's own BuildContext rather than rootNavigatorKey so
        // that nested navigators (e.g. each tab in a BottomNavigationBar)
        // resolve correctly.  rootNavigatorKey.pop() would pop the ROOT stack,
        // potentially dismissing the whole app instead of just the current tab.
        if (navEffect.replacement) {
          context.pushReplacement(
            navEffect.route,
            extra: navEffect.arguments,
          );
        } else {
          context.push(navEffect.route, extra: navEffect.arguments);
        }
      case final PopEffect popEffect:
        context.pop(popEffect.result);
      case SessionExpiredEffect():
        // Delegate to SessionRepository.invalidate() which:
        //   1. Clears the TokenCache
        //   2. Emits unauthenticated status on the stream
        //   3. AuthenticationCubit hears the stream → setUnauthenticated()
        //   4. MyApp.BlocListener handles navigation to login
        //
        // Do NOT call setUnauthenticated() or navigate directly here.
        // RefreshTokenInterceptor already calls SessionRepository.invalidate()
        // on network 401s. Calling it again here is idempotent and harmless, but
        // avoids the double-navigation that occurred when BOTH this handler AND
        // MyApp.BlocListener tried to navigate to login simultaneously.
        di.get<SessionRepository>().invalidate();
    }
  }

  @override
  Widget build(BuildContext context) {
    return buildContent();
  }

  void listenerState(BuildContext context, DataState<T> state) {
    // FIX [MED-04]: Always guard with mounted check before any UI operation.
    // Without this, async state changes arriving after dispose() cause
    // "setState() called after dispose()" errors that are extremely hard to debug.
    if (!mounted) return;

    state.whenOrNull(
      loading: showLoading,
      success: (data) {
        hideLoading();
        handleLoadDataSuccessState(data);
      },
      error: (error) {
        hideLoading();
        handleErrorState(error);
      },
    );
    state.maybeWhen(
      initial: hideLoading,
      empty: hideLoading,
      orElse: () {},
    );
  }

  void handleLoadDataSuccessState(T data) {}

  void handleErrorState(ErrorMessage error) {
    handleErrorMessage(error);
  }

  void handleErrorMessage(ErrorMessage error) {
    final message = resolveLocalizedMessage(error);
    switch (error.uiType) {
      case ErrorUiType.toast:
        showToast(type: ToastType.error, text: message);
      case ErrorUiType.dialog:
        showErrorDialog(message);
    }
  }

  Widget buildContent() {
    return BlocProvider<C>.value(
      value: cubit,
      child: BlocConsumer<C, DataState<T>>(
        bloc: cubit,
        builder: buildContentState,
        listener: listenerState,
        buildWhen: buildWhen,
      ),
    );
  }

  /// Controls when [buildContentState] is called.
  ///
  /// Default: skip rebuilds for `error` states (handled by [listenerState] via
  /// toast/dialog) and for `loading` → `loading` transitions (no-op). However,
  /// allow the initial `loading` trigger so subclasses that render a skeleton or
  /// spinner in [buildContentState] see the loading state correctly.
  ///
  /// Override in subclasses that need finer-grained control.
  bool buildWhen(DataState<T> previous, DataState<T> current) {
    // Always rebuild on error so error widgets in buildContentState update.
    // The listener still shows toast/dialog; the builder can also show inline errors.
    return current.maybeWhen(
      // Skip only when both previous AND current are loading (no visible change).
      loading: () =>
          previous.maybeWhen(loading: () => false, orElse: () => true),
      orElse: () => true,
    );
  }

  Widget buildContentState(BuildContext context, DataState<T> state);

  Widget buildLoadingState() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget buildErrorState(String errorMessage) {
    return ErrorViewWidget(message: errorMessage, onRetry: () {});
  }

  void showToast({
    required ToastType type,
    required String text,
    Duration duration = ToastDuration.short,
    VoidCallback? onPressed,
  }) {
    Toast.showToast(
      context: context,
      type: type,
      text: text,
      duration: duration,
      onPressed: onPressed,
    );
  }

  void showErrorDialog(String errorMessage, {VoidCallback? onConfirm}) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) =>
          ErrorDialog(content: errorMessage, onButtonPressed: onConfirm),
    );
  }
}
