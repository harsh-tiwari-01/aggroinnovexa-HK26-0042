import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../presentation/providers/auth_provider.dart';
import '../presentation/screens/home_shell.dart';
import '../presentation/screens/login_screen.dart';
import '../presentation/screens/splash_screen.dart';

/// Top-level route gate transitioning from Splash -> Login or HomeShell.
class AppRouter extends StatelessWidget {
  const AppRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isInitialized) {
      return const SplashScreen();
    }
    if (!auth.isAuthenticated) {
      return const LoginScreen();
    }
    return const HomeShell();
  }
}
