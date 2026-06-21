import '../../core/models/password_entry.dart';

sealed class PasswordEvent {}

final class PasswordLoad extends PasswordEvent {}

final class PasswordAdd extends PasswordEvent {
  final String title;
  final String username;
  final String plainPassword;
  final String url;
  final String notes;

  PasswordAdd({
    required this.title,
    required this.username,
    required this.plainPassword,
    this.url = '',
    this.notes = '',
  });
}

final class PasswordUpdate extends PasswordEvent {
  final PasswordEntry entry;
  final String? newPlainPassword;

  PasswordUpdate({required this.entry, this.newPlainPassword});
}

final class PasswordDelete extends PasswordEvent {
  final String id;
  PasswordDelete(this.id);
}

final class PasswordSearch extends PasswordEvent {
  final String query;
  PasswordSearch(this.query);
}

// ── Sync events ───────────────────────────────────────────────────────────────

final class SyncRegister extends PasswordEvent {
  final String serverUrl;
  final String email;
  final String serverPassword;
  SyncRegister({
    required this.serverUrl,
    required this.email,
    required this.serverPassword,
  });
}

final class SyncLogin extends PasswordEvent {
  final String serverUrl;
  final String email;
  final String serverPassword;
  SyncLogin({
    required this.serverUrl,
    required this.email,
    required this.serverPassword,
  });
}

final class SyncNow extends PasswordEvent {}

final class SyncLogout extends PasswordEvent {}
