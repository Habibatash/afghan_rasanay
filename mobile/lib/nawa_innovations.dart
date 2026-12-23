import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Clean, non-voice engineering helpers for Nawa mobile:
/// 1. NawaReleaseUpdater  - Checks Habibatash/nawa-releases for new APK (max once/24h)
/// 2. NawaTopicFeedFilter - Client-side "Clean Feed" topic filter chips (ps/fa/en)
/// 3. NawaOfflineQueue    - Persists offline likes/bookmarks/draft actions for retry
/// 4. NawaCacheManager    - Clears image/memory cache safely without logging out
class NawaReleaseInfo {
  const NawaReleaseInfo({
    required this.tagName,
    required this.releaseUrl,
    this.apkUrl,
  });

  final String tagName;
  final String releaseUrl;
  final String? apkUrl;
}

class NawaReleaseUpdater {
  static const _apiUrl =
      'https://api.github.com/repos/Habibatash/nawa-releases/releases/latest';
  static const _fallbackUrl =
      'https://github.com/Habibatash/nawa-releases/releases/latest';
  static const _lastCheckKey = 'nawa.release.last_check_ms';
  static const _intervalMs = 24 * 60 * 60 * 1000;

  static Future<NawaReleaseInfo?> checkLatest({
    required String currentVersion,
    bool force = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = prefs.getInt(_lastCheckKey) ?? 0;
    if (!force && now - last < _intervalMs) return null;
    await prefs.setInt(_lastCheckKey, now);

    try {
      final res = await http
          .get(Uri.parse(_apiUrl), headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is! Map<String, dynamic>) return null;
      final tag = (data['tag_name'] ?? '').toString().trim();
      if (tag.isEmpty || !_isNewer(tag, currentVersion)) return null;

      final htmlUrl = (data['html_url'] ?? '').toString().trim();
      final releaseUrl =
          htmlUrl.startsWith('https://github.com/') ? htmlUrl : _fallbackUrl;
      String? apkUrl;
      final assets = data['assets'];
      if (assets is List) {
        for (final item in assets) {
          if (item is Map &&
              (item['name'] ?? '').toString().toLowerCase().endsWith('.apk')) {
            final url = (item['browser_download_url'] ?? '').toString();
            if (url.startsWith('https://github.com/')) {
              apkUrl = url;
              break;
            }
          }
        }
      }
      return NawaReleaseInfo(
        tagName: tag,
        releaseUrl: releaseUrl,
        apkUrl: apkUrl,
      );
    } catch (_) {
      return null;
    }
  }

  static List<int> _parseParts(String raw) {
    final clean = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    return clean
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  static bool _isNewer(String remoteTag, String currentVersion) {
    final r = _parseParts(remoteTag);
    final c = _parseParts(currentVersion);
    final maxLen = r.length > c.length ? r.length : c.length;
    for (var i = 0; i < maxLen; i++) {
      final rv = i < r.length ? r[i] : 0;
      final cv = i < c.length ? c[i] : 0;
      if (rv > cv) return true;
      if (rv < cv) return false;
    }
    return false;
  }
}

class NawaTopic {
  const NawaTopic({
    required this.id,
    required this.ps,
    required this.fa,
    required this.en,
    this.pattern,
  });

  final String id;
  final String ps;
  final String fa;
  final String en;
  final RegExp? pattern;

  String labelFor(String lang) {
    if (lang == 'en') return en;
    if (lang == 'fa' || lang == 'prs') return fa;
    return ps;
  }

  bool matches(String text) => pattern == null || pattern!.hasMatch(text);
}

class NawaTopicFeedFilter {
  static final List<NawaTopic> topics = [
    const NawaTopic(id: 'all', ps: 'ټول', fa: 'همه', en: 'All'),
    NawaTopic(
      id: 'news',
      ps: 'خبرونه',
      fa: 'خبرها',
      en: 'News',
      pattern: RegExp(r'خبر|تازه|راپور|افغانستان|news|report|breaking', caseSensitive: false),
    ),
    NawaTopic(
      id: 'tech',
      ps: 'ټیکنالوژي',
      fa: 'فناوری',
      en: 'Tech',
      pattern: RegExp(r'ټکنالو|ټیکنالو|اپ|کوډ|انډرایډ|tech|ai|app|code|flutter|android', caseSensitive: false),
    ),
    NawaTopic(
      id: 'edu',
      ps: 'زده‌کړه',
      fa: 'آموزش',
      en: 'Learning',
      pattern: RegExp(r'زده|پوهنتون|درس|کتاب|قرآن|study|learn|book|course', caseSensitive: false),
    ),
    NawaTopic(
      id: 'lit',
      ps: 'شعر او ادب',
      fa: 'شعر و ادب',
      en: 'Literature',
      pattern: RegExp(r'شعر|ادب|غزل|بیت|لیکنه|poem|poetry|story', caseSensitive: false),
    ),
    NawaTopic(
      id: 'sport',
      ps: 'لوبې',
      fa: 'ورزش',
      en: 'Sports',
      pattern: RegExp(r'لوبه|لوبې|کرکټ|فوټبال|cricket|football|sport', caseSensitive: false),
    ),
  ];
}

class NawaOfflineQueue {
  static const _key = 'nawa.offline.queue.v1';
  static const _maxItems = 50;

  static Future<List<Map<String, dynamic>>> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> enqueue(Map<String, dynamic> action) async {
    final items = await read();
    items.add({...action, 'ts': DateTime.now().millisecondsSinceEpoch});
    final trimmed = items.length > _maxItems
        ? items.sublist(items.length - _maxItems)
        : items;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(trimmed));
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

class NawaCacheManager {
  /// Clears Flutter's in-memory image cache safely without affecting session tokens.
  static int clearImageMemoryCache() {
    final cache = PaintingBinding.instance.imageCache;
    final bytes = cache.currentSizeBytes;
    cache.clear();
    cache.clearLiveImages();
    return bytes;
  }
}
