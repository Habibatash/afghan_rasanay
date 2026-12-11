import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';

import 'api_client.dart';
import 'app_utils.dart' hide Text;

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
  static bool _workReady = false;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static const String _backgroundTask = 'afghanRasanayNotificationPoll';
  static const String _backgroundUniqueName = 'afghan-rasanay-notification-poll';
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
    try {
      await _localNotifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(AndroidNotificationChannel(
            'afghan_rasanay_updates',
            tr('افغان رسنۍ خبرتیاوې'),
            description: tr('د تعقیب، پیغام، یادونې او ځواب خبرتیاوې'),
            importance: Importance.high,
          ));
    } catch (_) {}
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await Workmanager().initialize(notificationBackgroundDispatcher);
        _workReady = true;
      } catch (_) {
        _workReady = false;
      }
    }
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
        final title = message.notification?.title ?? tr('افغان رسنۍ');
        final body = message.notification?.body ?? tr('تاسې نوې خبرتیا لرئ.');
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

  static Future<bool> requestLocalPermission() async {
    try {
      final android = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> bind(RasanayApi api, Map<String, dynamic> user) async {
    _api = api;
    if (defaultTargetPlatform == TargetPlatform.android) {
      await requestLocalPermission();
    }
    if (defaultTargetPlatform == TargetPlatform.android && _workReady) {
      try {
        await Workmanager().registerPeriodicTask(
          _backgroundUniqueName,
          _backgroundTask,
          frequency: const Duration(minutes: 15),
          constraints: Constraints(networkType: NetworkType.connected),
        );
      } catch (_) {}
    }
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
    if (defaultTargetPlatform == TargetPlatform.android && _workReady) {
      try { await Workmanager().cancelByUniqueName(_backgroundUniqueName); } catch (_) {}
    }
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


@pragma('vm:entry-point')
void notificationBackgroundDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    ui.DartPluginRegistrant.ensureInitialized();
    if (task != 'afghanRasanayNotificationPoll') return true;

    RasanayApi? client;
    try {
      final activeSession = await SavedAccountStore.activeHandle();
      if (activeSession == null || activeSession.isEmpty) return true;

      client = await RasanayApi.create(accountKey: activeSession);
      final settings = await client.settings();
      AppLanguage.set((settings['language'] ?? 'ps').toString());

      final page = await client.notifications(tab: 'all');
      final items = RasanayApi.list(page['items'] ?? page['notifications']);
      final storageKey = 'rasanay_background_seen_notification_ids_${activeSession.toLowerCase()}';
      const secure = FlutterSecureStorage();
      final previous = await secure.read(key: storageKey);
      final decoded = previous == null ? <dynamic>[] : _decodeSeenIds(previous);
      final seen = decoded.map((value) => value.toString()).toSet();

      final notifications = FlutterLocalNotificationsPlugin();
      await notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'afghan_rasanay_updates',
          tr('افغان رسنۍ خبرتیاوې'),
          channelDescription: tr('د تعقیب، پیغام، یادونې او ځواب خبرتیاوې'),
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.social,
        ),
      );

      final typeText = <String, String>{
        'follow': tr('یو کس مو تعقیب کړ.'),
        'follow_accepted': tr('ستاسې د تعقیب غوښتنه ومنل شوه.'),
        'message': tr('تاسې ته نوی پیغام راغی.'),
        'mention': tr('تاسې په یوه پوسټ کې یاد شوي یاست.'),
        'reply': tr('ستاسې پوسټ ته نوی ځواب راغی.'),
        'comment': tr('ستاسې پوسټ ته نوې تبصره راغله.'),
      };

      for (final value in items) {
        if (value is! Map) continue;
        final item = value.map((key, value) => MapEntry(key.toString(), value));
        if (item['read'] == true || item['read'] == 1 || item['read'] == '1') {
          continue;
        }
        final type = (item['type'] ?? item['kind'] ?? '').toString();
        final body = typeText[type];
        if (body == null) continue;

        final rawIds = item['ids'] is List
            ? (item['ids'] as List)
            : (item['id'] == null ? <dynamic>[] : <dynamic>[item['id']]);
        final freshIds = rawIds
            .map((id) => id.toString())
            .where((id) => id.isNotEmpty && !seen.contains(id))
            .toList();
        if (freshIds.isEmpty) continue;

        final actors = item['actors'] is List ? item['actors'] as List : const [];
        final actor = actors.isNotEmpty && actors.first is Map
            ? actors.first as Map
            : item['actor'] is Map
                ? item['actor'] as Map
                : item['user'] is Map
                    ? item['user'] as Map
                    : const {};
        final name = (actor['n'] ?? actor['name'] ?? tr('افغان رسنۍ')).toString();
        final displayBody = actors.length > 1
            ? name + ' ' + tr('او نورو: ') + body
            : body;
        final notificationId = _stableNotificationId(freshIds.first);
        await notifications.show(
          id: notificationId,
          title: name.isEmpty ? tr('افغان رسنۍ') : name,
          body: displayBody,
          notificationDetails: details,
          payload: type + ':' + freshIds.first,
        );
        seen.addAll(freshIds);
      }

      final kept = seen.toList();
      final recent = kept.length > 250
          ? kept.sublist(kept.length - 250)
          : kept;
      await secure.write(key: storageKey, value: jsonEncode(recent));
      return true;
    } catch (_) {
      return false;
    } finally {
      client?.close();
    }
  });
}

List<dynamic> _decodeSeenIds(String value) {
  try {
    final decoded = jsonDecode(value);
    return decoded is List ? decoded : <dynamic>[];
  } catch (_) {
    return <dynamic>[];
  }
}

int _stableNotificationId(String value) {
  var hash = 0x811c9dc5;
  for (final unit in value.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash;
}
