import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';

final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class FcmService {
  FcmService._();

  static final instance = FcmService._();

  bool _initialized = false;
  String? _token;

  ValueChanged<RemoteMessage>? onForegroundMessage;
  ValueChanged<RemoteMessage>? onNotificationOpened;
  ValueChanged<String>? onTokenRefresh;

  String? get token => _token;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(
        firebaseMessagingBackgroundHandler,
      );
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      // FCM registration tokens (not the new FID path) are required by the Admin SDK.
      // ignore: deprecated_member_use
      _token = await messaging.getToken();
      // ignore: deprecated_member_use
      messaging.onTokenRefresh.listen((token) {
        _token = token;
        onTokenRefresh?.call(token);
      });
      FirebaseMessaging.onMessage.listen((message) {
        onForegroundMessage?.call(message);
      });
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        onNotificationOpened?.call(message);
      });
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        onNotificationOpened?.call(initial);
      }
    } catch (error) {
      debugPrint('FCM initialization failed: $error');
    }
  }

  Future<String?> getToken() async {
    if (_token != null) return _token;
    try {
      // ignore: deprecated_member_use
      _token = await FirebaseMessaging.instance.getToken();
      return _token;
    } catch (_) {
      return null;
    }
  }
}
