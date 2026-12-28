import 'dart:async';

import 'package:core_domain/domain/core_user.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class AuthenticationCubit extends Cubit<AuthenticationState> {
  AuthenticationCubit(this._sessionRepository)
    : super(UnAuthenticationState()) {
    _listenSessionChanges();
  }

  final SessionRepository _sessionRepository;
  StreamSubscription<AuthenticationStatus>? _sessionSubscription;
  bool _sessionChecked = false;

  /// False until the app has decided at startup whether a stored session
  /// exists (normally the splash screen's job). The router uses this to tell
  /// "not logged in" apart from "not checked yet", so a cold-start deep link
  /// waits for the check instead of landing on the login screen.
  bool get sessionChecked => _sessionChecked;

  void _listenSessionChanges() {
    _sessionSubscription = _sessionRepository.status.listen((status) {
      if (status == AuthenticationStatus.unauthenticated) {
        setUnauthenticated();
      }
    });
  }

  /// Transition to authenticated state with the resolved [user].
  void setAuthenticated(CoreUser user) {
    _sessionChecked = true;
    emit(AuthenticatedState(user: user));
  }

  /// Transition to unauthenticated state.
  ///
  /// Also marks the startup session check as done: once something has decided
  /// the user is logged out, protected locations go to the login screen.
  void setUnauthenticated() {
    _sessionChecked = true;
    emit(UnAuthenticationState());
  }

  /// **Do NOT call this method.** `AuthenticationCubit` is a `@lazySingleton`
  /// that lives for the entire process lifetime.
  @override
  Future<void> close() {
    _sessionSubscription?.cancel();
    return super.close();
  }
}
