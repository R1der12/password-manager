import '../../core/models/password_entry.dart';

enum SyncStatus { idle, syncing, synced, error }

sealed class PasswordState {}

final class PasswordInitial extends PasswordState {}

final class PasswordLoading extends PasswordState {}

final class PasswordLoaded extends PasswordState {
  final List<PasswordEntry> entries;
  final String searchQuery;
  final SyncStatus syncStatus;
  final String? syncError;
  final bool serverConnected;

  PasswordLoaded(
    this.entries, {
    this.searchQuery = '',
    this.syncStatus = SyncStatus.idle,
    this.syncError,
    this.serverConnected = false,
  });

  PasswordLoaded copyWith({
    List<PasswordEntry>? entries,
    String? searchQuery,
    SyncStatus? syncStatus,
    String? syncError,
    bool? serverConnected,
  }) =>
      PasswordLoaded(
        entries ?? this.entries,
        searchQuery: searchQuery ?? this.searchQuery,
        syncStatus: syncStatus ?? this.syncStatus,
        syncError: syncError,
        serverConnected: serverConnected ?? this.serverConnected,
      );

  List<PasswordEntry> get displayed {
    if (searchQuery.isEmpty) return entries;
    final q = searchQuery.toLowerCase();
    return entries
        .where((e) =>
            e.title.toLowerCase().contains(q) ||
            e.username.toLowerCase().contains(q) ||
            e.url.toLowerCase().contains(q))
        .toList();
  }
}

final class PasswordError extends PasswordState {
  final String message;
  PasswordError(this.message);
}
