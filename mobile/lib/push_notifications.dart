import 'dart:convert';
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

  static Future<void> bind(RasanayApi api, Map<String, dynamic> user) async {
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

      final page = await client.notifications(tab: 'all');
      final items = RasanayApi.list(page['items'] ?? page['notifications']);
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
        await notifications.show(
          id: _stableNotificationId(freshIds.first),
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
