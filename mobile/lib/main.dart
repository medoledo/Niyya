import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/push/fcm_service.dart';
import 'core/state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();

  FcmService.instance.onTokenRefresh = (token) {
    unawaited(controller.registerPushToken(token));
  };
  FcmService.instance.onForegroundMessage = (message) {
    final title = message.notification?.title ?? 'Niyya';
    final body = message.notification?.body ?? 'Your report is ready.';
    appMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text('$title\n$body'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    unawaited(controller.refreshAll(showSpinner: false));
  };
  FcmService.instance.onNotificationOpened = (message) {
    unawaited(controller.refreshAll(showSpinner: false));
  };

  await FcmService.instance.initialize();
  controller.pushTokenProvider = FcmService.instance.getToken;

  unawaited(controller.restore());
  runApp(NiyyaApp(controller: controller));
}
