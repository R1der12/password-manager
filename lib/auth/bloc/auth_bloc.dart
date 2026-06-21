import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/crypto/aes_crypto.dart';
import '../../core/storage/sqlite_storage.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  static const _prefKey = 'master_password_hash';

  final AesCrypto _crypto;
  final SharedPreferences _prefs;
  final SqliteStorage _storage;

  AuthBloc({
    required AesCrypto crypto,
    required SharedPreferences prefs,
    required SqliteStorage storage,
  })  : _crypto = crypto,
        _prefs = prefs,
        _storage = storage,
        super(AuthInitial()) {
    on<AuthInitialize>(_onInitialize);
    on<AuthCreatePassword>(_onCreatePassword);
    on<AuthLogin>(_onLogin);
    on<AuthLogout>(_onLogout);
    on<AuthReset>(_onReset);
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

  Future<void> _onReset(
    AuthReset event,
    Emitter<AuthState> emit,
  ) async {
    emit(AuthLoading());
    await _storage.deleteAll();
    await _prefs.clear();
    _crypto.clearCache();
    emit(AuthSetupRequired());
  }
}
