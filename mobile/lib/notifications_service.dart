import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'account_store.dart';
import 'api_client.dart';
import 'app_utils.dart';

class RasanayNotifications {
  RasanayNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static void Function(Map<String, String> data)? _notificationOpenHandler;
  static Map<String, String>? _pendingOpen;
  static const String _groupKey = 'afghan_rasanay_social';
  static const int _groupSummaryId = 0x41524653;
  static const String _groupCountPrefsKey = 'nawa_push_group_count_v1';
  static const String _groupLinesPrefsKey = 'nawa_push_group_lines_v1';
  static const String _groupEventsPrefsKey = 'nawa_push_group_events_v1';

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
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            'afghan_rasanay_push',
            tr('د نوا خبرتیاوې'),
            description: tr('د پیغامونو، خوښونو، تبصرو او تعقیب خبرتیاوې'),
            importance: Importance.max,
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

  static void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    if ((response.actionId ?? '').isEmpty) {
      _dispatchPayload(payload);
      return;
    }
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        final data = Map<String, dynamic>.from(decoded);
        data['action_id'] = response.actionId;
        if ((response.input ?? '').trim().isNotEmpty) {
          data['action_input'] = response.input!.trim();
        }
        dispatchRemoteOpen(data);
        return;
      }
    } catch (_) {}
    _dispatchPayload(payload);
  }

  static Future<Uint8List?> _downloadImageBytes(
    String url, {
    int maximumBytes = 512 * 1024,
  }) async {
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(milliseconds: 900);
      return await (() async {
        final request = await client!.getUrl(uri);
        request.headers.set(HttpHeaders.acceptHeader, 'image/*');
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok || response.contentLength > maximumBytes) return null;
        final bytes = await response.fold<List<int>>(
          <int>[],
          (buffer, chunk) {
            if (buffer.length + chunk.length > maximumBytes) {
              throw const FormatException('Notification image is too large.');
            }
            buffer.addAll(chunk);
            return buffer;
          },
        );
        if (bytes.isEmpty || bytes.length > maximumBytes) return null;
        return Uint8List.fromList(bytes);
      })().timeout(const Duration(seconds: 2));
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  static String _pushTitle({required String sender}) {
    // Keep the sender identity as the compact bold title.
    final name = sender.trim();
    return name.isEmpty ? tr('نوا') : name;
  }

  static List<AndroidNotificationAction> _actionsFor(
    String type,
    String postId,
  ) {
    if (type == 'follow') {
      return <AndroidNotificationAction>[
        AndroidNotificationAction(
          'follow',
          tr('تعقیب کړئ'),
          showsUserInterface: true,
        ),
      ];
    }
    if (type == 'message') {
      return <AndroidNotificationAction>[
        AndroidNotificationAction(
          'reply',
          tr('ځواب'),
          showsUserInterface: true,
          allowGeneratedReplies: true,
          inputs: <AndroidNotificationActionInput>[
            AndroidNotificationActionInput(label: tr('ځواب ولیکئ')),
          ],
        ),
      ];
    }
    if (postId.isNotEmpty) {
      return <AndroidNotificationAction>[
        AndroidNotificationAction(
          'reply',
          tr('ځواب'),
          showsUserInterface: true,
          allowGeneratedReplies: true,
          inputs: <AndroidNotificationActionInput>[
            AndroidNotificationActionInput(label: tr('ځواب ولیکئ')),
          ],
        ),
        AndroidNotificationAction(
          'repost',
          tr('بیا پوسټ'),
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          'like',
          tr('خوښول'),
          showsUserInterface: true,
        ),
      ];
    }
    return const <AndroidNotificationAction>[];
  }

  static Future<void> _showGroupSummary(String latestTitle, String eventKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final seenEvents = prefs.getStringList(_groupEventsPrefsKey) ?? <String>[];
    var count = prefs.getInt(_groupCountPrefsKey) ?? 0;
    final isNewEvent = !seenEvents.contains(eventKey);
    if (isNewEvent) {
      seenEvents.add(eventKey);
      if (seenEvents.length > 500) {
        seenEvents.removeRange(0, seenEvents.length - 500);
      }
      count++;
      await prefs.setStringList(_groupEventsPrefsKey, seenEvents);
      await prefs.setInt(_groupCountPrefsKey, count);
      final lines = prefs.getStringList(_groupLinesPrefsKey) ?? <String>[];
      lines.add(latestTitle);
      if (lines.length > 5) lines.removeRange(0, lines.length - 5);
      await prefs.setStringList(_groupLinesPrefsKey, lines);
    }
    final lines = prefs.getStringList(_groupLinesPrefsKey) ?? <String>[];
    final inbox = InboxStyleInformation(
      List<String>.unmodifiable(lines),
      contentTitle: tr('نوا'),
      summaryText: '$count ${tr('خبرتیاوې')}',
    );
    final details = AndroidNotificationDetails(
      'afghan_rasanay_push',
      tr('د نوا خبرتیاوې'),
      channelDescription: tr('د ټولنیزو خبرتیاوو ډله'),
      importance: Importance.max,
      priority: Priority.high,
      groupKey: _groupKey,
      setAsGroupSummary: true,
      onlyAlertOnce: true,
      styleInformation: inbox,
    );
    await _plugin.show(
      id: _groupSummaryId,
      title: tr('نوا'),
      body: '$count ${tr('خبرتیاوې')}',
      notificationDetails: NotificationDetails(android: details),
    );
  }

  static int _notificationId(String type, String id) {
    final numeric = int.tryParse(id);
    final base = numeric ?? id.hashCode.abs();
    return ((base * 2) + (type == 'message' ? 1 : 0)) & 0x7fffffff;
  }

  static String _fallbackDetail(String type) {
    switch (type) {
      case 'like':
        return tr('ستاسو پوسټ یې خوښ کړ.');
      case 'reply':
        return tr('ستاسو پوسټ ته یې تبصره یا ځواب ولیکه.');
      case 'follow':
        return tr('تاسو یې تعقیب کړئ.');
      case 'follow_accepted':
        return tr('ستاسو د تعقیب غوښتنه یې ومنله.');
      case 'mention':
        return tr('تاسو یې په یوه خپرونه کې یاد کړئ.');
      case 'repost':
      case 'quote':
        return tr('ستاسو پوسټ یې بیا خپور کړ.');
      default:
        return tr('تاسو ته نوې خبرتیا راغلې ده.');
    }
  }

  static Future<void> showEvent({
    required String id,
    required String type,
    required String sender,
    required String body,
    required String avatarUrl,
    String actorHandle = '',
    String recipientHandle = '',
    String postImageUrl = '',
    Map<String, String>? payloadData,
  }) async {
    await initialize();
    final imageBytes = await Future.wait<Uint8List?>([
      _downloadImageBytes(avatarUrl),
      _downloadImageBytes(postImageUrl, maximumBytes: 2 * 1024 * 1024),
    ]);
    final actorBytes = imageBytes[0];
    final postBytes = imageBytes[1];
    final actorIcon = actorBytes == null ? null : ByteArrayAndroidBitmap(actorBytes);
    final displayTitle = _pushTitle(sender: sender);
    final style = postBytes == null
        ? BigTextStyleInformation(body)
        : BigPictureStyleInformation(
            ByteArrayAndroidBitmap(postBytes),
            largeIcon: actorIcon,
            contentTitle: displayTitle,
            summaryText: body,
            hideExpandedLargeIcon: false,
          );
    final android = AndroidNotificationDetails(
      'afghan_rasanay_push',
      'د نوا خبرتیاوې',
      channelDescription: 'د پیغامونو، خوښونو، تبصرو او تعقیب خبرتیاوې',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'نوا',
      subText: recipientHandle.replaceFirst(RegExp(r'^@'), '').trim().isEmpty
          ? null
          : '@${recipientHandle.replaceFirst(RegExp(r'^@'), '').trim()}',
      styleInformation: style,
      largeIcon: actorIcon,
      actions: _actionsFor(type, (payloadData?['post_id'] ?? '').trim()),
      groupKey: _groupKey,
      category: type == 'message'
          ? AndroidNotificationCategory.message
          : AndroidNotificationCategory.social,
      visibility: NotificationVisibility.private,
    );
    final payload = <String, String>{
      'type': type,
      'notification_type': type,
      'id': id,
      'actor_name': sender,
      'actor_handle': actorHandle,
      'actor_avatar_url': avatarUrl,
      'recipient_handle': recipientHandle,
      if (postImageUrl.isNotEmpty) 'post_image_url': postImageUrl,
      ...?payloadData,
    };
    await _plugin.show(
      id: _notificationId(type, id),
      title: displayTitle,
      body: body,
      notificationDetails: NotificationDetails(android: android),
      payload: jsonEncode(payload),
    );
    await _showGroupSummary(displayTitle, '$type:$id');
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
        final sender = RasanayApi.str(user['n'], 'نوا');
        final avatar = api.imageUrl(RasanayApi.str(user['avatar']));
        final type = RasanayApi.str(item['type'], 'activity');
        final detail = RasanayApi.str(item['detail']);
        final post = RasanayApi.map(item['post']);
        final postImage = RasanayApi.str(post['img']);
        await RasanayNotifications.showEvent(
          id: id,
          type: type,
          sender: sender,
          body: detail.isEmpty
              ? RasanayNotifications._fallbackDetail(type)
              : detail,
          avatarUrl: avatar,
          actorHandle: RasanayApi.str(user['h']),
          recipientHandle: await AccountStore.handleFor(accountId) ?? '',
          postImageUrl: postImage.isEmpty ? '' : api.imageUrl(postImage),
          payloadData: {
            'sender_id': RasanayApi.str(user['id']),
            'actor_id': RasanayApi.str(user['id']),
            'post_id': RasanayApi.str(item['post_id']),
          },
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
          body: body.isEmpty ? 'تاسو ته نوی پیغام راغلی دی.' : body,
          avatarUrl: avatar,
          actorHandle: RasanayApi.str(user['h']),
          recipientHandle: await AccountStore.handleFor(accountId) ?? '',
          payloadData: {
            'sender_id': RasanayApi.str(user['id']),
            'actor_id': RasanayApi.str(user['id']),
            'notification_type': 'message',
          },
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
