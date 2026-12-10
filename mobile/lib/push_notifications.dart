import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api_client.dart';

class PushNotifications {
  PushNotifications._();

  static const bool _enabled =
      bool.fromEnvironment('FCM_ENABLED', defaultValue: false);
  static const String _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _senderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String _androidAppId =
      String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const String _iosAppId =
      String.fromEnvironment('FIREBASE_IOS_APP_ID');

  static final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static final ValueNotifier<RemoteMessage?> openedMessage =
      ValueNotifier<RemoteMessage?>(null);

  static bool _ready = false;
  static RasanayApi? _api;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<RemoteMessage>? _foregroundSubscription;
  static StreamSubscription<RemoteMessage>? _openedSubscription;

  static bool get isConfigured =>
      _enabled &&
      _apiKey.isNotEmpty &&
      _projectId.isNotEmpty &&
      _senderId.isNotEmpty &&
      _androidAppId.isNotEmpty &&
      _iosAppId.isNotEmpty;

  static FirebaseOptions? _options() {
    if (!isConfigured) return null;
    final isApple = defaultTargetPlatform == TargetPlatform.iOS;
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: isApple ? _iosAppId : _androidAppId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      iosBundleId: isApple ? 'com.afghanrasanay.app' : null,
    );
  }

  static String get _platform =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  static Future<void> initialize() async {
    if (!isConfigured) return;
    try {
      final options = _options();
      if (options == null) return;
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.setAutoInitEnabled(true);
      final permission = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      _ready = permission.authorizationStatus ==
              AuthorizationStatus.authorized ||
          permission.authorizationStatus == AuthorizationStatus.provisional;

      _foregroundSubscription ??= FirebaseMessaging.onMessage.listen((message) {
        final title = message.notification?.title ?? 'افغان رسنۍ';
        final body = message.notification?.body ?? 'تاسې نوې خبرتیا لرئ.';
        final messenger = scaffoldMessengerKey.currentState;
        if (messenger != null) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('$title: $body'),
                duration: const Duration(seconds: 5),
              ),
            );
        }
      });
      _openedSubscription ??=
          FirebaseMessaging.onMessageOpenedApp.listen((message) {
        openedMessage.value = message;
      });
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) openedMessage.value = initialMessage;
      _tokenSubscription ??= messaging.onTokenRefresh.listen((token) {
        final api = _api;
        if (_ready && api != null) {
          unawaited(api.registerPushToken(token, _platform));
        }
      });
    } catch (_) {
      // The app remains usable without Firebase configuration or permission.
      _ready = false;
    }
  }

  static Future<void> bind(RasanayApi api, Map<String, dynamic> user) async {
    _api = api;
    if (!_ready || !_enabled || user['id'] == null) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // Apple requires an APNs token before FCM token requests.
        String? apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        for (var attempt = 0; apnsToken == null && attempt < 5; attempt++) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
          apnsToken = await FirebaseMessaging.instance.getAPNSToken();
        }
        if (apnsToken == null) return;
      }
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await api.registerPushToken(token, _platform);
      }
    } catch (_) {
      // A temporary Firebase/network issue must not block sign-in.
    }
  }

  static Future<void> unbind() async {
    final api = _api;
    _api = null;
    if (api == null || !_ready) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await api.unregisterPushToken(token);
      }
    } catch (_) {
      // The server registration will be refreshed on the next sign-in.
    }
  }

  static void consumeOpenedMessage() => openedMessage.value = null;

  static Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenSubscription = null;
    _foregroundSubscription = null;
    _openedSubscription = null;
    _api = null;
  }
}
