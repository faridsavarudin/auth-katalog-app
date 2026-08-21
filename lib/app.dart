import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'routing/auth_gate.dart';

class AuthKatalogApp extends StatelessWidget {
  const AuthKatalogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Auth Katalog',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const AuthGate(),
    );
  }
}
