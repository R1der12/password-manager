import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/crypto/aes_crypto.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  static const _prefKey = 'master_password_hash';

  final AesCrypto _crypto;
  final SharedPreferences _prefs;

  AuthBloc({required AesCrypto crypto, required SharedPreferences prefs})
      : _crypto = crypto,
        _prefs = prefs,
        super(AuthInitial()) {
    on<AuthInitialize>(_onInitialize);
    on<AuthCreatePassword>(_onCreatePassword);
    on<AuthLogin>(_onLogin);
    on<AuthLogout>(_onLogout);
  }

  Future<void> _onInitialize(
    AuthInitialize event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    final stored = _prefs.getString(_prefKey);
    emit(stored == null ? AuthSetupRequired() : AuthLocked());
  }

  Future<void> _onCreatePassword(
    AuthCreatePassword event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    final hash = await _crypto.hashMasterPassword(event.password);
    await _prefs.setString(_prefKey, hash);
    emit(AuthAuthenticated(event.password));
  }

  Future<void> _onLogin(
    AuthLogin event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    final stored = _prefs.getString(_prefKey);
    if (stored == null) {
      emit(AuthSetupRequired());
      return;
    }
    final valid = await _crypto.verifyMasterPassword(event.password, stored);
    if (valid) {
      emit(AuthAuthenticated(event.password));
    } else {
      emit(AuthError('Неверный мастер-пароль'));
    }
  }

  Future<void> _onLogout(
    AuthLogout event,
    Emitter<AuthState> emit,
  ) async {
    _crypto.clearCache();
    final stored = _prefs.getString(_prefKey);
    emit(stored == null ? AuthSetupRequired() : AuthLocked());
  }
}
