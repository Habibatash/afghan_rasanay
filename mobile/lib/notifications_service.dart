import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import 'account_store.dart';
import 'api_client.dart';

class RasanayNotifications {
  RasanayNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static void Function(Map<String, String> data)? _notificationOpenHandler;
  static Map<String, String>? _pendingOpen;

  static void setNotificationOpenHandler(
    void Function(Map<String, String> data)? handler,
  ) {
    _notificationOpenHandler = handler;
    final pending = _pendingOpen;
    if (handler != null && pending != null) {
      _pendingOpen = null;
      handler(pending);
    }
  }

  static void dispatchRemoteOpen(Map<String, dynamic> data) {
    final normalized = <String, String>{};
    data.forEach((key, value) {
      if (value != null) normalized[key] = value.toString();
    });
    if (normalized.isEmpty) return;
    final handler = _notificationOpenHandler;
    if (handler == null) {
      _pendingOpen = normalized;
    } else {
      handler(normalized);
    }
  }

  static void _dispatchPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        dispatchRemoteOpen(Map<String, dynamic>.from(decoded));
        return;
      }
    } catch (_) {}
    final split = payload.split(':');
    if (split.length >= 2) {
      dispatchRemoteOpen({'type': split.first, 'id': split.sublist(1).join(':')});
    }
  }

  static Future<void> initialize({bool checkLaunchDetails = true}) async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        _dispatchPayload(response.payload);
      },
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            'afghan_rasanay_push',
            'د افغان رسنۍ خبرتیاوې',
            description: 'د پیغامونو، خوښونو، تبصرو او تعقیب خبرتیاوې',
            importance: Importance.high,
          ),
        );
    if (checkLaunchDetails) {
      try {
        final launch = await _plugin.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp == true) {
          _dispatchPayload(launch?.notificationResponse?.payload);
        }
      } catch (_) {}
    }
    _initialized = true;
  }

  static Future<bool?> requestPermission() async {
    await initialize();
    return _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static Future<Uint8List?> _avatarBytes(String url) async {
    if (url.isEmpty) return null;
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.acceptHeader, 'image/*');
      final response = await request.close().timeout(const Duration(seconds: 3));
      if (response.statusCode != HttpStatus.ok) return null;
      if (response.contentLength > 512 * 1024) return null;
      final bytes = await response.fold<List<int>>(
        <int>[],
        (buffer, chunk) => buffer..addAll(chunk),
      ).timeout(const Duration(seconds: 3));
      if (bytes.isEmpty || bytes.length > 512 * 1024) return null;
      return Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  static int _notificationId(String type, String id) {
    final numeric = int.tryParse(id);
    final base = numeric ?? id.hashCode.abs();
    return ((base * 2) + (type == 'message' ? 1 : 0)) & 0x7fffffff;
  }

  static String _fallbackDetail(String type) {
    switch (type) {
      case 'like':
        return 'ستاسې پوسټ یې خوښ کړ.';
      case 'reply':
        return 'ستاسې پوسټ ته یې تبصره یا ځواب ولیکه.';
      case 'follow':
        return 'تاسې یې تعقیب کړئ.';
      case 'follow_accepted':
        return 'ستاسې د تعقیب غوښتنه یې ومنله.';
      case 'mention':
        return 'تاسې یې په یوه خپرونه کې یاد کړئ.';
      case 'repost':
      case 'quote':
        return 'ستاسې پوسټ یې بیا خپور کړ.';
      default:
        return 'تاسې ته نوې خبرتیا راغلې ده.';
    }
  }

  static Future<void> showEvent({
    required String id,
    required String type,
    required String sender,
    required String body,
    required String avatarUrl,
    Map<String, String>? payloadData,
  }) async {
    await initialize();
    final bytes = await _avatarBytes(avatarUrl);
    final android = AndroidNotificationDetails(
      'afghan_rasanay_push',
      'د افغان رسنۍ خبرتیاوې',
      channelDescription: 'د پیغامونو، خوښونو، تبصرو او تعقیب خبرتیاوې',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'افغان رسنۍ',
      styleInformation: BigTextStyleInformation(body),
      largeIcon: bytes == null ? null : ByteArrayAndroidBitmap(bytes),
      category: type == 'message'
          ? AndroidNotificationCategory.message
          : AndroidNotificationCategory.social,
      visibility: NotificationVisibility.private,
    );
    await _plugin.show(
      id: _notificationId(type, id),
      title: sender.isEmpty ? 'افغان رسنۍ' : sender,
      body: body,
      notificationDetails: NotificationDetails(android: android),
      payload: jsonEncode(payloadData ?? <String, String>{
        'type': type,
        'id': id,
      }),
    );
  }
}

@pragma('vm:entry-point')
void afghanRasanayBackgroundDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await RasanayNotifications.initialize(checkLaunchDetails: false);

    final accountId = await AccountStore.activeAccountId();
    if (accountId == null || accountId.isEmpty) return true;

    final cursors = await AccountStore.notificationCursors(accountId);
    final cookieScope = await AccountStore.cookieScopeForAccountId(accountId);
    final api = await RasanayApi.create(accountKey: cookieScope);
    var nextNotification = cursors['notification_id'] ?? 0;
    var nextMessage = cursors['message_id'] ?? 0;
    try {
      final data = await api.notificationPoll(
        afterNotificationId: nextNotification,
        afterMessageId: nextMessage,
      );
      final notifications = RasanayApi.list(data['notifications'])
          .map((value) => RasanayApi.map(value))
          .toList();
      for (final item in notifications) {
        final id = (item['id'] ?? '').toString();
        final user = RasanayApi.map(item['user']);
        final sender = RasanayApi.str(user['n'], 'افغان رسنۍ');
        final avatar = api.imageUrl(RasanayApi.str(user['avatar']));
        final type = RasanayApi.str(item['type'], 'activity');
        final detail = RasanayApi.str(item['detail']);
        await RasanayNotifications.showEvent(
          id: id,
          type: type,
          sender: sender,
          body: detail.isEmpty
              ? RasanayNotifications._fallbackDetail(type)
              : detail,
          avatarUrl: avatar,
        );
        final parsed = int.tryParse(id) ?? nextNotification;
        if (parsed > nextNotification) nextNotification = parsed;
      }

      final messages = RasanayApi.list(data['messages'])
          .map((value) => RasanayApi.map(value))
          .toList();
      for (final item in messages) {
        final id = (item['id'] ?? '').toString();
        final user = RasanayApi.map(item['user']);
        final sender = RasanayApi.str(user['n'], 'نوی پیغام');
        final avatar = api.imageUrl(RasanayApi.str(user['avatar']));
        final body = RasanayApi.str(item['text']);
        await RasanayNotifications.showEvent(
          id: id,
          type: 'message',
          sender: 'پیغام له ' + sender,
          body: body.isEmpty ? 'تاسې ته نوی پیغام راغلی دی.' : body,
          avatarUrl: avatar,
        );
        final parsed = int.tryParse(id) ?? nextMessage;
        if (parsed > nextMessage) nextMessage = parsed;
      }

      await AccountStore.saveNotificationCursors(
        accountId,
        notificationId: nextNotification,
        messageId: nextMessage,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      api.close();
    }
  });
}

class AfghanRasanayNotificationScheduler {
  static Future<void> initialize() async {
    await Workmanager().initialize(afghanRasanayBackgroundDispatcher);
    await Workmanager().registerPeriodicTask(
      'afghan-rasanay-activity-poll',
      'afghanRasanayNotificationPoll',
      frequency: const Duration(minutes: 15),
      initialDelay: const Duration(minutes: 1),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }
}
