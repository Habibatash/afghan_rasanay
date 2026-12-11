import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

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
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static const String _backgroundTask = 'afghanRasanayNotificationPoll';
  static const String _backgroundUniqueName = 'afghan-rasanay-notification-poll';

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

  static Future<void> bind(Map<String, dynamic> user) async {
    if (user['id'] == null) return;
    if (defaultTargetPlatform != TargetPlatform.android || !_workReady) return;

    await requestLocalPermission();
    try {
      await Workmanager().registerPeriodicTask(
        _backgroundUniqueName,
        _backgroundTask,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (_) {
      // A temporary WorkManager issue must not block sign-in.
    }
  }

  static Future<void> unbind() async {
    if (defaultTargetPlatform == TargetPlatform.android && _workReady) {
      try {
        await Workmanager().cancelByUniqueName(_backgroundUniqueName);
      } catch (_) {}
    }
  }

  static Future<void> dispose() async {
    // WorkManager tasks are cancelled on sign-out. No foreground service is kept.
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
        final preview = type == 'moderation' && (item['detail']?.toString().isNotEmpty ?? false)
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
          payload: type + ':' + id,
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
          payload: 'message:' + id,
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
    final path = '${Directory.systemTemp.path}/afghan_rasanay_avatar_${_stableNotificationId(url)}.img';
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
