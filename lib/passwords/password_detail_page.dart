import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../auth/bloc/auth_bloc.dart';
import '../auth/bloc/auth_state.dart';
import '../core/crypto/aes_crypto.dart';
import '../core/generator/password_generator.dart';
import '../core/models/password_entry.dart';
import 'bloc/password_bloc.dart';
import 'bloc/password_event.dart';
import 'bloc/password_state.dart';

class PasswordDetailPage extends StatefulWidget {
  final String? entryId;

  const PasswordDetailPage({super.key, this.entryId});

  @override
  State<PasswordDetailPage> createState() => _PasswordDetailPageState();
}

class _PasswordDetailPageState extends State<PasswordDetailPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _isEditing = false;
  bool _passwordDecrypted = false;
  PasswordEntry? _entry;

  bool get _isNew => widget.entryId == null;

  @override
  void initState() {
    super.initState();
    _isEditing = _isNew;
    if (!_isNew) {
      final state = context.read<PasswordBloc>().state;
      if (state is PasswordLoaded) {
        _entry =
            state.entries.where((e) => e.id == widget.entryId).firstOrNull;
        if (_entry != null) {
          _titleCtrl.text = _entry!.title;
          _usernameCtrl.text = _entry!.username;
          _urlCtrl.text = _entry!.url;
          _notesCtrl.text = _entry!.notes;
          _passwordCtrl.text = '••••••••';
        }
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _urlCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _decryptAndReveal(AesCrypto crypto, String masterPassword) async {
    if (_entry == null) return;
    try {
      final plain =
          await crypto.decrypt(_entry!.encryptedPassword, masterPassword);
      setState(() {
        _passwordCtrl.text = plain;
        _passwordDecrypted = true;
        _obscurePassword = false;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось расшифровать пароль')),
        );
      }
    }
  }

  void _generatePassword() {
    setState(() {
      _passwordCtrl.text = PasswordGenerator().generate();
      _obscurePassword = false;
    });
  }

  Future<void> _copyToClipboard(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label скопирован')),
      );
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final bloc = context.read<PasswordBloc>();
    if (_isNew) {
      bloc.add(PasswordAdd(
        title: _titleCtrl.text.trim(),
        username: _usernameCtrl.text.trim(),
        plainPassword: _passwordCtrl.text,
        url: _urlCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
      ));
    } else if (_entry != null) {
      bloc.add(PasswordUpdate(
        entry: _entry!.copyWith(
          title: _titleCtrl.text.trim(),
          username: _usernameCtrl.text.trim(),
          url: _urlCtrl.text.trim(),
          notes: _notesCtrl.text.trim(),
        ),
        newPlainPassword: _passwordDecrypted ? _passwordCtrl.text : null,
      ));
    }
    Navigator.of(context).pop();
  }

  // readOnly (not enabled:false) keeps suffix icons tappable.
  InputDecoration _decoration({
    required String label,
    required IconData icon,
    Widget? suffix,
    bool alignHint = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: const OutlineInputBorder(),
      alignLabelWithHint: alignHint,
      filled: !_isEditing,
      fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.4),
      suffixIcon: suffix,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<PasswordBloc, PasswordState>(
      listener: (context, state) {
        if (state is PasswordError) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isNew
              ? 'Новая запись'
              : (_isEditing ? 'Редактировать' : _entry?.title ?? '')),
          actions: [
            if (!_isNew && !_isEditing)
              IconButton(
                icon: const Icon(Icons.edit_rounded),
                onPressed: () => setState(() => _isEditing = true),
                tooltip: 'Редактировать',
              ),
            if (_isEditing)
              IconButton(
                icon: const Icon(Icons.check_rounded),
                onPressed: _save,
                tooltip: 'Сохранить',
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _titleCtrl,
                  readOnly: !_isEditing,
                  decoration: _decoration(
                    label: 'Название *',
                    icon: Icons.label_rounded,
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Введите название'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _usernameCtrl,
                  readOnly: !_isEditing,
                  decoration: _decoration(
                    label: 'Логин / Email',
                    icon: Icons.person_rounded,
                    suffix: !_isEditing && _usernameCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.copy_rounded),
                            tooltip: 'Копировать логин',
                            onPressed: () =>
                                _copyToClipboard(_usernameCtrl.text, 'Логин'),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 16),
                _buildPasswordField(),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _urlCtrl,
                  readOnly: !_isEditing,
                  keyboardType: TextInputType.url,
                  decoration: _decoration(
                    label: 'URL',
                    icon: Icons.link_rounded,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _notesCtrl,
                  readOnly: !_isEditing,
                  maxLines: 4,
                  decoration: _decoration(
                    label: 'Заметки',
                    icon: Icons.notes_rounded,
                    alignHint: true,
                  ),
                ),
                if (_isNew) ...[
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('Сохранить'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField() {
    final authState = context.watch<AuthBloc>().state;
    final masterPassword =
        authState is AuthAuthenticated ? authState.masterPassword : '';
    final crypto = GetIt.I<AesCrypto>();

    // Password is read-only unless: editing AND (new entry OR already decrypted)
    final isReadOnly = !_isEditing || (!_isNew && !_passwordDecrypted);

    final cs = Theme.of(context).colorScheme;

    return TextFormField(
      controller: _passwordCtrl,
      readOnly: isReadOnly,
      obscureText: _obscurePassword,
      decoration: InputDecoration(
        labelText: 'Пароль *',
        prefixIcon: const Icon(Icons.lock_rounded),
        border: const OutlineInputBorder(),
        filled: isReadOnly,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Copy button — decrypts first if needed, then copies
            if (!_isNew && !_isEditing)
              IconButton(
                icon: const Icon(Icons.copy_rounded),
                tooltip: 'Копировать пароль',
                onPressed: () async {
                  if (!_passwordDecrypted) {
                    await _decryptAndReveal(crypto, masterPassword);
                  }
                  if (_passwordDecrypted && mounted) {
                    await _copyToClipboard(_passwordCtrl.text, 'Пароль');
                  }
                },
              ),
            // Reveal / hide button
            if (!_isNew)
              IconButton(
                icon: Icon(_passwordDecrypted
                    ? (_obscurePassword
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded)
                    : Icons.lock_open_rounded),
                tooltip: _passwordDecrypted
                    ? (_obscurePassword ? 'Показать' : 'Скрыть')
                    : 'Расшифровать',
                onPressed: () {
                  if (!_passwordDecrypted) {
                    _decryptAndReveal(crypto, masterPassword);
                  } else {
                    setState(() => _obscurePassword = !_obscurePassword);
                  }
                },
              ),
            // Toggle visibility for new entries
            if (_isNew)
              IconButton(
                icon: Icon(_obscurePassword
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            // Generate button (only in edit mode)
            if (_isEditing)
              IconButton(
                icon: const Icon(Icons.casino_rounded),
                tooltip: 'Сгенерировать пароль',
                onPressed: _generatePassword,
              ),
          ],
        ),
      ),
      validator: (v) =>
          (_isNew && (v == null || v.isEmpty)) ? 'Введите пароль' : null,
    );
  }
}
