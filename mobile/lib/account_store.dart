import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Stores account display details and notification cursors only.
/// Authentication cookies are persisted separately by RasanayApi.
class AccountStore {
  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/afghan_rasanay_accounts.json');
  }

  static Future<Map<String, dynamic>> _read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return <String, dynamic>{};
      final decoded = jsonDecode(await file.readAsString());
      return decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<void> _write(Map<String, dynamic> data) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(data), flush: true);
    if (await file.exists()) {
      try {
        await file.delete();
      } on FileSystemException catch (error) {
        // Another startup/write may have removed it after exists() returned.
        if (error.osError?.errorCode != 2) rethrow;
      }
    }
    await temp.rename(file.path);
  }

  static Future<List<Map<String, dynamic>>> accounts() async {
    final data = await _read();
    final raw = data['accounts'];
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.whereType<Map>()
        .map((value) => Map<String, dynamic>.from(value))
        .toList();
  }

  static Future<String?> activeAccountId() async {
    final value = (await _read())['active_account_id'];
    return value == null || value.toString().isEmpty ? null : value.toString();
  }

  static Future<String?> handleFor(String id) async {
    final list = await accounts();
    for (final account in list) {
      if (account['id'].toString() == id) {
        final handle = (account['handle'] ?? '').toString().replaceFirst(RegExp(r'^@'), '');
        return handle.isEmpty ? null : handle;
      }
    }
    return null;
  }

  static Future<String> cookieScopeForAccountId(String id) async {
    final list = await accounts();
    for (final account in list) {
      if (account['id'].toString() == id) {
        final key = (account['cookie_key'] ?? '').toString().trim();
        if (key.isNotEmpty) return key;
        final handle = (account['handle'] ?? '').toString().replaceFirst(RegExp(r'^@'), '');
        final safe = handle.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
        return 'account_${safe.isEmpty ? id : safe}';
      }
    }
    return 'account_${id}';
  }

  static Future<void> setActiveAccountId(String? id) async {
    final data = await _read();
    if (id == null || id.isEmpty) {
      data.remove('active_account_id');
    } else {
      data['active_account_id'] = id;
    }
    await _write(data);
  }

  static Future<void> saveAccount(Map<String, dynamic> user, {bool active = true, String? cookieKey}) async {
    final id = (user['id'] ?? user['uid'] ?? '').toString();
    if (id.isEmpty) return;
    final data = await _read();
    final raw = data['accounts'];
    final list = raw is List
        ? raw.whereType<Map>().map((value) => Map<String, dynamic>.from(value)).toList()
        : <Map<String, dynamic>>[];
    final entry = <String, dynamic>{
      'id': id,
      'name': (user['n'] ?? user['name'] ?? 'کارن').toString(),
      'handle': (user['h'] ?? user['handle'] ?? '').toString(),
      'cookie_key': (cookieKey ?? '').toString(),
      'avatar': (user['avatar'] ?? '').toString(),
      for (final key in const [
        'verified_tier', 'verified', 'v', 'role', 'mini_badge',
        'organization_affiliate', 'affiliate_badge', 'organization_logo',
        'is_spokesperson', 'spokesperson', 'badge_label',
      ])
        if (user.containsKey(key)) key: user[key],
    };
    final at = list.indexWhere((value) => value['id'].toString() == id);
    if (at >= 0) {
      list[at] = entry;
    } else {
      list.add(entry);
    }
    data['accounts'] = list;
    if (active) data['active_account_id'] = id;
    await _write(data);
  }

  static Future<void> removeAccount(String id) async {
    final data = await _read();
    final raw = data['accounts'];
    if (raw is List) {
      data['accounts'] = raw.where((value) =>
          value is Map && value['id'].toString() != id).toList();
    }
    if (data['active_account_id']?.toString() == id) {
      data.remove('active_account_id');
    }
    await _write(data);
  }

  static Future<Map<String, int>> notificationCursors(String id) async {
    final data = await _read();
    final all = data['notification_cursors'];
    final row = all is Map ? all[id] : null;
    final mapValue = row is Map ? row : const <String, dynamic>{};
    return {
      'notification_id': int.tryParse('${mapValue['notification_id'] ?? 0}') ?? 0,
      'message_id': int.tryParse('${mapValue['message_id'] ?? 0}') ?? 0,
    };
  }

  static Future<void> saveNotificationCursors(
    String id, {
    required int notificationId,
    required int messageId,
  }) async {
    final data = await _read();
    final all = data['notification_cursors'] is Map
        ? Map<String, dynamic>.from(data['notification_cursors'] as Map)
        : <String, dynamic>{};
    all[id] = {
      'notification_id': notificationId,
      'message_id': messageId,
    };
    data['notification_cursors'] = all;
    await _write(data);
  }
}
