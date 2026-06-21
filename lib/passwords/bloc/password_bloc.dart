import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/crypto/aes_crypto.dart';
import '../../core/models/password_entry.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/sqlite_storage.dart';
import 'password_event.dart';
import 'password_state.dart';

class PasswordBloc extends Bloc<PasswordEvent, PasswordState> {
  final SqliteStorage _storage;
  final AesCrypto _crypto;
  final SharedPreferences _prefs;
  final String _masterPassword;
  static const _uuid = Uuid();

  static const _prefToken = 'server_jwt_token';
  static const _prefServerUrl = 'server_url';

  ApiClient? _api;

  PasswordBloc({
    required SqliteStorage storage,
    required AesCrypto crypto,
    required SharedPreferences prefs,
    required String masterPassword,
  })  : _storage = storage,
        _crypto = crypto,
        _prefs = prefs,
        _masterPassword = masterPassword,
        super(PasswordInitial()) {
    // Restore server session from preferences
    final savedUrl = prefs.getString(_prefServerUrl);
    final savedToken = prefs.getString(_prefToken);
    if (savedUrl != null && savedToken != null) {
      _api = ApiClient(baseUrl: savedUrl)..setToken(savedToken);
    }

    on<PasswordLoad>(_onLoad);
    on<PasswordAdd>(_onAdd);
    on<PasswordUpdate>(_onUpdate);
    on<PasswordDelete>(_onDelete);
    on<PasswordSearch>(_onSearch);
    on<SyncRegister>(_onSyncRegister);
    on<SyncLogin>(_onSyncLogin);
    on<SyncNow>(_onSyncNow);
    on<SyncLogout>(_onSyncLogout);
  }

  // ── helpers ────────────────────────────────────────────────────────────────

  List<PasswordEntry> get _currentEntries =>
      state is PasswordLoaded ? (state as PasswordLoaded).entries : [];

  bool get _isConnected => _api?.isAuthenticated ?? false;

  PasswordLoaded _loaded(
    List<PasswordEntry> entries, {
    SyncStatus syncStatus = SyncStatus.idle,
    String? syncError,
  }) =>
      PasswordLoaded(
        entries,
        searchQuery:
            state is PasswordLoaded ? (state as PasswordLoaded).searchQuery : '',
        syncStatus: syncStatus,
        syncError: syncError,
        serverConnected: _isConnected,
      );

  Future<void> _tryPushItem(PasswordEntry entry) async {
    if (_api == null) return;
    try {
      final blob = await _crypto.encryptEntry(entry, _masterPassword);
      await _api!.pushItem(VaultItem(
        itemId: entry.id,
        encryptedData: blob,
        updatedAt: entry.updatedAt,
      ));
    } catch (_) {
      // Network errors are non-fatal; local data is authoritative
    }
  }

  Future<void> _tryDeleteRemote(String id) async {
    if (_api == null) return;
    try {
      await _api!.deleteItem(id);
    } catch (_) {}
  }

  // ── core CRUD ──────────────────────────────────────────────────────────────

  Future<void> _onLoad(PasswordLoad event, Emitter<PasswordState> emit) async {
    emit(PasswordLoading());
    try {
      final entries = await _storage.getAll();
      emit(_loaded(entries));

      // Pull server items and merge without blocking the UI
      if (_api != null) {
        emit(_loaded(entries, syncStatus: SyncStatus.syncing));
        await _merge(entries, emit);
      }
    } catch (e) {
      emit(PasswordError('Ошибка загрузки: $e'));
    }
  }

  Future<void> _onAdd(PasswordAdd event, Emitter<PasswordState> emit) async {
    try {
      final encrypted =
          await _crypto.encrypt(event.plainPassword, _masterPassword);
      final now = DateTime.now();
      final entry = PasswordEntry(
        id: _uuid.v4(),
        title: event.title,
        username: event.username,
        encryptedPassword: encrypted,
        url: event.url,
        notes: event.notes,
        createdAt: now,
        updatedAt: now,
      );
      await _storage.insert(entry);
      final next = [entry, ..._currentEntries];
      emit(_loaded(next));
      await _tryPushItem(entry);
    } catch (e) {
      emit(PasswordError('Ошибка сохранения: $e'));
    }
  }

  Future<void> _onUpdate(
      PasswordUpdate event, Emitter<PasswordState> emit) async {
    try {
      String encPwd = event.entry.encryptedPassword;
      if (event.newPlainPassword != null) {
        encPwd =
            await _crypto.encrypt(event.newPlainPassword!, _masterPassword);
      }
      final updated = event.entry.copyWith(
        encryptedPassword: encPwd,
        updatedAt: DateTime.now(),
      );
      await _storage.update(updated);
      final next = _currentEntries
          .map((e) => e.id == updated.id ? updated : e)
          .toList();
      emit(_loaded(next));
      await _tryPushItem(updated);
    } catch (e) {
      emit(PasswordError('Ошибка обновления: $e'));
    }
  }

  Future<void> _onDelete(
      PasswordDelete event, Emitter<PasswordState> emit) async {
    try {
      await _storage.delete(event.id);
      final next = _currentEntries.where((e) => e.id != event.id).toList();
      emit(_loaded(next));
      await _tryDeleteRemote(event.id);
    } catch (e) {
      emit(PasswordError('Ошибка удаления: $e'));
    }
  }

  void _onSearch(PasswordSearch event, Emitter<PasswordState> emit) {
    if (state is PasswordLoaded) {
      final cur = state as PasswordLoaded;
      emit(cur.copyWith(searchQuery: event.query));
    }
  }

  // ── sync ──────────────────────────────────────────────────────────────────

  Future<void> _onSyncRegister(
      SyncRegister event, Emitter<PasswordState> emit) async {
    if (state is! PasswordLoaded) return;
    final cur = state as PasswordLoaded;
    emit(cur.copyWith(syncStatus: SyncStatus.syncing));
    try {
      final api = ApiClient(baseUrl: event.serverUrl);
      await api.register(event.email, event.serverPassword);
      final token = await api.login(event.email, event.serverPassword);
      _api = api;
      await _prefs.setString(_prefServerUrl, event.serverUrl);
      await _prefs.setString(_prefToken, token);
      await _merge(_currentEntries, emit);
    } on ApiException catch (e) {
      emit(cur.copyWith(
          syncStatus: SyncStatus.error, syncError: e.message));
    } catch (e) {
      emit(cur.copyWith(
          syncStatus: SyncStatus.error, syncError: e.toString()));
    }
  }

  Future<void> _onSyncLogin(
      SyncLogin event, Emitter<PasswordState> emit) async {
    if (state is! PasswordLoaded) return;
    final cur = state as PasswordLoaded;
    emit(cur.copyWith(syncStatus: SyncStatus.syncing));
    try {
      final api = ApiClient(baseUrl: event.serverUrl);
      final token = await api.login(event.email, event.serverPassword);
      _api = api;
      await _prefs.setString(_prefServerUrl, event.serverUrl);
      await _prefs.setString(_prefToken, token);
      await _merge(_currentEntries, emit);
    } on ApiException catch (e) {
      emit(cur.copyWith(
          syncStatus: SyncStatus.error, syncError: e.message));
    } catch (e) {
      emit(cur.copyWith(
          syncStatus: SyncStatus.error, syncError: e.toString()));
    }
  }

  Future<void> _onSyncNow(
      SyncNow event, Emitter<PasswordState> emit) async {
    if (state is! PasswordLoaded || _api == null) return;
    final cur = state as PasswordLoaded;
    emit(cur.copyWith(syncStatus: SyncStatus.syncing));
    await _merge(cur.entries, emit);
  }

  Future<void> _onSyncLogout(
      SyncLogout event, Emitter<PasswordState> emit) async {
    _api = null;
    await _prefs.remove(_prefToken);
    await _prefs.remove(_prefServerUrl);
    if (state is PasswordLoaded) {
      final cur = state as PasswordLoaded;
      emit(PasswordLoaded(
        cur.entries,
        searchQuery: cur.searchQuery,
        syncStatus: SyncStatus.idle,
        serverConnected: false,
      ));
    }
  }

  /// Bidirectional merge: pull server items, merge with local, push local-only.
  Future<void> _merge(
      List<PasswordEntry> local, Emitter<PasswordState> emit) async {
    if (_api == null) return;
    try {
      final serverItems = await _api!.getVault();
      final localMap = {for (final e in local) e.id: e};

      // Decrypt server items and merge
      for (final si in serverItems) {
        try {
          final serverEntry =
              await _crypto.decryptEntry(si.encryptedData, _masterPassword);
          final localEntry = localMap[si.itemId];
          if (localEntry == null ||
              serverEntry.updatedAt.isAfter(localEntry.updatedAt)) {
            // Server is newer — update or insert locally
            if (localEntry == null) {
              await _storage.insert(serverEntry);
            } else {
              await _storage.update(serverEntry);
            }
            localMap[si.itemId] = serverEntry;
          }
        } catch (_) {
          // Skip items that fail to decrypt (wrong master password / corruption)
        }
      }

      // Push local items that the server doesn't have or that are newer
      final serverIds = {for (final si in serverItems) si.itemId};
      for (final entry in localMap.values) {
        final si = serverItems
            .where((s) => s.itemId == entry.id)
            .firstOrNull;
        if (!serverIds.contains(entry.id) ||
            (si != null && entry.updatedAt.isAfter(si.updatedAt))) {
          await _tryPushItem(entry);
        }
      }

      final merged = localMap.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      emit(_loaded(merged, syncStatus: SyncStatus.synced));
    } on ApiException catch (e) {
      final cur = state is PasswordLoaded ? state as PasswordLoaded : null;
      emit(_loaded(
        cur?.entries ?? local,
        syncStatus: SyncStatus.error,
        syncError: 'Сервер: ${e.message}',
      ));
    } catch (e) {
      final cur = state is PasswordLoaded ? state as PasswordLoaded : null;
      emit(_loaded(
        cur?.entries ?? local,
        syncStatus: SyncStatus.error,
        syncError: 'Ошибка синхронизации: $e',
      ));
    }
  }
}
