import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../auth/bloc/auth_bloc.dart';
import '../auth/bloc/auth_event.dart';
import '../sync/sync_dialog.dart';
import 'bloc/password_bloc.dart';
import 'bloc/password_event.dart';
import 'bloc/password_state.dart';
import 'password_detail_page.dart';
import 'password_tile.dart';

class PasswordListPage extends StatefulWidget {
  const PasswordListPage({super.key});

  @override
  State<PasswordListPage> createState() => _PasswordListPageState();
}

class _PasswordListPageState extends State<PasswordListPage> {
  final _searchCtrl = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _searchCtrl.clear();
        context.read<PasswordBloc>().add(PasswordSearch(''));
      }
    });
  }

  void _openDetail(BuildContext context, {String? entryId}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<PasswordBloc>(),
          child: PasswordDetailPage(entryId: entryId),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, String id, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить запись?'),
        content: Text('«$title» будет удалена безвозвратно.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      context.read<PasswordBloc>().add(PasswordDelete(id));
    }
  }

  void _showSyncDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => BlocProvider.value(
        value: context.read<PasswordBloc>(),
        child: const SyncDialog(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Поиск...',
                  border: InputBorder.none,
                ),
                onChanged: (q) =>
                    context.read<PasswordBloc>().add(PasswordSearch(q)),
              )
            : const Text('Менеджер паролей'),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: _toggleSearch,
            tooltip: _searching ? 'Закрыть' : 'Поиск',
          ),
          _SyncButton(onTap: () => _showSyncDialog(context)),
          IconButton(
            icon: const Icon(Icons.lock_outline_rounded),
            onPressed: () => context.read<AuthBloc>().add(AuthLogout()),
            tooltip: 'Заблокировать',
          ),
        ],
      ),
      body: BlocConsumer<PasswordBloc, PasswordState>(
        listener: (context, state) {
          if (state is PasswordLoaded &&
              state.syncStatus == SyncStatus.error &&
              state.syncError != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.syncError!),
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
            );
          }
          if (state is PasswordLoaded &&
              state.syncStatus == SyncStatus.synced) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Синхронизация завершена')),
            );
          }
        },
        builder: (context, state) {
          if (state is PasswordLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is PasswordError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48),
                  const SizedBox(height: 8),
                  Text(state.message),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () =>
                        context.read<PasswordBloc>().add(PasswordLoad()),
                    child: const Text('Повторить'),
                  ),
                ],
              ),
            );
          }
          if (state is PasswordLoaded) {
            final entries = state.displayed;
            if (entries.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.password_rounded,
                      size: 64,
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state.searchQuery.isNotEmpty
                          ? 'Ничего не найдено'
                          : 'Нет сохранённых паролей',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return PasswordTile(
                  entry: entry,
                  onTap: () => _openDetail(context, entryId: entry.id),
                  onDelete: () =>
                      _confirmDelete(context, entry.id, entry.title),
                );
              },
            );
          }
          return const SizedBox.shrink();
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openDetail(context),
        icon: const Icon(Icons.add),
        label: const Text('Добавить'),
      ),
    );
  }
}

/// AppBar sync icon with status indicator overlay.
class _SyncButton extends StatelessWidget {
  final VoidCallback onTap;

  const _SyncButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PasswordBloc, PasswordState>(
      builder: (context, state) {
        if (state is! PasswordLoaded) {
          return IconButton(
            icon: const Icon(Icons.sync_rounded),
            onPressed: onTap,
            tooltip: 'Синхронизация',
          );
        }
        final cs = Theme.of(context).colorScheme;
        Widget icon;
        String tooltip;

        switch (state.syncStatus) {
          case SyncStatus.syncing:
            icon = const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            );
            tooltip = 'Синхронизация...';
          case SyncStatus.synced:
            icon = Icon(Icons.cloud_done_rounded, color: cs.primary);
            tooltip = 'Синхронизировано';
          case SyncStatus.error:
            icon = Icon(Icons.cloud_off_rounded, color: cs.error);
            tooltip = state.syncError ?? 'Ошибка синхронизации';
          case SyncStatus.idle:
            icon = Icon(
              state.serverConnected
                  ? Icons.cloud_sync_rounded
                  : Icons.cloud_upload_outlined,
              color: state.serverConnected ? cs.primary : null,
            );
            tooltip = state.serverConnected
                ? 'Подключено — нажмите для синхронизации'
                : 'Настроить синхронизацию';
        }

        if (state.serverConnected) {
          return PopupMenuButton<_SyncAction>(
            icon: icon,
            tooltip: tooltip,
            enabled: state.syncStatus != SyncStatus.syncing,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _SyncAction.sync,
                child: ListTile(
                  leading: Icon(Icons.sync_rounded),
                  title: Text('Синхронизировать'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: _SyncAction.logout,
                child: ListTile(
                  leading: Icon(Icons.cloud_off_rounded),
                  title: Text('Отключиться'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            onSelected: (action) {
              if (action == _SyncAction.sync) {
                context.read<PasswordBloc>().add(SyncNow());
              } else {
                context.read<PasswordBloc>().add(SyncLogout());
              }
            },
          );
        }

        return IconButton(
          icon: icon,
          tooltip: tooltip,
          onPressed: state.syncStatus == SyncStatus.syncing ? null : onTap,
        );
      },
    );
  }
}

enum _SyncAction { sync, logout }
