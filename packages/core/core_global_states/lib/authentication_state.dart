import 'package:core_domain/domain/core_user.dart';
import 'package:equatable/equatable.dart';

sealed class AuthenticationState extends Equatable {
  const AuthenticationState();

  @override
  List<Object?> get props => [];
}

/// The user is not authenticated (initial state, logout, session expiry).
final class UnAuthenticationState extends AuthenticationState {}

/// The user is authenticated and their identity is available via [user].
final class AuthenticatedState extends AuthenticationState {
  const AuthenticatedState({required this.user});

  final CoreUser user;

  @override
  List<Object?> get props => [user];
}
