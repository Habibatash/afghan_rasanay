import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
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
  static final List<String> _groupLines = <String>[];
  static int _groupCount = 0;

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
      client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 3));
      request.headers.set(HttpHeaders.acceptHeader, 'image/*');
      final response = await request.close().timeout(const Duration(seconds: 3));
      if (response.statusCode != HttpStatus.ok) return null;
      if (response.contentLength > maximumBytes) return null;
      final bytes = await response.fold<List<int>>(
        <int>[],
        (buffer, chunk) => buffer..addAll(chunk),
      ).timeout(const Duration(seconds: 3));
      if (bytes.isEmpty || bytes.length > maximumBytes) return null;
      return Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  static String _pushTitle({
    required String type,
    required String sender,
    required String actorHandle,
  }) {
    final name = sender.isEmpty ? tr('نوا') : sender;
    final handle = actorHandle.replaceFirst(RegExp(r'^@'), '').trim();
    switch (type) {
      case 'follow':
        final who = handle.isEmpty ? name : '@$handle';
        return '$who ${tr('اوس تاسو تعقیبوي')}';
      case 'like':
        return '$name ${tr('خوښ شو')}';
      case 'reply':
      case 'comment':
        return '$name ${tr('ستاسو پوسټ ته ځواب ورکړ')}';
      case 'message':
        return '${tr('نوی پیغام')} · $name';
      case 'repost':
        return '$name ${tr('ستاسو پوسټ بیا خپور کړ')}';
      case 'quote':
        return '$name ${tr('ستاسو پوسټ نقل قول کړ')}';
      default:
        return name;
    }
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

  static Future<void> _showGroupSummary(String latestTitle) async {
    _groupCount++;
    _groupLines.add(latestTitle);
    if (_groupLines.length > 5) _groupLines.removeAt(0);
    final inbox = InboxStyleInformation(
      List<String>.unmodifiable(_groupLines),
      contentTitle: tr('نوا'),
      summaryText: '$_groupCount ${tr('خبرتیاوې')}',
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
      body: '$_groupCount ${tr('خبرتیاوې')}',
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
        return tr('ستاسې پوسټ یې خوښ کړ.');
      case 'reply':
        return tr('ستاسې پوسټ ته یې تبصره یا ځواب ولیکه.');
      case 'follow':
        return tr('تاسې یې تعقیب کړئ.');
      case 'follow_accepted':
        return tr('ستاسې د تعقیب غوښتنه یې ومنله.');
      case 'mention':
        return tr('تاسې یې په یوه خپرونه کې یاد کړئ.');
      case 'repost':
      case 'quote':
        return tr('ستاسې پوسټ یې بیا خپور کړ.');
      default:
        return tr('تاسې ته نوې خبرتیا راغلې ده.');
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
    final actorBytes = await _downloadImageBytes(avatarUrl);
    final postBytes = postImageUrl.trim().isEmpty
        ? null
        : await _downloadImageBytes(
            postImageUrl,
            maximumBytes: 2 * 1024 * 1024,
          );
    final actorIcon = actorBytes == null ? null : ByteArrayAndroidBitmap(actorBytes);
    final displayTitle = _pushTitle(
      type: type,
      sender: sender,
      actorHandle: actorHandle,
    );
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
          : recipientHandle.replaceFirst(RegExp(r'^@'), '').trim(),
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
    await _showGroupSummary(displayTitle);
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
          body: body.isEmpty ? 'تاسې ته نوی پیغام راغلی دی.' : body,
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
