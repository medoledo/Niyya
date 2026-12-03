import 'package:material_ui/material_ui.dart';

import 'core/push/fcm_service.dart';
import 'core/state/app_controller.dart';
import 'core/state/app_scope.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/connection_error_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/setup/setup_screen.dart';
import 'features/shell/app_shell.dart';

class NiyyaApp extends StatelessWidget {
  const NiyyaApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: MaterialApp(
        title: 'Niyya',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: appMessengerKey,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const SessionGate(),
      ),
    );
  }
}

class SessionGate extends StatelessWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    switch (controller.status) {
      case AppStatus.restoring:
        return const SplashScreen();
      case AppStatus.unauthenticated:
        return const LoginScreen();
      case AppStatus.authenticated:
        if (!controller.hasData && controller.refreshing) {
          return const SplashScreen();
        }
        if (controller.needsSetup) return const SetupScreen();
        if (!controller.hasData) return const ConnectionErrorScreen();
        return const AppShell();
    }
  }
}
