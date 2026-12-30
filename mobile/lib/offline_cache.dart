import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Durable display snapshots for offline home feeds and viewed profiles.
/// Mutations are serialized and written through unique same-directory files.
class OfflineCacheStore {
  OfflineCacheStore._();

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
    return File('${dir.path}/nawa_offline_cache.json');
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

  static Future<void> _writeUnlocked(Map<String, dynamic> value) async {
    final file = await _file();
    final temp = File('${file.path}.${pid}.${DateTime.now().microsecondsSinceEpoch}.${_tempSequence++}.tmp');
    try {
      await temp.writeAsString(jsonEncode(value), flush: true);
      await temp.rename(file.path);
    } finally {
      try {
        if (await temp.exists()) await temp.delete();
      } on FileSystemException catch (error) {
        if (error.osError?.errorCode != 2) rethrow;
      }
    }
  }

  static String _key(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_@.-]'), '_');

  static Future<List<dynamic>?> loadFeed(String userId, String tab) =>
      _serialized(() async {
        final data = await _readUnlocked();
        final feeds = data['feeds'];
        final byUser = feeds is Map ? feeds[_key(userId)] : null;
        final rows = byUser is Map ? byUser[tab] : null;
        return rows is List ? rows : null;
      });

  static Future<void> saveFeed(String userId, String tab, List<Map<String, dynamic>> posts) =>
      _serialized(() async {
        final data = await _readUnlocked();
        final feeds = data['feeds'] is Map
            ? Map<String, dynamic>.from(data['feeds'] as Map)
            : <String, dynamic>{};
        final key = _key(userId);
        final byUser = feeds[key] is Map
            ? Map<String, dynamic>.from(feeds[key] as Map)
            : <String, dynamic>{};
        byUser[tab] = posts.take(25).toList();
        feeds[key] = byUser;
        data['feeds'] = feeds;
        data['version'] = 1;
        await _writeUnlocked(data);
      });

  static Future<Map<String, dynamic>?> loadProfile(String handle, String tab) =>
      _serialized(() async {
        final data = await _readUnlocked();
        final profiles = data['profiles'];
        final entry = profiles is Map ? profiles[_key(handle)] : null;
        if (entry is! Map || entry['profile'] is! Map) return null;
        final profile = Map<String, dynamic>.from(entry['profile'] as Map);
        final tabs = entry['tabs'];
        final cached = tabs is Map ? tabs[tab] : null;
        final posts = cached is List ? cached : (profile['posts'] is List ? profile['posts'] as List : const []);
        return <String, dynamic>{'profile': profile, 'items': posts};
      });

  static Future<void> saveProfile(String handle, String tab, Map<String, dynamic> profile, List<dynamic> posts) =>
      _serialized(() async {
        final data = await _readUnlocked();
        final profiles = data['profiles'] is Map
            ? Map<String, dynamic>.from(data['profiles'] as Map)
            : <String, dynamic>{};
        final key = _key(handle);
        final previous = profiles[key] is Map
            ? Map<String, dynamic>.from(profiles[key] as Map)
            : <String, dynamic>{};
        final tabs = previous['tabs'] is Map
            ? Map<String, dynamic>.from(previous['tabs'] as Map)
            : <String, dynamic>{};
        tabs[tab] = posts.take(25).toList();
        profiles[key] = {
          'profile': profile,
          'tabs': tabs,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        };
        data['profiles'] = profiles;
        data['version'] = 1;
        await _writeUnlocked(data);
      });

  /// Clear stale offline identity/profile snapshots without touching other
  /// local app preferences or media files.
  static Future<void> clearUserContent({
    String? userId,
    String? handle,
    bool clearAll = false,
  }) => _serialized(() async {
    final data = await _readUnlocked();
    if (clearAll || (userId == null && handle == null)) {
      data.remove('feeds');
      data.remove('profiles');
    } else {
      if (userId != null && userId.trim().isNotEmpty && data['feeds'] is Map) {
        final feeds = Map<String, dynamic>.from(data['feeds'] as Map);
        feeds.remove(_key(userId));
        data['feeds'] = feeds;
      }
      if (handle != null && handle.trim().isNotEmpty && data['profiles'] is Map) {
        final profiles = Map<String, dynamic>.from(data['profiles'] as Map);
        profiles.remove(_key(handle));
        data['profiles'] = profiles;
      }
    }
    await _writeUnlocked(data);
  });
}
