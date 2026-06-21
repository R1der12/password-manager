sealed class AuthEvent {}

final class AuthInitialize extends AuthEvent {}

final class AuthCreatePassword extends AuthEvent {
  final String password;
  AuthCreatePassword(this.password);
}

final class AuthLogin extends AuthEvent {
  final String password;
  AuthLogin(this.password);
}

final class AuthLogout extends AuthEvent {}

final class AuthReset extends AuthEvent {}
