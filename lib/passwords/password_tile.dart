import 'package:flutter/material.dart';

import '../core/models/password_entry.dart';

class PasswordTile extends StatelessWidget {
  final PasswordEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const PasswordTile({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colorScheme.primaryContainer,
          child: Text(
            entry.title.isNotEmpty
                ? entry.title[0].toUpperCase()
                : '?',
            style: TextStyle(
              color: colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          entry.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: entry.username.isNotEmpty ? Text(entry.username) : null,
        trailing: IconButton(
          icon: Icon(Icons.delete_outline_rounded,
              color: colorScheme.error),
          onPressed: onDelete,
          tooltip: 'Удалить',
        ),
        onTap: onTap,
      ),
    );
  }
}
