import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/bloc/auth_bloc.dart';
import '../auth/bloc/auth_state.dart';
import '../auth/login_page.dart';
import '../core/crypto/aes_crypto.dart';
import '../core/storage/sqlite_storage.dart';
import '../passwords/bloc/password_bloc.dart';
import '../passwords/bloc/password_event.dart';
import '../passwords/password_list_page.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Менеджер паролей',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: ThemeMode.system,
      home: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          if (state is AuthAuthenticated) {
            return BlocProvider(
              create: (_) => PasswordBloc(
                storage: GetIt.I<SqliteStorage>(),
                crypto: GetIt.I<AesCrypto>(),
                prefs: GetIt.I<SharedPreferences>(),
                masterPassword: state.masterPassword,
              )..add(PasswordLoad()),
              child: const PasswordListPage(),
            );
          }
          return const LoginPage();
        },
      ),
    );
  }
}
