import 'package:feature_auth/presentation/cubit/login_cubit.dart';
import 'package:feature_auth/presentation/view/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:core_domain/router/app_page_route.dart';
import 'package:go_router/go_router.dart';

/// Route definitions owned by the [auth] feature. An app replaces them with
/// `AppExtensions.authRoutes`; see [LoginPage] for the two builders.
List<RouteBase> authRoutes({
  VoidCallback? onContinueAsGuest,
  WidgetBuilder? footer,
}) => [
  GoRoute(
    path: AppPageRoute.login,
    pageBuilder: (context, state) => MaterialPage(
      key: state.pageKey,
      child: LoginPage(
        cubit: di.get<LoginCubit>(),
        onContinueAsGuest: onContinueAsGuest,
        footer: footer,
      ),
    ),
  ),
];
