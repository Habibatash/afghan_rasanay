import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';

import 'account_store.dart';
import 'api_client.dart';
import 'notifications_service.dart';

/// Firebase is optional at runtime: if native configuration, internet access,
/// permissions or Firebase are unavailable, the existing app and WorkManager
/// fallback continue to operate.
class FirebasePushService {
  FirebasePushService._();

  static bool _ready = false;
  static bool _notificationAllowed = false;
  static Future<void>? _initializing;
  static Future<bool>? _permissionRequest;
  static String? _registeredToken;
  static RasanayApi? _api;
  static String? _accountId;
  static String? _token;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<RemoteMessage>? _foregroundSubscription;
  static StreamSubscription<RemoteMessage>? _openedSubscription;

  static bool get isReady => _ready;

  static FirebaseOptions? _firebaseOptionsFromBuildDefines() {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
    if (apiKey.isEmpty || appId.isEmpty || senderId.isEmpty || projectId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket: storageBucket.isEmpty ? null : storageBucket,
    );
  }

  static Future<void> initialize() {
    if (!Platform.isAndroid || _ready) return Future<void>.value();
    final pending = _initializing;
    if (pending != null) return pending;
    late final Future<void> operation;
    operation = _initializeOnce().whenComplete(() {
      if (identical(_initializing, operation)) _initializing = null;
    });
    _initializing = operation;
    return operation;
  }

  static Future<void> _initializeOnce() async {
    if (_ready) return;
    try {
      if (Firebase.apps.isEmpty) {
        final options = _firebaseOptionsFromBuildDefines();
        if (options == null) {
          await Firebase.initializeApp().timeout(const Duration(seconds: 8));
        } else {
          await Firebase.initializeApp(options: options).timeout(const Duration(seconds: 8));
        }
      }
      FirebaseMessaging.onBackgroundMessage(
        afghanRasanayFirebaseBackgroundHandler,
      );
      _ready = true;
    } catch (_) {
      // The non-Firebase app must still start normally.
      _ready = false;
    }
  }

  static Future<void> bindAccount(RasanayApi api, String accountId) async {
    if (!Platform.isAndroid || accountId.trim().isEmpty) return;
    if (!_ready) await initialize();
    if (!_ready) return;
    final normalizedId = accountId.trim();
    if (_accountId != null && _accountId != normalizedId) {
      await unregister();
    }
    _api = api;
    _accountId = normalizedId;

    try {
      // Binding an account must never display a permission prompt. Query the
      // existing notification state and register only after the user opts in.
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings()
          .timeout(const Duration(seconds: 5));
      _notificationAllowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (_notificationAllowed) {
        final token = await FirebaseMessaging.instance
            .getToken()
            .timeout(const Duration(seconds: 5));
        if (token != null && token.trim().isNotEmpty) {
          _token = token.trim();
          await _registerToken(_token!);
        }
      }
    } catch (_) {
      _notificationAllowed = false;
      // Permission/token lookup failure is non-fatal; foreground app still works.
    }

    _tokenSubscription ??= FirebaseMessaging.instance.onTokenRefresh.listen(
      (token) {
        if (!_notificationAllowed) return;
        _token = token;
        _registeredToken = null;
        unawaited(_registerToken(token));
      },
      onError: (_) {},
    );
    _foregroundSubscription ??= FirebaseMessaging.onMessage.listen(
      (message) => displayRemoteMessage(message),
      onError: (_) {},
    );
    _openedSubscription ??= FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => RasanayNotifications.dispatchRemoteOpen(message.data),
      onError: (_) {},
    );

    try {
      final initial = await FirebaseMessaging.instance
          .getInitialMessage()
          .timeout(const Duration(seconds: 3));
      if (initial != null) {
        RasanayNotifications.dispatchRemoteOpen(initial.data);
      }
    } catch (_) {}
  }

  static Future<bool?> areNotificationsEnabled() async {
    if (!Platform.isAndroid) return true;
    if (!_ready) await initialize();
    if (!_ready) return null;
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings()
          .timeout(const Duration(seconds: 5));
      _notificationAllowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (_notificationAllowed) {
        final token = await FirebaseMessaging.instance
            .getToken()
            .timeout(const Duration(seconds: 5));
        if (token != null && token.trim().isNotEmpty) {
          _token = token.trim();
          await _registerToken(_token!);
        }
      }
      return _notificationAllowed;
    } catch (_) {
      // If Firebase cannot report permission state, defer the opt-in prompt.
      return null;
    }
  }

  static Future<bool> requestPermission() {
    final pending = _permissionRequest;
    if (pending != null) return pending;
    final request = _requestPermission();
    _permissionRequest = request;
    return request.whenComplete(() {
      if (identical(_permissionRequest, request)) _permissionRequest = null;
    });
  }

  static Future<bool> _requestPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      // Request Android 13+ POST_NOTIFICATIONS before Firebase bootstrap.
      // Firebase may be unavailable when release-time credentials are absent.
      var osPermission = await Permission.notification.status;
      if (!osPermission.isGranted) {
        osPermission = await Permission.notification.request();
      }
      if (!osPermission.isGranted) return false;

      if (!_ready) await initialize();
      if (!_ready) return false;
      await RasanayNotifications.initialize();
      var settings = await FirebaseMessaging.instance
          .getNotificationSettings()
          .timeout(const Duration(seconds: 5));
      _notificationAllowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      // Do not ask Android again when POST_NOTIFICATIONS is already granted.
      if (!_notificationAllowed) {
        settings = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        ).timeout(const Duration(seconds: 8));
        _notificationAllowed =
            settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
      }
      if (!_notificationAllowed) return false;
      final token = await FirebaseMessaging.instance.getToken()
          .timeout(const Duration(seconds: 8));
      if (token != null && token.trim().isNotEmpty) {
        _token = token.trim();
        await _registerToken(_token!);
      }
      return true;
    } catch (_) {
      _notificationAllowed = false;
      return false;
    }
  }

  static Future<void> _registerToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty) return;
    _token = clean;
    final api = _api;
    final accountId = _accountId;
    if (!_ready || !_notificationAllowed || api == null || accountId == null) return;
    if (_registeredToken == clean) return;
    try {
      await api.savePushToken(
        clean,
        platform: Platform.isAndroid ? 'android' : 'ios',
      ).timeout(const Duration(seconds: 5));
      if (identical(_api, api) && _accountId == accountId && _token == clean) {
        _registeredToken = clean;
      }
    } catch (_) {
      // Registration is retried on account rebinding or when the app resumes.
    }
  }

  static Future<void> unregister() async {
    final api = _api;
    final token = _token;
    if (api != null && token != null && token.isNotEmpty) {
      try {
        await api.removePushToken(token).timeout(const Duration(seconds: 3));
      } catch (_) {
        // The server's token upsert on the next login will also rebind ownership.
      }
    }
    _api = null;
    _accountId = null;
    _token = null;
    _registeredToken = null;
  }

  static Future<void> advanceFallbackCursor(
    Map<String, dynamic> data, {
    String? accountId,
  }) async {
    try {
      final owner = accountId ?? _accountId ?? await AccountStore.activeAccountId();
      if (owner == null || owner.isEmpty) return;
      final current = await AccountStore.notificationCursors(owner);
      final incomingNotification = int.tryParse('${data['notification_id'] ?? ''}') ?? 0;
      final incomingMessage = int.tryParse('${data['message_id'] ?? ''}') ?? 0;
      final oldNotification = current['notification_id'] ?? 0;
      final oldMessage = current['message_id'] ?? 0;
      final nextNotification = incomingNotification > oldNotification ? incomingNotification : oldNotification;
      final nextMessage = incomingMessage > oldMessage ? incomingMessage : oldMessage;
      if (nextNotification != oldNotification || nextMessage != oldMessage) {
        await AccountStore.saveNotificationCursors(
          owner,
          notificationId: nextNotification,
          messageId: nextMessage,
        );
      }
    } catch (_) {
      // The next WorkManager poll remains available as a fallback.
    }
  }

  static Future<void> displayRemoteMessage(RemoteMessage message) async {
    final raw = message.data;
    final data = <String, dynamic>{};
    raw.forEach((key, value) => data[key] = value);
    final activeAccountId = await AccountStore.activeAccountId();
    final targetAccountId = _value(data['recipient_id']);
    if (activeAccountId == null || activeAccountId.isEmpty ||
        (targetAccountId.isNotEmpty && targetAccountId != activeAccountId)) {
      return;
    }
    await advanceFallbackCursor(data, accountId: activeAccountId);
    final type = _value(
      data['notification_type'],
      _value(data['type'], 'message'),
    );
    final sender = _value(
      data['actor_name'],
      _value(data['sender_name'], message.notification?.title ?? 'نوا'),
    );
    final detail = _value(data['body'], message.notification?.body ?? '');
    final actorHandle = _value(data['actor_handle'], _value(data['sender_handle']));
    final avatar = _value(
      data['actor_avatar_url'],
      _value(data['sender_avatar_url'], _value(data['sender_avatar'])),
    );
    final recipientHandle = _value(data['recipient_handle']);
    final postImage = _value(data['post_image_url'], _value(data['post_thumbnail_url']));
    final id = _value(
      data['message_id'],
      _value(data['notification_id'], message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString()),
    );
    final payload = <String, String>{};
    data.forEach((key, value) => payload[key] = value.toString());
    payload['type'] = type;
    payload['id'] = id;
    await RasanayNotifications.showEvent(
      id: id,
      type: type,
      sender: sender,
      body: detail.isEmpty ? 'تاسو ته نوې خبرتیا راغلې ده.' : detail,
      avatarUrl: avatar,
      actorHandle: actorHandle,
      recipientHandle: recipientHandle,
      postImageUrl: postImage,
      payloadData: payload,
    );
  }

  static String _value(dynamic value, [String fallback = '']) {
    final result = value?.toString().trim() ?? '';
    return result.isEmpty ? fallback : result;
  }
}

@pragma('vm:entry-point')
Future<void> afghanRasanayFirebaseBackgroundHandler(
  RemoteMessage message,
) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    await RasanayNotifications.initialize(checkLaunchDetails: false);
    final data = <String, dynamic>{};
    message.data.forEach((key, value) => data[key] = value);
    final activeAccountId = await AccountStore.activeAccountId();
    final targetAccountId = (data['recipient_id'] ?? '').toString();
    if (activeAccountId == null || activeAccountId.isEmpty ||
        (targetAccountId.isNotEmpty && targetAccountId != activeAccountId)) {
      return;
    }
    await FirebasePushService.advanceFallbackCursor(data, accountId: activeAccountId);
    // A notification payload is shown by Android itself while the app is in
    // the background or terminated. Render only data-only messages locally
    // to avoid duplicate status-bar notifications.
    if (message.notification == null) {
      await FirebasePushService.displayRemoteMessage(message);
    }
  } catch (_) {
    // Background notification failures never affect the original social action.
  }
}
