sealed class AuthState {}

final class AuthInitial extends AuthState {}

final class AuthLoading extends AuthState {}

final class AuthSetupRequired extends AuthState {}

final class AuthLocked extends AuthState {}

final class AuthAuthenticated extends AuthState {
  final String masterPassword;
  AuthAuthenticated(this.masterPassword);
}

final class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
}
