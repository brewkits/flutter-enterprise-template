import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/domain/core_user.dart';
import 'package:core_domain/router/app_page_route.dart';
import 'package:feature_splash/presentation/splash_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/debug_override_screen.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/router/i_navigation_service.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_ui/components/app_logo.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({required this.cubit, this.onSignedOut, super.key});
  final SplashCubit cubit;

  /// Opens the first page for a user without a session, once that is known.
  /// The sign-in page by default.
  final VoidCallback? onSignedOut;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState
    extends BasePageState<SplashPage, CoreUser?, SplashCubit> {
  @override
  SplashCubit provideCubit() => widget.cubit;

  @override
  void initState() {
    super.initState();
    Log.d('SplashPage: initState called');
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _boot();
    });
  }

  /// Boots the splash sequence sequentially:
  /// 1. initSplash() — boots the splash sequence sequentially:
  ///    loads settings first, then checks authentication.
  Future<void> _boot() async {
    Log.d('SplashPage: _boot started');
    await cubit.initSplash();
  }

  @override
  Widget buildContentState(BuildContext context, DataState<CoreUser?> state) {
    Log.d('SplashPage: buildContentState called with state=$state');
    return Scaffold(
      backgroundColor: context.theme.backgroundPrimaryBackgroundColor,
      body: DebugTapDetector(
        onTriggered: () =>
            di.get<INavigationService>().goTo(DebugOverrideScreen.routeName),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppLogo(width: 150.ws),
              const SizedBox(height: 24),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }

  void _enterSignedOut() {
    FlutterNativeSplash.remove();
    final open = widget.onSignedOut;
    open == null ? di.get<INavigationService>().goTo(AppPageRoute.login) : open();
  }

  @override
  void listenerState(BuildContext context, DataState<CoreUser?> state) {
    super.listenerState(context, state);
    Log.d('SplashPage listenerState: $state');
    state.maybeWhen(
      empty: () {
        Log.d('SplashPage: no session');
        _enterSignedOut();
      },
      success: (user) {
        Log.d(
          'SplashPage: success state, MyApp listener will handle navigation to home.',
        );
        FlutterNativeSplash.remove();
        // Do NOT navigate to home here. MyApp handles the AuthenticatedState
        // and navigates to home to avoid duplicate navigation races.
      },
      error: (error) {
        Log.d('SplashPage: the session could not be checked');
        _enterSignedOut();
      },
      orElse: () {},
    );
  }
}
