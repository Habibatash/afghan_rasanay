import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Stores display-only account details and notification cursors.
/// Authentication cookies remain in RasanayApi's separate cookie jar.
class AccountStore {
  static Future<void> _queue = Future<void>.value();
  static int _tempSequence = 0;

  static Future<T> _serialized<T>(Future<T> Function() work) {
    final result = _queue.then<T>((_) => work());
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File('${dir.path}/afghan_rasanay_accounts.json');
  }

  static Future<Map<String, dynamic>> _readUnlocked() async {
    try {
      final file = await _file();
      if (!await file.exists()) return <String, dynamic>{};
      final value = jsonDecode(await file.readAsString());
      return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<Map<String, dynamic>> _read() =>
      _serialized<Map<String, dynamic>>(_readUnlocked);

  static Future<void> _writeUnlocked(Map<String, dynamic> data) async {
    final file = await _file();
    final temp = File('${file.path}.${pid}.${DateTime.now().microsecondsSinceEpoch}.${_tempSequence++}.tmp');
    try {
      await temp.writeAsString(jsonEncode(data), flush: true);
      // Same-directory rename replaces atomically on Android/iOS. Do not
      // delete the destination first; a reader must always see a full file.
      await temp.rename(file.path);
    } finally {
      try {
        if (await temp.exists()) await temp.delete();
      } on FileSystemException catch (error) {
        if (error.osError?.errorCode != 2) rethrow;
      }
    }
  }

  static dynamic _sanitizeSnapshotValue(dynamic value) {
    if (value is Map) {
      final safe = <String, dynamic>{};
      for (final entry in value.entries) {
        final key = entry.key.toString();
        if (RegExp(r'(password|pass_hash|token|csrf|secret|authorization|cookie|session|otp|verification_code)', caseSensitive: false).hasMatch(key)) continue;
        safe[key] = _sanitizeSnapshotValue(entry.value);
      }
      return safe;
    }
    if (value is List) return value.map(_sanitizeSnapshotValue).toList();
    return value;
  }

  static Map<String, dynamic> _safeSnapshot(Map<String, dynamic> user) =>
      Map<String, dynamic>.from(_sanitizeSnapshotValue(user) as Map);

  static Future<List<Map<String, dynamic>>> accounts() async {
    final raw = (await _read())['accounts'];
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  static Future<String?> activeAccountId() async {
    final value = (await _read())['active_account_id'];
    return value == null || value.toString().isEmpty ? null : value.toString();
  }

  /// Offline, display-only user data; never contains credentials or cookies.
  static Future<Map<String, dynamic>?> cachedActiveUser() async {
    final data = await _read();
    final id = data['active_account_id']?.toString() ?? '';
    final raw = data['accounts'];
    if (id.isEmpty || raw is! List) return null;
    for (final row in raw.whereType<Map>()) {
      if (row['id']?.toString() != id) continue;
      final snapshot = row['user_snapshot'];
      if (snapshot is Map) return Map<String, dynamic>.from(snapshot);
      return <String, dynamic>{
        'id': row['id'], 'uid': row['id'],
        'n': row['name'], 'name': row['name'],
        'h': row['handle'], 'handle': row['handle'],
        'avatar': row['avatar'],
        for (final key in const ['verified_tier','verified','v','role','mini_badge','organization_affiliate','affiliate_badge','organization_logo','is_spokesperson','spokesperson','badge_label'])
          if (row.containsKey(key)) key: row[key],
      };
    }
    return null;
  }

  static Future<String?> handleFor(String id) async {
    for (final account in await accounts()) {
      if (account['id'].toString() == id) {
        final handle = (account['handle'] ?? '').toString().replaceFirst(RegExp(r'^@'), '');
        return handle.isEmpty ? null : handle;
      }
    }
    return null;
  }

  static Future<String> cookieScopeForAccountId(String id) async {
    for (final account in await accounts()) {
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

  static Future<void> setActiveAccountId(String? id) => _serialized(() async {
    final data = await _readUnlocked();
    if (id == null || id.isEmpty) { data.remove('active_account_id'); }
    else { data['active_account_id'] = id; }
    await _writeUnlocked(data);
  });

  static Future<void> saveAccount(Map<String, dynamic> user, {bool active = true, String? cookieKey}) =>
      _serialized(() async {
        final id = (user['id'] ?? user['uid'] ?? '').toString();
        if (id.isEmpty) return;
        final data = await _readUnlocked();
        final raw = data['accounts'];
        final list = raw is List
            ? raw.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList()
            : <Map<String, dynamic>>[];
        final at = list.indexWhere((row) => row['id'].toString() == id);
        final previousEntry = at >= 0 ? list[at] : <String, dynamic>{};
        final entry = <String, dynamic>{
          ...previousEntry,
          'id': id,
          'name': (user['n'] ?? user['name'] ?? 'کارن').toString(),
          'handle': (user['h'] ?? user['handle'] ?? '').toString(),
          'cookie_key': (cookieKey ?? previousEntry['cookie_key'] ?? '').toString(),
          'avatar': (user['avatar'] ?? '').toString(),
          'user_snapshot': _safeSnapshot(user),
          for (final key in const ['verified_tier','verified','v','role','mini_badge','organization_affiliate','affiliate_badge','organization_logo','is_spokesperson','spokesperson','badge_label'])
            if (user.containsKey(key)) key: user[key],
        };
        if (at >= 0) list[at] = entry; else list.add(entry);
        data['accounts'] = list;
        if (active) data['active_account_id'] = id;
        await _writeUnlocked(data);
      });

  static Future<void> removeAccount(String id) => _serialized(() async {
    final data = await _readUnlocked();
    final raw = data['accounts'];
    if (raw is List) {
      data['accounts'] = raw.where((row) => row is Map && row['id'].toString() != id).toList();
    }
    if (data['active_account_id']?.toString() == id) data.remove('active_account_id');
    await _writeUnlocked(data);
  });

  /// Remove display-only account snapshots after the corresponding auth
  /// cookie has expired or secure storage had to be reset. Notification
  /// cursors for other accounts remain untouched.
  static Future<void> clearCachedSessionState({
    String? userId,
    String? handle,
  }) => _serialized(() async {
    final data = await _readUnlocked();
    final id = userId?.trim() ?? '';
    final cleanHandle = handle?.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase() ?? '';
    if (id.isEmpty && cleanHandle.isEmpty) {
      data.remove('accounts');
      data.remove('active_account_id');
    } else {
      final raw = data['accounts'];
      final rows = raw is List ? raw.whereType<Map>().toList() : <Map>[];
      final removedIds = <String>{};
      for (final row in rows) {
        final rowId = row['id']?.toString() ?? '';
        final rowHandle = (row['handle'] ?? '').toString()
            .replaceFirst(RegExp(r'^@'), '').toLowerCase();
        if ((id.isNotEmpty && rowId == id) ||
            (cleanHandle.isNotEmpty && rowHandle == cleanHandle)) {
          if (rowId.isNotEmpty) removedIds.add(rowId);
        }
      }
      data['accounts'] = rows.where((row) {
        final rowId = row['id']?.toString() ?? '';
        final rowHandle = (row['handle'] ?? '').toString()
            .replaceFirst(RegExp(r'^@'), '').toLowerCase();
        return !((id.isNotEmpty && rowId == id) ||
            (cleanHandle.isNotEmpty && rowHandle == cleanHandle));
      }).toList();
      final activeId = data['active_account_id']?.toString() ?? '';
      if ((id.isNotEmpty && activeId == id) || removedIds.contains(activeId)) {
        data.remove('active_account_id');
      }
    }
    await _writeUnlocked(data);
  });

  static Future<Map<String, int>> notificationCursors(String id) async {
    final all = (await _read())['notification_cursors'];
    final row = all is Map ? all[id] : null;
    final value = row is Map ? row : const <String, dynamic>{};
    return {
      'notification_id': int.tryParse('${value['notification_id'] ?? 0}') ?? 0,
      'message_id': int.tryParse('${value['message_id'] ?? 0}') ?? 0,
    };
  }

  static Future<void> saveNotificationCursors(String id, {required int notificationId, required int messageId}) =>
      _serialized(() async {
        final data = await _readUnlocked();
        final all = data['notification_cursors'] is Map
            ? Map<String, dynamic>.from(data['notification_cursors'] as Map)
            : <String, dynamic>{};
        all[id] = {'notification_id': notificationId, 'message_id': messageId};
        data['notification_cursors'] = all;
        await _writeUnlocked(data);
      });
}
