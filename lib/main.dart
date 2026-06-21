import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app/app.dart';
import 'auth/bloc/auth_bloc.dart';
import 'auth/bloc/auth_event.dart';
import 'core/crypto/aes_crypto.dart';
import 'core/storage/sqlite_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final prefs = await SharedPreferences.getInstance();

  GetIt.I
    ..registerSingleton<SharedPreferences>(prefs)
    ..registerSingleton<AesCrypto>(AesCrypto())
    ..registerSingleton<SqliteStorage>(SqliteStorage());

  await GetIt.I<SqliteStorage>().init();

  runApp(
    BlocProvider(
      create: (_) => AuthBloc(
        crypto: GetIt.I<AesCrypto>(),
        prefs: GetIt.I<SharedPreferences>(),
        storage: GetIt.I<SqliteStorage>(),
      )..add(AuthInitialize()),
      child: const App(),
    ),
  );
}
