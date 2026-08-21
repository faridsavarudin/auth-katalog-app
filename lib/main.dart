import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    ProviderScope(
      // Riverpod 3 retries failing providers automatically. For this app the
      // retry belongs to the user ("Coba Lagi") and to the auth interceptor,
      // so an error state must stay an error state until something asks again.
      retry: (int retryCount, Object error) => null,
      child: const AuthKatalogApp(),
    ),
  );
}
