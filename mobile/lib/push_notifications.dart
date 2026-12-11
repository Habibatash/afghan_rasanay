import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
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

  static bool _workReady = false;
  static bool _firebaseReady = false;
  static bool _listenersReady = false;
  static RasanayApi? _activeApi;
  static String _activeUserId = '';
  static StreamSubscription<String>? _tokenRefreshSubscription;
  static StreamSubscription<RemoteMessage>? _foregroundSubscription;
  static StreamSubscription<RemoteMessage>? _openedSubscription;
  static final StreamController<Map<String, String>> _openedController =
      StreamController<Map<String, String>>.broadcast();

  static Stream<Map<String, String>> get onOpened => _openedController.stream;

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _deviceIdKey = 'rasanay_push_device_id_v1';
  static const String _backgroundTask = 'afghanRasanayNotificationPoll';
  static const String _backgroundUniqueName = 'afghan-rasanay-notification-poll';

  static const String _firebaseApiKey =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String _firebaseAppId =
      String.fromEnvironment('FIREBASE_APP_ID');
  static const String _firebaseSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String _firebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _firebaseStorageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get firebaseConfigurationPresent =>
      _firebaseApiKey.isNotEmpty &&
      _firebaseAppId.isNotEmpty &&
      _firebaseSenderId.isNotEmpty &&
      _firebaseProjectId.isNotEmpty;

  static FirebaseOptions? get _firebaseOptions {
    if (!firebaseConfigurationPresent) return null;
    return FirebaseOptions(
      apiKey: _firebaseApiKey,
      appId: _firebaseAppId,
      messagingSenderId: _firebaseSenderId,
      projectId: _firebaseProjectId,
      storageBucket:
          _firebaseStorageBucket.isEmpty ? null : _firebaseStorageBucket,
      iosBundleId: 'com.afghanrasanay.app',
    );
  }

  static Future<void> initialize() async {
    try {
      await _localNotifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (response) {
          unawaited(_handleLocalNotificationTap(response.payload));
        },
      );
      final launchDetails = await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        unawaited(_handleLocalNotificationTap(
          launchDetails?.notificationResponse?.payload,
        ));
      }
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            'afghan_rasanay_updates',
            'افغان رسنۍ خبرتیاوې',
            description: 'د تعقیب، پیغام، یادونې او ځواب خبرتیاوې',
            importance: Importance.high,
          ));
    } catch (_) {}

    final options = _firebaseOptions;
    if (options != null) {
      try {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(options: options);
        }
        _firebaseReady = true;
      } catch (_) {
        // Missing/mismatched Firebase project config must not block sign-in.
        _firebaseReady = false;
      }
    }

    if (_firebaseReady) {
      _installFirebaseListeners();
      try {
        final initial = await FirebaseMessaging.instance.getInitialMessage();
        if (initial != null) await _rememberOpenedMessage(initial);
      } catch (_) {}
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await Workmanager().initialize(notificationBackgroundDispatcher);
        _workReady = true;
      } catch (_) {
        _workReady = false;
      }
    }
  }

  static void _installFirebaseListeners() {
    if (!_firebaseReady || _listenersReady) return;
    _listenersReady = true;
    _foregroundSubscription =
        FirebaseMessaging.onMessage.listen(_showForegroundMessage);
    _openedSubscription =
        FirebaseMessaging.onMessageOpenedApp.listen(_rememberOpenedMessage);
    _tokenRefreshSubscription =
        FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      unawaited(_handleRefreshedToken(token));
    });
  }

  static Future<void> _rememberOpenedMessage(RemoteMessage message) async {
    final payload = <String, String>{
      for (final entry in message.data.entries)
        entry.key: entry.value.toString(),
    };
    if (payload.isEmpty) return;
    try {
      await _secureStorage.write(
        key: 'rasanay_last_push_opened',
        value: jsonEncode(payload),
      );
    } catch (_) {}
    if (!_openedController.isClosed) _openedController.add(payload);
  }

  static Future<void> _handleLocalNotificationTap(String? raw) async {
    if (raw == null || raw.isEmpty) return;
    Map<String, String>? payload;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        payload = decoded.map((key, value) =>
            MapEntry(key.toString(), value.toString()));
      }
    } catch (_) {}
    if (payload == null) {
      final separator = raw.indexOf(':');
      if (separator <= 0) return;
      payload = <String, String>{
        'type': raw.substring(0, separator),
        'id': raw.substring(separator + 1),
      };
    }
    if (payload.isEmpty) return;
    try {
      await _secureStorage.write(
        key: 'rasanay_last_push_opened',
        value: jsonEncode(payload),
      );
    } catch (_) {}
    if (!_openedController.isClosed) _openedController.add(payload);
  }

  static Future<Map<String, String>?> takeOpenedMessage() async {
    try {
      final raw = await _secureStorage.read(key: 'rasanay_last_push_opened');
      if (raw == null || raw.isEmpty) return null;
      await _secureStorage.delete(key: 'rasanay_last_push_opened');
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return decoded.map((key, value) =>
          MapEntry(key.toString(), value.toString()));
    } catch (_) {
      return null;
    }
  }

  static Future<void> _showForegroundMessage(RemoteMessage message) async {
    final title = (message.notification?.title ??
            message.data['title'] ??
            'افغان رسنۍ')
        .toString();
    final body =
        (message.notification?.body ?? message.data['body'] ?? '').toString();
    if (body.trim().isEmpty) return;

    final details = NotificationDetails(
      android: const AndroidNotificationDetails(
        'afghan_rasanay_updates',
        'افغان رسنۍ خبرتیاوې',
        channelDescription: 'د تعقیب، پیغام، یادونې او ځواب خبرتیاوې',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.social,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
    final messageId = message.messageId ??
        message.sentTime?.millisecondsSinceEpoch.toString() ??
        body;
    await _localNotifications.show(
      id: _stableNotificationId(messageId),
      title: title,
      body: body,
      notificationDetails: details,
      payload: jsonEncode(message.data),
    );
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

  static Future<String> _deviceId() async {
    final existing = await _secureStorage.read(key: _deviceIdKey);
    if (existing != null &&
        RegExp(r'^[a-fA-F0-9-]{16,80}$').hasMatch(existing)) {
      return existing;
    }
    final random = Random.secure();
    final value = List<int>.generate(16, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    final deviceId =
        '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
    await _secureStorage.write(key: _deviceIdKey, value: deviceId);
    return deviceId;
  }

  static String _platformName() {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return '';
  }

  static Future<bool> _registerTokenForActiveAccount(String token) async {
    final client = _activeApi;
    if (!_firebaseReady ||
        client == null ||
        _activeUserId.isEmpty ||
        token.isEmpty) {
      return false;
    }
    final platform = _platformName();
    if (platform.isEmpty) return false;
    try {
      await client.registerPushDevice(
        token: token,
        deviceId: await _deviceId(),
        platform: platform,
      );
      return true;
    } catch (_) {
      // WorkManager remains the delivery fallback until the next token bind.
      return false;
    }
  }

  static Future<void> _handleRefreshedToken(String token) async {
    final registered = await _registerTokenForActiveAccount(token);
    if (defaultTargetPlatform != TargetPlatform.android || !_workReady) return;
    try {
      if (registered) {
        await Workmanager().cancelByUniqueName(_backgroundUniqueName);
      } else {
        await Workmanager().registerPeriodicTask(
          _backgroundUniqueName,
          _backgroundTask,
          frequency: const Duration(minutes: 15),
          constraints: Constraints(networkType: NetworkType.connected),
        );
      }
    } catch (_) {}
  }

  static Future<void> bind(
    Map<String, dynamic> user,
    RasanayApi api,
  ) async {
    final userId = (user['id'] ?? '').toString();
    if (userId.isEmpty) return;

    _activeApi = api;
    _activeUserId = userId;

    var registered = false;
    if (_firebaseReady) {
      try {
        final permission = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
        if (permission.authorizationStatus != AuthorizationStatus.denied) {
          await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
            alert: false,
            badge: false,
            sound: false,
          );
          if (Platform.isIOS) {
            String? apnsToken;
            for (var attempt = 0; attempt < 5 && apnsToken == null; attempt++) {
              apnsToken = await FirebaseMessaging.instance.getAPNSToken();
              if (apnsToken == null && attempt < 4) {
                await Future<void>.delayed(const Duration(seconds: 1));
              }
            }
            if (apnsToken == null) {
              throw StateError('APNs token is not available yet.');
            }
          }
          final token = await FirebaseMessaging.instance.getToken();
          if (token != null && token.isNotEmpty) {
            registered = await _registerTokenForActiveAccount(token);
          }
        }
      } catch (_) {
        // APNs/FCM setup is optional in development builds.
      }
    }

    if (defaultTargetPlatform == TargetPlatform.android && _workReady) {
      try {
        if (registered) {
          await Workmanager().cancelByUniqueName(_backgroundUniqueName);
        } else {
          await requestLocalPermission();
          await Workmanager().registerPeriodicTask(
            _backgroundUniqueName,
            _backgroundTask,
            frequency: const Duration(minutes: 15),
            constraints: Constraints(networkType: NetworkType.connected),
          );
        }
      } catch (_) {
        // A temporary WorkManager issue must not block sign-in.
      }
    }
  }

  static Future<void> unbind([RasanayApi? api]) async {
    final client = api ?? _activeApi;
    if (_firebaseReady && client != null) {
      try {
        await client.unregisterPushDevice(deviceId: await _deviceId());
      } catch (_) {}
    }
    _activeApi = null;
    _activeUserId = '';

    if (defaultTargetPlatform == TargetPlatform.android && _workReady) {
      try {
        await Workmanager().cancelByUniqueName(_backgroundUniqueName);
      } catch (_) {}
    }
  }

  static Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenRefreshSubscription = null;
    _foregroundSubscription = null;
    _openedSubscription = null;
    _listenersReady = false;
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

      final pollData = await client.notificationPoll();
      final notificationItems = RasanayApi.list(pollData['notifications']);
      final messageItems = RasanayApi.list(pollData['messages']);
      final storageKey =
          'rasanay_background_seen_notification_ids_${activeSession.toLowerCase()}';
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

      final typeText = <String, String>{
        'like': tr('ستاسې پوسټ یې خوښ کړ.'),
        'repost': tr('ستاسې پوسټ یې بیا خپور کړ.'),
        'follow': tr('تاسې یې تعقیب کړل.'),
        'follow_accepted': tr('ستاسې د تعقیب غوښتنه ومنل شوه.'),
        'mention': tr('تاسې په یوه پوسټ کې یاد شوي یاست.'),
        'reply': tr('ستاسې پوسټ ته نوی ځواب راغی.'),
        'comment': tr('ستاسې پوسټ ته نوې تبصره راغله.'),
        'verification': tr('د حساب د تایید په اړه پرېکړه وشوه.'),
        'moderation': tr('د حساب په اړه مهمه خبرتیا راغله.'),
      };

      for (final value in notificationItems) {
        if (value is! Map) continue;
        final item = value.map((key, value) => MapEntry(key.toString(), value));
        final id = item['id']?.toString() ?? '';
        final seenId = 'notification:' + id;
        if (id.isEmpty || seen.contains(seenId)) continue;
        final type = (item['type'] ?? '').toString();
        final actor = item['user'] is Map ? item['user'] as Map : const {};
        final name = (actor['n'] ?? actor['name'] ?? tr('افغان رسنۍ')).toString();
        final preview = type == 'moderation' &&
                (item['detail']?.toString().isNotEmpty ?? false)
            ? item['detail'].toString()
            : (typeText[type] ?? tr('نوې خبرتیا راغله.'));
        final avatarPath = actor['avatar']?.toString() ?? '';
        final largeIcon = avatarPath.isEmpty
            ? null
            : await _downloadNotificationAvatar(client.imageUrl(avatarPath));
        final detail = NotificationDetails(
          android: AndroidNotificationDetails(
            'afghan_rasanay_updates',
            tr('افغان رسنۍ خبرتیاوې'),
            channelDescription: tr('د تعقیب، پیغام، یادونې او ځواب خبرتیاوې'),
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.social,
            largeIcon: largeIcon,
          ),
        );
        await notifications.show(
          id: _stableNotificationId(seenId),
          title: name.isEmpty ? tr('افغان رسنۍ') : name,
          body: preview,
          notificationDetails: detail,
          payload: jsonEncode({
            'type': type,
            'id': id,
            'recipient_id': activeSession,
            'post_id': item['post_id']?.toString() ?? '',
            'sender_id': actor['id']?.toString() ?? '',
            'sender_handle': actor['h']?.toString() ?? '',
            'sender_name': actor['n']?.toString() ?? '',
            'sender_avatar': avatarPath,
          }),
        );
        seen.add(seenId);
      }

      for (final value in messageItems) {
        if (value is! Map) continue;
        final item = value.map((key, value) => MapEntry(key.toString(), value));
        final id = item['id']?.toString() ?? '';
        final seenId = 'message:' + id;
        if (id.isEmpty || seen.contains(seenId)) continue;
        final sender = item['user'] is Map ? item['user'] as Map : const {};
        final name = (sender['n'] ?? sender['name'] ?? tr('افغان رسنۍ')).toString();
        final preview = (item['text'] ?? '').toString().trim();
        if (preview.isEmpty) continue;
        final avatarPath = sender['avatar']?.toString() ?? '';
        final largeIcon = avatarPath.isEmpty
            ? null
            : await _downloadNotificationAvatar(client.imageUrl(avatarPath));
        final detail = NotificationDetails(
          android: AndroidNotificationDetails(
            'afghan_rasanay_updates',
            tr('افغان رسنۍ خبرتیاوې'),
            channelDescription: tr('د تعقیب، پیغام، یادونې او ځواب خبرتیاوې'),
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.message,
            largeIcon: largeIcon,
            styleInformation: BigTextStyleInformation(preview),
          ),
        );
        await notifications.show(
          id: _stableNotificationId(seenId),
          title: name.isEmpty ? tr('افغان رسنۍ') : name,
          body: preview,
          notificationDetails: detail,
          payload: jsonEncode({
            'type': 'message',
            'id': id,
            'recipient_id': activeSession,
            'sender_id': sender['id']?.toString() ?? '',
            'sender_handle': sender['h']?.toString() ?? '',
            'sender_name': name,
            'sender_avatar': avatarPath,
          }),
        );
        seen.add(seenId);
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

Future<FilePathAndroidBitmap?> _downloadNotificationAvatar(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return null;
  final http = HttpClient()..connectionTimeout = const Duration(seconds: 7);
  try {
    final request = await http.getUrl(uri).timeout(const Duration(seconds: 8));
    request.headers.set(HttpHeaders.acceptHeader, 'image/*');
    final response = await request.close().timeout(const Duration(seconds: 8));
    if (response.statusCode != HttpStatus.ok) return null;
    final bytes = await consolidateHttpClientResponseBytes(response)
        .timeout(const Duration(seconds: 8));
    if (bytes.isEmpty || bytes.length > 700000) return null;
    final path =
        '${Directory.systemTemp.path}/afghan_rasanay_avatar_${_stableNotificationId(url)}.img';
    final file = File(path);
    await file.writeAsBytes(bytes, flush: true);
    return FilePathAndroidBitmap(file.path);
  } catch (_) {
    return null;
  } finally {
    http.close(force: true);
  }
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
