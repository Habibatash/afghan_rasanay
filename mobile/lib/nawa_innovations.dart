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
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      final last = prefs.getInt(_lastCheckKey) ?? 0;
      if (!force && now - last < _intervalMs) return null;
      await prefs.setInt(_lastCheckKey, now);

      // Public GitHub API: intentionally no token/authentication header.
      final res = await http
          .get(
            Uri.parse(_apiUrl),
            headers: {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is! Map<String, dynamic>) return null;
      final tag = (data['tag_name'] ?? '').toString().trim();
      if (tag.isEmpty || !isVersionNewer(tag, currentVersion)) return null;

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
      // Includes offline/network and local-preference failures; never disrupt app startup.
      return null;
    }
  }

  static List<int>? _parseParts(String raw) {
    final clean = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(clean);
    if (match == null) return null;
    return <int>[
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    ];
  }

  /// Compares release versions as numeric components, never lexicographically.
  static bool isVersionNewer(String remoteTag, String currentVersion) {
    final remote = _parseParts(remoteTag);
    final current = _parseParts(currentVersion);
    if (remote == null || current == null) return false;
    for (var i = 0; i < 3; i++) {
      if (remote[i] > current[i]) return true;
      if (remote[i] < current[i]) return false;
    }
    return false;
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
      en: 'Education',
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
    final actionId = (action['client_action_id'] ?? '').toString();
    if (actionId.isNotEmpty &&
        items.any((item) => item['client_action_id']?.toString() == actionId)) {
      return;
    }
    items.add({...action, 'ts': DateTime.now().millisecondsSinceEpoch});
    final trimmed = items.length > _maxItems
        ? items.sublist(items.length - _maxItems)
        : items;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(trimmed));
  }

  static Future<void> removeProcessed(Iterable<String> clientActionIds) async {
    final ids = clientActionIds.toSet();
    if (ids.isEmpty) return;
    final items = await read();
    final remaining = items.where(
      (item) => !ids.contains(item['client_action_id']?.toString()),
    ).toList();
    final prefs = await SharedPreferences.getInstance();
    if (remaining.isEmpty) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, jsonEncode(remaining));
    }
  }

  static Future<int> pendingCount() async => (await read()).length;

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}


/// Shared client-side counterpart to nawaPoetryEdges() in api.php.
class NawaPoetryNormalizer {
  static String normalize(String input) {
    var value = input.trim();
    value = value.replaceAll(
      RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'),
      '',
    );
    const replacements = <int, int>{
      0x064A: 0x06CC, // ي -> ی
      0x0649: 0x06CC, // ى -> ی
      0x06D2: 0x06CC, // ے -> ی
      0x06D0: 0x06CC, // ې -> ی
      0x06CD: 0x06CC, // ۍ -> ی
      0x0626: 0x06CC, // ئ -> ی
      0x0643: 0x06A9, // ك -> ک
      0x0622: 0x0627, // آ -> ا
      0x0623: 0x0627, // أ -> ا
      0x0625: 0x0627, // إ -> ا
      0x0671: 0x0627, // ٱ -> ا
      0x0629: 0x0647, // ة -> ه
      0x06C0: 0x0647, // ۀ -> ه
      0x06C1: 0x0647, // ہ -> ه
    };
    value = String.fromCharCodes(
      value.runes.map((rune) => replacements[rune] ?? rune),
    );
    value = value.replaceAll(RegExp(r'^[\s،؛؟,.!?؛:…۔ـ\-–—]+'), '');
    value = value.replaceAll(RegExp(r'[\s،؛؟,.!?؛:…۔ـ\-–—]+$'), '');
    return value;
  }

  static String firstLetter(String input) {
    for (final rune in normalize(input).runes) {
      if (_isLetter(rune)) return String.fromCharCode(rune);
    }
    return '';
  }

  static String lastLetter(String input) {
    final letters = normalize(input).runes.where(_isLetter).toList();
    return letters.isEmpty ? '' : String.fromCharCode(letters.last);
  }

  static bool _isLetter(int rune) =>
      (rune >= 0x0621 && rune <= 0x064A) ||
      (rune >= 0x066E && rune <= 0x06D3) ||
      (rune >= 0x06FA && rune <= 0x06FC) ||
      (rune >= 0x0750 && rune <= 0x077F) ||
      (rune >= 0x08A0 && rune <= 0x08FF) ||
      (rune >= 0x0041 && rune <= 0x005A) ||
      (rune >= 0x0061 && rune <= 0x007A);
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
).firstMatch(clean);
    if (match == null) return null;
    return <int>[
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    ];
  }

  /// Compares release versions as numeric components, never lexicographically.
  static bool isVersionNewer(String remoteTag, String currentVersion) {
    final remote = _parseParts(remoteTag);
    final current = _parseParts(currentVersion);
    if (remote == null || current == null) return false;
    for (var i = 0; i < 3; i++) {
      if (remote[i] > current[i]) return true;
      if (remote[i] < current[i]) return false;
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
      en: 'Education',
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
    final actionId = (action['client_action_id'] ?? '').toString();
    if (actionId.isNotEmpty &&
        items.any((item) => item['client_action_id']?.toString() == actionId)) {
      return;
    }
    items.add({...action, 'ts': DateTime.now().millisecondsSinceEpoch});
    final trimmed = items.length > _maxItems
        ? items.sublist(items.length - _maxItems)
        : items;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(trimmed));
  }

  static Future<void> removeProcessed(Iterable<String> clientActionIds) async {
    final ids = clientActionIds.toSet();
    if (ids.isEmpty) return;
    final items = await read();
    final remaining = items.where(
      (item) => !ids.contains(item['client_action_id']?.toString()),
    ).toList();
    final prefs = await SharedPreferences.getInstance();
    if (remaining.isEmpty) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, jsonEncode(remaining));
    }
  }

  static Future<int> pendingCount() async => (await read()).length;

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}


/// Shared client-side counterpart to nawaPoetryEdges() in api.php.
class NawaPoetryNormalizer {
  static String normalize(String input) {
    var value = input.trim();
    value = value.replaceAll(
      RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'),
      '',
    );
    const replacements = <int, int>{
      0x064A: 0x06CC, // ي -> ی
      0x0649: 0x06CC, // ى -> ی
      0x06D2: 0x06CC, // ے -> ی
      0x06D0: 0x06CC, // ې -> ی
      0x06CD: 0x06CC, // ۍ -> ی
      0x0626: 0x06CC, // ئ -> ی
      0x0643: 0x06A9, // ك -> ک
      0x0622: 0x0627, // آ -> ا
      0x0623: 0x0627, // أ -> ا
      0x0625: 0x0627, // إ -> ا
      0x0671: 0x0627, // ٱ -> ا
      0x0629: 0x0647, // ة -> ه
      0x06C0: 0x0647, // ۀ -> ه
      0x06C1: 0x0647, // ہ -> ه
    };
    value = String.fromCharCodes(
      value.runes.map((rune) => replacements[rune] ?? rune),
    );
    value = value.replaceAll(RegExp(r'^[\s،؛؟,.!?؛:…۔ـ\-–—]+'), '');
    value = value.replaceAll(RegExp(r'[\s،؛؟,.!?؛:…۔ـ\-–—]+$'), '');
    return value;
  }

  static String firstLetter(String input) {
    for (final rune in normalize(input).runes) {
      if (_isLetter(rune)) return String.fromCharCode(rune);
    }
    return '';
  }

  static String lastLetter(String input) {
    final letters = normalize(input).runes.where(_isLetter).toList();
    return letters.isEmpty ? '' : String.fromCharCode(letters.last);
  }

  static bool _isLetter(int rune) =>
      (rune >= 0x0621 && rune <= 0x064A) ||
      (rune >= 0x066E && rune <= 0x06D3) ||
      (rune >= 0x06FA && rune <= 0x06FC) ||
      (rune >= 0x0750 && rune <= 0x077F) ||
      (rune >= 0x08A0 && rune <= 0x08FF) ||
      (rune >= 0x0041 && rune <= 0x005A) ||
      (rune >= 0x0061 && rune <= 0x007A);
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
