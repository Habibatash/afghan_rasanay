import 'community_notes.dart';
import 'parental.dart';
import 'muted_words.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'disk_image_cache.dart';
import 'dm_features.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:light_compressor_v2/light_compressor_v2.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';
import 'creator_monetization.dart';
import 'group_dm.dart';
import 'dm_e2ee.dart';
import 'poll_widget.dart';
import 'call.dart';
import 'app_utils.dart';
import 'account_store.dart';
import 'offline_cache.dart';
import 'firebase_push_service.dart';
import 'notifications_service.dart';
import 'gallery_media_saver.dart';
import 'x_pages.dart';
import 'settings_extra.dart';
import 'permissions_service.dart';

const brand = Color(0xFF0088FF);
final TextTheme _cachedLightTextTheme = GoogleFonts.ibmPlexSansArabicTextTheme().copyWith(
  bodyLarge: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w400, height: 1.45),
  bodyMedium: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w400, height: 1.45),
  bodySmall: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w400, height: 1.45),
  titleLarge: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45),
  titleMedium: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45),
  titleSmall: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45),
  headlineLarge: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45),
  headlineMedium: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45),
  headlineSmall: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45),
);
final TextTheme _cachedDarkTextTheme = GoogleFonts.ibmPlexSansArabicTextTheme(
  ThemeData.dark().textTheme,
).copyWith(
  bodyLarge: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w400, height: 1.45, color: Colors.white),
  bodyMedium: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w400, height: 1.45, color: Colors.white),
  bodySmall: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w400, height: 1.45, color: Colors.white70),
  titleLarge: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45, color: Colors.white),
  titleMedium: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45, color: Colors.white),
  titleSmall: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45, color: Colors.white),
  headlineLarge: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45, color: Colors.white),
  headlineMedium: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45, color: Colors.white),
  headlineSmall: GoogleFonts.ibmPlexSansArabic(textStyle: const TextStyle(fontFamilyFallback: ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif']), fontWeight: FontWeight.w700, height: 1.45, color: Colors.white),
);

class AppFontController {
  AppFontController._();
  static const Map<String, String> _defaults = {
    'ps': 'IBM Plex Sans Arabic',
    'fa': 'IBM Plex Sans Arabic',
    'en': 'IBM Plex Sans',
    'ar': 'IBM Plex Sans Arabic',
    'ur': 'IBM Plex Sans Arabic',
  };
  static final ValueNotifier<Map<String, String>> fonts =
      ValueNotifier<Map<String, String>>(Map<String, String>.from(_defaults));

  static String currentFont([String? lang]) {
    final l = lang ?? AppLanguage.current;
    return fonts.value[l] ?? _defaults[l] ?? 'IBM Plex Sans Arabic';
  }

  static Future<void> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('global_app_fonts');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final next = Map<String, String>.from(_defaults);
          for (final e in decoded.entries) {
            final k = e.key.toString();
            final v = (e.value ?? '').toString().trim();
            if (next.containsKey(k) && v.isNotEmpty) next[k] = v;
          }
          fonts.value = next;
        }
      }
    } catch (_) {}
  }

  static Future<void> setFonts(Map<String, String> nextMap) async {
    final next = Map<String, String>.from(_defaults);
    for (final e in nextMap.entries) {
      if (next.containsKey(e.key) && e.value.trim().isNotEmpty) {
        next[e.key] = e.value.trim();
      }
    }
    fonts.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('global_app_fonts', jsonEncode(next));
    } catch (_) {}
  }

  static Future<void> sync(RasanayApi api) async {
    try {
      final remote = await api.appFonts();
      if (remote.isNotEmpty) await setFonts(remote);
    } catch (_) {}
  }
}

TextStyle _safeGoogleFontStyle(String family, {TextStyle? textStyle, FontWeight? fontWeight, double? height, Color? color, double? fontSize}) {
  final base = (textStyle ?? const TextStyle()).copyWith(
    fontWeight: fontWeight,
    height: height,
    color: color,
    fontSize: fontSize,
    fontFamilyFallback: const ['IBM Plex Sans Arabic', 'Noto Sans Arabic', 'Roboto', 'sans-serif'],
  );
  try {
    return GoogleFonts.getFont(family, textStyle: base);
  } catch (_) {
    return GoogleFonts.ibmPlexSansArabic(textStyle: base);
  }
}

TextTheme _buildDynamicTextTheme(String family, Brightness brightness) {
  final base = brightness == Brightness.dark
      ? _cachedDarkTextTheme
      : _cachedLightTextTheme;
  final isDark = brightness == Brightness.dark;
  final fg = isDark ? Colors.white : null;
  final fgSub = isDark ? Colors.white70 : null;
  TextTheme themed;
  try {
    themed = GoogleFonts.getTextTheme(family, base);
  } catch (_) {
    themed = base;
  }
  return themed.copyWith(
    bodyLarge: _safeGoogleFontStyle(family, fontWeight: FontWeight.w400, height: 1.45, color: fg),
    bodyMedium: _safeGoogleFontStyle(family, fontWeight: FontWeight.w400, height: 1.45, color: fg),
    bodySmall: _safeGoogleFontStyle(family, fontWeight: FontWeight.w400, height: 1.45, color: fgSub),
    titleLarge: _safeGoogleFontStyle(family, fontWeight: FontWeight.w700, height: 1.45, color: fg),
    titleMedium: _safeGoogleFontStyle(family, fontWeight: FontWeight.w700, height: 1.45, color: fg),
    titleSmall: _safeGoogleFontStyle(family, fontWeight: FontWeight.w700, height: 1.45, color: fg),
    headlineLarge: _safeGoogleFontStyle(family, fontWeight: FontWeight.w700, height: 1.45, color: fg),
    headlineMedium: _safeGoogleFontStyle(family, fontWeight: FontWeight.w700, height: 1.45, color: fg),
    headlineSmall: _safeGoogleFontStyle(family, fontWeight: FontWeight.w700, height: 1.45, color: fg),
  );
}

// One client-side limit, kept in sync with api.php.
// ignore: constant_identifier_names
const int MAX_VIDEO_SECONDS = 180;
const int VERIFIED_MAX_VIDEO_SECONDS = 600;
const verifiedBlue = Color(0xFF1D9BF0);
const darkBg = Color(0xFF000000);

Map<String, dynamic> obj(dynamic v) => RasanayApi.map(v);
String txt(dynamic v, [String fallback = '']) => RasanayApi.str(v, fallback);
int numOf(dynamic v) => RasanayApi.integer(v);
bool yes(dynamic v) => RasanayApi.boolean(v);

final Map<String, Uint8List> _previewImageByteCache = <String, Uint8List>{};
final Map<String, ImageProvider<Object>> _feedImageProviderCache = <String, ImageProvider>{};

Uint8List cachedPreviewBytes(String data) {
  final cached = _previewImageByteCache.remove(data);
  if (cached != null) {
    _previewImageByteCache[data] = cached;
    return cached;
  }
  final comma = data.indexOf(',');
  final bytes = Uint8List.fromList(
    base64Decode(comma >= 0 ? data.substring(comma + 1) : data),
  );
  _previewImageByteCache[data] = bytes;
  if (_previewImageByteCache.length > 16) {
    _previewImageByteCache.remove(_previewImageByteCache.keys.first);
  }
  return bytes;
}

ImageProvider<Object> cachedFeedImageProvider(String url) {
  final cached = _feedImageProviderCache.remove(url);
  if (cached != null) {
    _feedImageProviderCache[url] = cached;
    return cached;
  }
  final provider = diskCachedImageProvider(url);
  _feedImageProviderCache[url] = provider;
  if (_feedImageProviderCache.length > 64) {
    _feedImageProviderCache.remove(_feedImageProviderCache.keys.first);
  }
  return provider;
}

String roleLabel(dynamic value) {
  const labels = {
    'admin': 'عمومي مدیر',
    'moderator': 'څارونکی',
    'user': 'عادي کارن',
  };
  final key = txt(value).toLowerCase();
  return tr(labels[key] ?? 'کارن');
}

String accountStatusLabel(dynamic value) {
  const labels = {
    'active': 'فعال',
    'suspended': 'لنډمهاله ځنډول شوی',
    'banned': 'دایمي بند شوی',
    'pending': 'تر ارزونې لاندې',
    'deleted': 'حذف شوی',
  };
  final key = txt(value).toLowerCase();
  return tr(labels[key] ?? 'ناڅرګند حالت');
}

String verificationStatusLabel(dynamic value) {
  const labels = {
    'pending': 'تر ارزونې لاندې',
    'approved': 'منل شوی',
    'rejected': 'رد شوی',
    'revoked': 'لغوه شوی',
  };
  final key = txt(value).toLowerCase();
  return tr(labels[key] ?? 'ناڅرګند حالت');
}

String verificationCategoryLabel(dynamic value) {
  const labels = {
    'journalist': 'خبریال',
    'organization': 'سازمان',
    'public_figure': 'عامه څېره',
    'creator': 'منځپانګه جوړوونکی',
  };
  final key = txt(value).toLowerCase();
  return tr(labels[key] ?? 'نور');
}

Map<String, dynamic>? extractUser(dynamic value) {
  var current = obj(value);
  for (var depth = 0; depth < 4; depth++) {
    if (current['id'] != null || current['uid'] != null) return current;
    dynamic nested;
    for (final key in ['user', 'me', 'account', 'profile', 'data']) {
      if (current[key] is Map) { nested = current[key]; break; }
    }
    if (nested == null) return null;
    current = obj(nested);
  }
  return current['id'] != null || current['uid'] != null ? current : null;
}

String fa(String value) {
  const d = '۰۱۲۳۴۵۶۷۸۹';
  return value.replaceAllMapped(RegExp(r'[0-9]'), (m) => d[int.parse(m[0]!)]);
}

String shortCount(dynamic value) {
  final n = numOf(value);
  if (n >= 1000000) {
    final amount = (n / 1000000).toStringAsFixed(n % 1000000 == 0 ? 0 : 1);
    return '${localizeDigits(amount)}M';
  }
  if (n >= 1000) {
    final amount = (n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1);
    return '${localizeDigits(amount)}K';
  }
  return localizeDigits('$n');
}

String relativeTime(dynamic value) {
  DateTime? date;
  if (value is DateTime) {
    date = value.toLocal();
  } else if (value is num) {
    final raw = value.toInt();
    if (raw > 0) {
      date = DateTime.fromMillisecondsSinceEpoch(raw < 1000000000000 ? raw * 1000 : raw).toLocal();
    }
  } else {
    final raw = txt(value).trim();
    final numeric = int.tryParse(raw);
    if (numeric != null && numeric > 0) {
      date = DateTime.fromMillisecondsSinceEpoch(numeric < 1000000000000 ? numeric * 1000 : numeric).toLocal();
    } else if (raw.isNotEmpty) {
      date = DateTime.tryParse(raw)?.toLocal();
    }
  }
  if (date == null) return '';
  final lang = AppLanguage.current;
  final elapsed = DateTime.now().difference(date);
  if (elapsed.isNegative || elapsed.inSeconds < 5) return lang == 'en' ? 'now' : tr('همدا اوس');
  final seconds = elapsed.inSeconds;
  final days = elapsed.inDays;
  late int amount;
  late String englishUnit, pashtoUnit, farsiUnit, urduUnit, arabicUnit;
  if (seconds < 60) {
    amount = seconds; englishUnit = 's'; pashtoUnit = 'ثانیې'; farsiUnit = 'ثانیه'; urduUnit = 'سیکنڈ'; arabicUnit = 'ثانية';
  } else if (elapsed.inMinutes < 60) {
    amount = elapsed.inMinutes; englishUnit = 'm'; pashtoUnit = 'دقیقې'; farsiUnit = 'دقیقه'; urduUnit = 'منٹ'; arabicUnit = 'دقيقة';
  } else if (elapsed.inHours < 24) {
    amount = elapsed.inHours; englishUnit = 'h'; pashtoUnit = 'ساعته'; farsiUnit = 'ساعت'; urduUnit = 'گھنٹے'; arabicUnit = 'ساعة';
  } else if (days < 7) {
    amount = days; englishUnit = 'd'; pashtoUnit = amount == 1 ? 'ورځ' : 'ورځې'; farsiUnit = 'روز'; urduUnit = 'دن'; arabicUnit = 'يوم';
  } else if (days < 30) {
    amount = days ~/ 7; englishUnit = 'w'; pashtoUnit = 'اوونۍ'; farsiUnit = 'هفته'; urduUnit = 'ہفتے'; arabicUnit = 'أسبوع';
  } else if (days < 365) {
    amount = days ~/ 30; englishUnit = 'mo'; pashtoUnit = amount == 1 ? 'میاشت' : 'میاشتې'; farsiUnit = 'ماه'; urduUnit = 'مہینے'; arabicUnit = 'شهر';
  } else {
    amount = days ~/ 365; englishUnit = 'y'; pashtoUnit = amount == 1 ? 'کال' : 'کاله'; farsiUnit = 'سال'; urduUnit = 'سال'; arabicUnit = 'سنة';
  }
  final number = localizeDigits('$amount', lang);
  if (lang == 'en') return '$number$englishUnit';
  if (lang == 'fa') return '$number $farsiUnit پیش';
  if (lang == 'ur') return '$number $urduUnit پہلے';
  if (lang == 'ar') return 'قبل $number $arabicUnit';
  return '$number $pashtoUnit مخکې';
}
String reportReasonLabel(dynamic value) {
  const labels = <String, String>{
    'spam': 'سپم',
    'harassment': 'ځورونه',
    'hate': 'کرکه',
    'violence': 'تاوتریخوالی',
    'fake_account': 'جعلي حساب',
    'profanity': 'بدې کلمې',
    'nsfw': 'فحشا / نامناسب انځور',
    'child_safety': 'د ماشومانو خوندیتوب',
    'other': 'نور',
  };
  final key = txt(value);
  return tr(labels[key] ?? (key.isEmpty ? 'نامعلوم' : key));
}

class AuthResult {
  const AuthResult({required this.user, required this.api});
  final Map<String, dynamic> user;
  final RasanayApi api;
}

Future<ImageSource?> chooseImageSource(
  BuildContext context, {
  String title = 'انځور له کومې لارې واخلئ؟',
}) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(title, style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              )),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('کمره'),
            onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('د موبایل ګالري'),
            onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
}

Future<String> compressImage(XFile file) async {
  final bytes = await file.readAsBytes();
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const ApiException('انځور د لوستلو وړ نه دی.');
  img.Image image = decoded;
  if (image.width > 1440 || image.height > 1440) {
    image = img.copyResize(
      image,
      width: image.width >= image.height ? 1440 : null,
      height: image.height > image.width ? 1440 : null,
      interpolation: img.Interpolation.average,
    );
  }

  var quality = 82;
  var out = img.encodeJpg(image, quality: quality);
  while (out.length > 300000 && quality > 38) {
    quality -= 7;
    out = img.encodeJpg(image, quality: quality);
  }
  while (out.length > 300000 && math.max(image.width, image.height) > 640) {
    image = img.copyResize(
      image,
      width: (image.width * .82).round(),
      height: (image.height * .82).round(),
      interpolation: img.Interpolation.average,
    );
    out = img.encodeJpg(image, quality: 48);
  }
  if (out.length > 360000) {
    throw const ApiException('انځور لا هم ډېر لوی دی؛ کوچنی انځور وټاکئ.');
  }
  final dataUri = 'data:image/jpeg;base64,${base64Encode(out)}';
  // privateImage() in api.php rejects oversized Base64 payloads; keep a
  // strict margin below its 950,000-character ceiling for IDs and receipts.
  if (dataUri.length > 900000) {
    throw const ApiException('د رسید/هویت انځور تر ټاکلي سروري حد لوی دی؛ کوچنی انځور وټاکئ.');
  }
  return dataUri;
}

class RasanayNavigator {
  RasanayNavigator._();
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  RasanayApi? initialApi;
  Map<String, dynamic>? initialUser;
  ThemeMode initialThemeMode = ThemeMode.system;
  var initialLanguage = 'ps';
  var initialCalendar = 'gregorian';

  // Read local state before the first frame; network and service setup is deferred.
  final localState = await Future.wait<dynamic>([
    SavedAccountStore.activeHandle().then<dynamic>((value) => value, onError: (_) => null),
    AccountStore.cachedActiveUser().then<dynamic>((value) => value, onError: (_) => null),
    SharedPreferences.getInstance().then<dynamic>((value) => value, onError: (_) => null),
    AppFontController.loadCached().then<dynamic>((_) => null, onError: (_) => null),
  ]);
  final activeHandle = (localState[0] as String?)?.trim();
  if (localState[1] is Map) initialUser = Map<String, dynamic>.from(localState[1] as Map);
  final preferences = localState[2] as SharedPreferences?;
  final accountKey = activeHandle == null || activeHandle.isEmpty ? 'default' : activeHandle;
  final accountScope = accountKey.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
  if (preferences != null) {
    final rawTheme = preferences.getString('nawa_theme_mode_$accountScope') ??
        preferences.getString('nawa_theme_mode') ?? 'system';
    initialThemeMode = rawTheme == 'dark'
        ? ThemeMode.dark
        : rawTheme == 'light'
            ? ThemeMode.light
            : ThemeMode.system;
    initialLanguage = preferences.getString('nawa_language_$accountScope') ?? 'ps';
    initialCalendar = preferences.getString('nawa_calendar_$accountScope') ?? 'gregorian';
  }
  AppLanguage.set(initialLanguage);
  AppCalendar.set(initialCalendar);

  try {
    initialApi = await RasanayApi.create(accountKey: accountKey);
    final userId = txt(initialUser?['id'], txt(initialUser?['uid']));
    if (preferences != null && userId.isNotEmpty) {
      final rawFeed = preferences.getString('feed_cache_${userId}_fy');
      if (rawFeed != null && rawFeed.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawFeed);
          if (decoded is List) {
            initialApi!.swr['bootstrap_feed_${userId}_fy'] =
                decoded.map((value) => obj(value)).where((value) => value.isNotEmpty).toList();
          }
        } catch (_) {}
      }
    }
  } catch (_) {}

  runApp(RasanayApp(
    initialApi: initialApi,
    initialUser: initialUser,
    initialThemeMode: initialThemeMode,
    initialLanguage: initialLanguage,
    initialCalendar: initialCalendar,
  ));
}

class _SnappyPageTransitionsBuilder extends PageTransitionsBuilder {
  const _SnappyPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fast = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: fast,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.04, 0), end: Offset.zero).animate(fast),
        child: child,
      ),
    );
  }
}

class _XBalancedScrollPhysics extends ClampingScrollPhysics {
  const _XBalancedScrollPhysics({super.parent});

  @override
  _XBalancedScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _XBalancedScrollPhysics(parent: buildParent(ancestor));

  @override
  double get dragStartDistanceMotionThreshold => 2.5;

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final Tolerance tol = toleranceFor(position);
    if (velocity.abs() < tol.velocity) return null;
    if (velocity > 0.0 && position.pixels >= position.maxScrollExtent) return null;
    if (velocity < 0.0 && position.pixels <= position.minScrollExtent) return null;
    return ClampingScrollSimulation(
      position: position.pixels,
      velocity: velocity,
      friction: 0.015,
      tolerance: tol,
    );
  }
}

class RasanayApp extends StatefulWidget {
  const RasanayApp({
    super.key,
    this.initialApi,
    this.initialUser,
    this.initialThemeMode = ThemeMode.system,
    this.initialLanguage = 'ps',
    this.initialCalendar = 'gregorian',
  });
  final RasanayApi? initialApi;
  final Map<String, dynamic>? initialUser;
  final ThemeMode initialThemeMode;
  final String initialLanguage;
  final String initialCalendar;
  @override
  State<RasanayApp> createState() => _RasanayAppState();
}

class _RasanayAppState extends State<RasanayApp> with WidgetsBindingObserver {
  RasanayApi? api;
  Map<String, dynamic>? me;
  String language = 'ps';
  ThemeMode themeMode = ThemeMode.system;
  bool forceUpdateLocked = false;
  bool checkingUpdate = false;
  Map<String, dynamic> updateInfo = {};
  String? startupError;

  static const MethodChannel _deepLinkChannel = MethodChannel('afghan_rasanay/deep_links');
  Map<String, String>? _pendingPushOpen;
  String? _pendingDeepLink;

  @override
  void initState() {
    super.initState();
    api = widget.initialApi;
    me = widget.initialUser;
    language = widget.initialLanguage;
    themeMode = widget.initialThemeMode;
    AppLanguage.set(language);
    AppCalendar.set(widget.initialCalendar);
    WidgetsBinding.instance.addObserver(this);
    AppLanguage.notifier.addListener(_languageChanged);
    AppCalendar.notifier.addListener(_calendarChanged);
    RasanayNotifications.setNotificationOpenHandler(_handlePushNotificationOpen);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_initializeServices());
      unawaited(_initDeepLinks());
      unawaited(VideoAutoplayPolicy.initialize());
      unawaited(start());
    });
  }

  Future<void> _initializeServices() async {
    unawaited(() async { try { await lk.LiveKitClient.initialize(); } catch (_) {} }());
    unawaited(() async { try { await RasanayNotifications.initialize(); } catch (_) {} }());
    unawaited(() async { try { await FirebasePushService.initialize(); } catch (_) {} }());
    unawaited(() async { try { await AfghanRasanayNotificationScheduler.initialize(); } catch (_) {} }());
  }

  void _languageChanged() {
    if (!mounted) return;
    setState(() => language = AppLanguage.current);
  }

  void _calendarChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && api != null) {
      checkForcedUpdate(api!);
    }
  }

  void _drainPendingPushOpen() {
    final pending = _pendingPushOpen;
    if (pending == null || api == null || me == null) return;
    _pendingPushOpen = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handlePushNotificationOpen(pending);
    });
  }

  void _handlePushNotificationOpen(Map<String, String> data) {
    final client = api;
    final currentUser = me;
    final navigator = RasanayNavigator.navigatorKey.currentState;
    if (client == null || currentUser == null || navigator == null) {
      _pendingPushOpen = data;
      return;
    }
    final targetAccountId = txt(data['recipient_id']);
    final currentAccountId = txt(currentUser['id'], txt(currentUser['uid']));
    if (targetAccountId.isNotEmpty && targetAccountId != currentAccountId) return;

    final actionId = txt(data['action_id']);
    if (actionId.isNotEmpty) {
      unawaited(_handlePushNotificationAction(client, data, actionId));
      return;
    }

    final type = txt(data['notification_type'], txt(data['type'])).toLowerCase();
    final senderId = txt(data['sender_id']);
    final postId = txt(data['post_id']);
    if (type == 'call') {
      checkIncomingCall(context, client);
      return;
    }
    if (type == 'message' && senderId.isNotEmpty) {
      navigator.push(MaterialPageRoute(
        builder: (_) => ThreadPage(
          api: client,
          user: {
            'id': senderId,
            'n': txt(data['sender_name'], 'کارن'),
            'h': txt(data['sender_handle']),
            'avatar': txt(data['sender_avatar']),
          },
        ),
      ));
      return;
    }
    if (postId.isNotEmpty) {
      navigator.push(MaterialPageRoute(
        builder: (_) => PostDetailPage(
          api: client,
          postId: postId,
          me: currentUser,
          onLogin: openLogin,
          onProfile: _openProfileFromPush,
        ),
      ));
    }
  }

  Future<void> _handlePushNotificationAction(
    RasanayApi client,
    Map<String, String> data,
    String actionId,
  ) async {
    final type = txt(data['notification_type'], txt(data['type'])).toLowerCase();
    final actorId = txt(data['actor_id'], txt(data['sender_id']));
    final postId = txt(data['post_id']);
    final replyText = txt(data['action_input']).trim();
    try {
      String message;
      if (actionId == 'follow') {
        if (actorId.isEmpty) return;
        await client.follow(actorId);
        message = 'حساب تعقیب شو.';
      } else if (actionId == 'like') {
        if (postId.isEmpty) return;
        await client.react(postId, 'like');
        message = 'پوسټ مو خوښ کړ.';
      } else if (actionId == 'repost') {
        if (postId.isEmpty) return;
        await client.react(postId, 'repost');
        message = 'پوسټ بیا خپور شو.';
      } else if (actionId == 'reply') {
        if (replyText.isEmpty) return;
        if (type == 'message') {
          if (actorId.isEmpty) return;
          await client.sendMessage(actorId, replyText);
        } else {
          if (postId.isEmpty) return;
          await client.comment(postId, replyText);
        }
        message = 'ځواب مو ولېږه.';
      } else {
        return;
      }
      if (mounted) showAppSnackBar(context, message);
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'د خبرتیا عمل بشپړ نه شو: $e');
    }
  }

  Future<void> _initDeepLinks() async {
    _deepLinkChannel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink') {
        final raw = '${call.arguments ?? ''}'.trim();
        if (raw.isNotEmpty) _handleIncomingDeepLink(raw);
      }
    });
    try {
      final initial = await _deepLinkChannel.invokeMethod<String>('getInitialLink');
      if (initial != null && initial.trim().isNotEmpty) {
        _handleIncomingDeepLink(initial.trim());
      }
    } catch (_) {}
  }

  void _drainPendingDeepLink() {
    final pending = _pendingDeepLink;
    if (pending == null || api == null) return;
    _pendingDeepLink = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleIncomingDeepLink(pending);
    });
  }

  void _openPostFromPush(String postId) {
    final client = api;
    final navigator = RasanayNavigator.navigatorKey.currentState;
    if (client == null || navigator == null || postId.trim().isEmpty) return;
    navigator.push(MaterialPageRoute(
      builder: (_) => PostDetailPage(
        api: client,
        postId: postId.trim(),
        me: me,
        onLogin: openLogin,
        onProfile: _openProfileFromPush,
      ),
    ));
  }

  void _openProfileFromPush(String handle) {
    final client = api;
    final navigator = RasanayNavigator.navigatorKey.currentState;
    if (client == null || navigator == null) return;
    navigator.push(MaterialPageRoute(
      builder: (_) => ProfilePage(
        api: client,
        handle: handle,
        me: me,
        onLogin: openLogin,
        onProfile: _openProfileFromPush,
      ),
    ));
  }

  void _handleIncomingDeepLink(String rawUrl) {
    final client = api;
    final navigator = RasanayNavigator.navigatorKey.currentState;
    if (client == null || navigator == null) {
      _pendingDeepLink = rawUrl;
      return;
    }
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return;
    final host = uri.host.toLowerCase();
    if (uri.scheme != 'nawa' && host != 'afghanrasanay.kesug.com' && host != 'www.afghanrasanay.kesug.com') {
      return;
    }
    final segments = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
    String postId = txt(uri.queryParameters['p'], txt(uri.queryParameters['post'])).trim();
    if (postId.isEmpty && uri.fragment.startsWith('post-')) {
      postId = uri.fragment.substring(5).trim();
    }
    if (postId.isEmpty && segments.length >= 3 && segments[1] == 'status') {
      postId = segments[2].trim();
    } else if (postId.isEmpty && segments.length >= 2 && (segments[0] == 'post' || segments[0] == 'p')) {
      postId = segments[1].trim();
    } else if (postId.isEmpty && uri.scheme == 'nawa' && (host == 'post' || host == 'p') && segments.isNotEmpty) {
      postId = segments[0].trim();
    }
    if (postId.isNotEmpty) {
      _openPostFromPush(postId);
      return;
    }

    String liveId = txt(uri.queryParameters['live'], txt(uri.queryParameters['space'])).trim();
    if (liveId.isEmpty && segments.length >= 2 && (segments[0] == 'live' || segments[0] == 'space')) {
      liveId = segments[1].trim();
    } else if (liveId.isEmpty && uri.scheme == 'nawa' && (host == 'live' || host == 'space') && segments.isNotEmpty) {
      liveId = segments[0].trim();
    }
    if (liveId.isNotEmpty) {
      final currentUser = me;
      if (currentUser != null) {
        navigator.push(MaterialPageRoute(
          builder: (_) => LiveSessionPage(api: client, sessionId: liveId, me: currentUser),
        ));
      } else {
        unawaited(openLogin());
      }
      return;
    }

    String handle = txt(uri.queryParameters['u'], txt(uri.queryParameters['user'], txt(uri.queryParameters['handle']))).trim();
    if (handle.isEmpty && segments.isNotEmpty && segments[0].startsWith('@')) {
      handle = segments[0].substring(1).trim();
    } else if (handle.isEmpty && segments.length >= 2 && (segments[0] == 'u' || segments[0] == 'user' || segments[0] == 'profile')) {
      handle = segments[1].trim();
    } else if (handle.isEmpty && uri.scheme == 'nawa' && host.startsWith('@')) {
      handle = host.substring(1).trim();
    } else if (handle.isEmpty && uri.scheme == 'nawa' && (host == 'u' || host == 'user' || host == 'profile') && segments.isNotEmpty) {
      handle = segments[0].trim();
    }
    if (handle.isNotEmpty) {
      _openProfileFromPush(handle);
      return;
    }

    String query = txt(uri.queryParameters['q']).trim();
    if (query.isEmpty && segments.length >= 2 && segments[0] == 'hashtag') {
      query = '#${segments[1].trim()}';
    }
    if (query.isNotEmpty) {
      navigator.push(MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(query)),
          body: ExplorePage(
            api: client,
            me: me,
            onLogin: openLogin,
            onProfile: _openProfileFromPush,
            onOpenPost: _openPostFromPush,
            initialQuery: query,
          ),
        ),
      ));
    }
  }

  Future<void> checkForcedUpdate(RasanayApi client) async {
    if (checkingUpdate) return;
    checkingUpdate = true;
    try {
      final package = await PackageInfo.fromPlatform();
      final build = int.tryParse(package.buildNumber) ?? 0;
      final remote = await client.appUpdateInfo();
      final minimum = numOf(remote['min_version_code']);
      final required = yes(remote['force_update']) && minimum > 0 && build < minimum;
      if (!mounted) return;
      setState(() {
        updateInfo = remote;
        forceUpdateLocked = required &&
            txt(remote['apk_download_url']).startsWith('https://');
      });
    } catch (_) {
      // An unreachable update endpoint must not prevent normal sign-in.
    } finally {
      checkingUpdate = false;
    }
  }

  Future<void> start() async {
    var client = api;
    if (client == null) {
      try {
        final active = await SavedAccountStore.activeHandle();
        client = await RasanayApi.create(accountKey: active ?? 'default');
        if (!mounted) {
          client.close();
          return;
        }
        setState(() {
          api = client;
          startupError = null;
        });
      } catch (error) {
        if (mounted) setState(() => startupError = '$error');
        return;
      }
    }
    unawaited(_refreshSession(client));
  }

  Future<void> _refreshSession(RasanayApi client) async {
    try {
      final response = await client.session().timeout(const Duration(seconds: 8));
      final user = extractUser(response);
      if (user == null) return;
      final userId = txt(user['id'], txt(user['uid']));
      if (mounted) {
        setState(() {
          me = user;
          startupError = null;
        });
      }
      unawaited(SavedAccountStore.save(user, sessionKey: client.accountKey));
      if (userId.isNotEmpty) {
        unawaited(AccountStore.saveAccount(user, cookieKey: client.accountKey));
        unawaited(AccountStore.setActiveAccountId(userId));
      }
      _drainPendingDeepLink();
      _drainPendingPushOpen();
      unawaited(_syncAccountSettings(client, user));
      unawaited(checkForcedUpdate(client));
      unawaited(AppFontController.sync(client));
      if (userId.isNotEmpty) {
        unawaited(() async {
          try {
            await FirebasePushService.bindAccount(client, userId);
            _drainPendingPushOpen();
          } catch (_) {}
        }());
      }
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        final staleUser = me;
        if (mounted && staleUser != null) setState(() => me = null);
        final handle = txt(staleUser?['h'], txt(staleUser?['handle']));
        final userId = txt(staleUser?['id'], txt(staleUser?['uid']));
        if (handle.isNotEmpty) unawaited(SavedAccountStore.remove(handle));
        if (userId.isNotEmpty) unawaited(AccountStore.removeAccount(userId));
        unawaited(AccountStore.setActiveAccountId(null));
      }
    } catch (_) {
      // Network failures keep the cached session available offline.
    }
  }

  Future<void> _syncAccountSettings(RasanayApi client, Map<String, dynamic> user) async {
    if (yes(user['_restricted'])) return;
    try {
      final settings = await client.settings();
      if (AppLanguage.selectedBeforeLogin) {
        settings['language'] = AppLanguage.current;
        AppLanguage.selectedBeforeLogin = false;
        unawaited(client.saveSettings(settings));
      }
      if (mounted) applySettings(settings);
    } catch (_) {}
  }

  Future<void> openLogin({bool? signup}) async {
    final client = api;
    if (client == null) return;
    final result = await Navigator.push<AuthResult>(context, MaterialPageRoute(
      builder: (_) => AuthPage(api: client, initialSignup: signup ?? false),
    ));
    if (result != null && mounted) await acceptAccount(result);
  }

  Future<void> openAddAccount({bool? signup}) async {
    if (api == null) return;
    final addClient = await RasanayApi.create(
      accountKey: 'add_${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      final navigator = RasanayNavigator.navigatorKey.currentState;
      if (!mounted || navigator == null) {
        addClient.close();
        return;
      }
      final result = await navigator.push<AuthResult>(MaterialPageRoute(
        builder: (_) => AuthPage(api: addClient, initialSignup: signup ?? false),
      ));
      if (result != null && mounted) {
        await acceptAccount(result);
      } else {
        addClient.close();
      }
    } catch (_) {
      addClient.close();
      rethrow;
    }
  }

  Future<void> acceptAccount(AuthResult result) async {
    if (!identical(api, result.api) && api != null && me != null) {
      await FirebasePushService.unregister();
    }
    await SavedAccountStore.save(result.user, sessionKey: result.api.accountKey);
    final id = txt(result.user['id'], txt(result.user['uid']));
    if (id.isNotEmpty) {
      await AccountStore.saveAccount(
        result.user,
        cookieKey: result.api.accountKey,
      );
      await AccountStore.setActiveAccountId(id);
    }
    if (!identical(api, result.api)) api?.close();
    if (!mounted) return;
    setState(() { api = result.api; me = result.user; startupError = null; });
    if (id.isNotEmpty) {
      await FirebasePushService.bindAccount(result.api, id);
      _drainPendingPushOpen();
    }
    await checkForcedUpdate(result.api);
    if (!yes(result.user['_restricted'])) {
      try {
        final settings = await result.api.settings();
        if (AppLanguage.selectedBeforeLogin) {
          settings['language'] = AppLanguage.current;
          await result.api.saveSettings(settings);
          AppLanguage.selectedBeforeLogin = false;
        }
        applySettings(settings);
      } catch (_) {}
    }
  }

  Future<void> switchAccount(String handle) async {
    final savedAccounts = await SavedAccountStore.all();
    var sessionKey = handle;
    for (final row in savedAccounts) {
      if (txt(row['handle']).toLowerCase() == handle.toLowerCase()) {
        sessionKey = txt(row['session_key'], handle);
        break;
      }
    }
    final client = await RasanayApi.create(accountKey: sessionKey);
    try {
      final user = extractUser(await client.session());
      if (user == null) {
        await SavedAccountStore.remove(handle);
        throw const ApiException('دا حساب بېرته ننوتلو ته اړتیا لري؛ بیا یې ورزیات کړئ.');
      }
      if (api != null && me != null) await FirebasePushService.unregister();
      await SavedAccountStore.setActive(sessionKey);
      final id = txt(user['id'], txt(user['uid']));
      if (id.isNotEmpty) {
        await AccountStore.saveAccount(user, cookieKey: sessionKey);
        await AccountStore.setActiveAccountId(id);
      }
      api?.close();
      if (!mounted) { client.close(); return; }
      setState(() { api = client; me = user; });
      if (id.isNotEmpty) {
        await FirebasePushService.bindAccount(client, id);
        _drainPendingPushOpen();
      }
      await checkForcedUpdate(client);
      if (!yes(user['_restricted'])) {
        try { applySettings(await client.settings()); } catch (_) {}
      }
    } catch (e) {
      client.close();
      rethrow;
    }
  }

  void applySettings(Map<String, dynamic> settings) {
    final lang = txt(settings['language'], language);
    final calendar = txt(settings['calendar'], AppCalendar.current);
    final t = txt(settings['theme'], 'auto');
    AppLanguage.set(lang);
    AppCalendar.set(calendar);
    if (!mounted) return;
    setState(() {
      language = lang;
      themeMode = t == 'dark'
          ? ThemeMode.dark
          : t == 'light'
              ? ThemeMode.light
              : ThemeMode.system;
    });
    unawaited(_cacheAccountSettings(lang, calendar, t));
  }

  Future<void> _cacheAccountSettings(String lang, String calendar, String theme) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final scope = (api?.accountKey ?? 'default')
          .toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
      await Future.wait([
        preferences.setString('nawa_language_$scope', lang),
        preferences.setString('nawa_calendar_$scope', calendar),
        preferences.setString('nawa_theme_mode_$scope', theme),
      ]);
    } catch (_) {}
  }

  Future<void> logout() async {
    final client = api;
    if (client == null) return;
    final handle = txt(me?['h']);
    await FirebasePushService.unregister();
    final oldId = txt(me?['id'], txt(me?['uid']));
    try { await client.logout(); } catch (_) {}
    if (handle.isNotEmpty) await SavedAccountStore.remove(handle);
    if (oldId.isNotEmpty) await AccountStore.removeAccount(oldId);
    final saved = await SavedAccountStore.all();
    if (saved.isNotEmpty) {
      await switchAccount(txt(saved.first['handle']));
      return;
    }
    await AccountStore.setActiveAccountId(null);
    if (mounted) setState(() => me = null);
  }

  @override
  Widget build(BuildContext context) {
    const snappyTransitions = PageTransitionsTheme(builders: {
      TargetPlatform.android: _SnappyPageTransitionsBuilder(),
      TargetPlatform.iOS: _SnappyPageTransitionsBuilder(),
    });
    return ValueListenableBuilder<Map<String, String>>(
      valueListenable: AppFontController.fonts,
      builder: (context, _, __) {
    final activeFont = AppFontController.currentFont(language);
    final light = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: brand),
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Color(0xFF17211D),
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(iconTheme: MaterialStateProperty.resolveWith((st) => IconThemeData(size: 26, color: st.contains(MaterialState.selected) ? const Color(0xFF1D9BF0) : const Color(0xFF71767B)))),
      dividerColor: const Color(0xFFEFF3F4),
      cardColor: const Color(0xFFFFFFFF),
      pageTransitionsTheme: snappyTransitions,
      textTheme: _buildDynamicTextTheme(activeFont, Brightness.light),
    );
    final dark = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: brand,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBg,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(iconTheme: MaterialStateProperty.resolveWith((st) => IconThemeData(size: 26, color: st.contains(MaterialState.selected) ? const Color(0xFF1D9BF0) : const Color(0xFF71767B)))),
      dividerColor: const Color(0xFF2F3336),
      cardColor: const Color(0xFF000000),
      pageTransitionsTheme: snappyTransitions,
      textTheme: _buildDynamicTextTheme(activeFont, Brightness.dark),
    );
    return MaterialApp(
      navigatorKey: RasanayNavigator.navigatorKey,
      scrollBehavior: const MaterialScrollBehavior().copyWith(physics: const _XBalancedScrollPhysics()),
      title: 'Nawa',
      debugShowCheckedModeBanner: false,
      theme: light,
      darkTheme: dark,
      themeMode: themeMode,
      locale: Locale(language),
      supportedLocales: const [Locale('ps'), Locale('fa'), Locale('ar'), Locale('ur'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        AccessibilityPrefs.ensureLoaded();
        return ValueListenableBuilder<double>(
          valueListenable: AccessibilityPrefs.textScale,
          builder: (context, textScale, _) => ValueListenableBuilder<bool>(
            valueListenable: AccessibilityPrefs.reduceMotion,
            builder: (context, reduceMotion, _) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: textScale == 1.0
                      ? media.textScaler
                      : TextScaler.linear(textScale),
                  disableAnimations: reduceMotion || media.disableAnimations,
                ),
                child: SafeArea(
                  top: false,
                  bottom: true,
                  child: Directionality(
                    textDirection: AppLanguage.direction,
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              );
            },
          ),
        );
      },
      home: api == null
              ? StartupError(message: startupError ?? 'له سرور سره اړیکه نشته.', onRetry: start)
              : forceUpdateLocked
                  ? ForceUpdatePage(
                      message: txt(updateInfo['update_message'], 'د نوا نوې نسخه نصب کړئ.'),
                      version: txt(updateInfo['latest_version_name']),
                      downloadUrl: txt(updateInfo['apk_download_url']),
                    )
                  : me == null
                  ? AuthPage(
                      api: api!,
                      onAuthenticated: (result) { acceptAccount(result); },
                    )
                  : AppShell(
                      api: api!,
                      me: me,
                      language: language,
                      onLogin: openLogin,
                      onLogout: logout,
                      onSwitchAccount: switchAccount,
                      onAddAccount: openAddAccount,
                      onMeChanged: (value) => setState(() => me = value),
                      onSettingsChanged: applySettings,
                    ),
    );
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppLanguage.notifier.removeListener(_languageChanged);
    AppCalendar.notifier.removeListener(_calendarChanged);
    RasanayNotifications.setNotificationOpenHandler(null);
    api?.close();
    super.dispose();
  }
}

class AppealPage extends StatefulWidget {
  const AppealPage({super.key, required this.api, required this.user, required this.onExit, required this.onAccountRestored});
  final RasanayApi api;
  final Map<String, dynamic> user;
  final VoidCallback onExit;
  final ValueChanged<Map<String, dynamic>> onAccountRestored;
  @override
  State<AppealPage> createState() => _AppealPageState();
}

class _AppealPageState extends State<AppealPage> {
  final username = TextEditingController();
  final email = TextEditingController();
  final text = TextEditingController();
  Map<String, dynamic> state = {};
  String? idImageData;
  String? idFileName;
  bool loading = true;
  bool sending = false;
  String? error;

  @override
  void initState() {
    super.initState();
    username.text = txt(widget.user['h']);
    email.text = txt(widget.user['email']);
    load();
  }

  Future<void> _pickIdCard() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    final ext = picked.path.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
    if (mounted) {
      setState(() {
        idImageData = 'data:image/$ext;base64,${base64Encode(bytes)}';
        idFileName = picked.name;
      });
    }
  }

  Future<void> load() async {
    try {
      final sessionUser = extractUser(await widget.api.session());
      if (sessionUser != null && !yes(sessionUser['_restricted'])) {
        widget.onAccountRestored(sessionUser);
        return;
      }
      final value = await widget.api.myAppeal();
      if (mounted) setState(() { state = value; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = '$e'; });
    }
  }

  Future<void> submit() async {
    if (username.text.trim().isEmpty) {
      setState(() => error = 'مهرباني وکړئ خپل کارن نوم ولیکئ.');
      return;
    }
    if (text.text.trim().length < 20) {
      setState(() => error = 'وضاحت باید لږ تر لږه ۲۰ توري ولري.');
      return;
    }
    setState(() { sending = true; error = null; });
    try {
      await widget.api.submitAppeal(
        text.text.trim(),
        username: username.text.trim(),
        email: email.text.trim(),
        idImage: idImageData,
      );
      text.clear();
      idImageData = null;
      idFileName = null;
      await load();
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appeal = obj(state['appeal']);
    final pending = txt(appeal['status']) == 'pending';
    return Scaffold(
      appBar: AppBar(
        title: const Text('د حساب د بیاکتنې غوښتنه'),
        actions: [
          IconButton(tooltip: tr('حالت تازه کول'), onPressed: load, icon: const Icon(Icons.refresh)),
          IconButton(
            tooltip: tr('له حسابه وتل'),
            onPressed: () async {
              await widget.api.logout();
              widget.onExit();
            },
            icon: const Icon(Icons.logout_outlined),
          ),
        ],
      ),
      body: loading
        ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
        : ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Icon(Icons.lock_person_outlined, size: 54),
              const SizedBox(height: 12),
              Text(txt(widget.user['_moderation_reason'], txt(state['moderation_reason'], 'ستاسې حساب محدود شوی دی.')),
                textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 18),
              if (appeal.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('د بیا غوښتنې حالت: ') + verificationStatusLabel(appeal['status'])),
                      const SizedBox(height: 8),
                      Text(txt(appeal['text'], txt(appeal['appeal_text']))),
                      if (txt(appeal['staff_note']).isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(tr('د ادارې ځواب: ') + txt(appeal['staff_note'])),
                      ],
                    ]),
                  ),
                ),
              ],
              if (!pending) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: username,
                  textDirection: AppLanguage.direction,
                  decoration: InputDecoration(
                    labelText: tr('کارن نوم (Username)'),
                    prefixText: '@',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: email,
                  textDirection: AppLanguage.direction,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: tr('برېښنالیک (Email)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: sending ? null : _pickIdCard,
                  icon: const Icon(Icons.badge_outlined),
                  label: Text(
                    idFileName != null
                        ? tr('پېژندپاڼه غوره شوه: ') + idFileName!
                        : tr('د پېژندپاڼې انځور پورته کړئ (اختیاري)'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: text,
                  minLines: 5,
                  maxLines: 10,
                  maxLength: 3000,
                  decoration: InputDecoration(
                    labelText: tr('د بیا غوښتنې وضاحت'),
                    hintText: tr('د پرېکړې په اړه خپل وضاحت او اړوند معلومات ولیکئ (لږ تر لږه ۲۰ توري).'),
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: sending ? null : submit,
                  child: sending ? const CircularProgressIndicator() : const Text('بیا غوښتنه ولېږئ'),
                ),
              ] else
                const Text('ستاسې غوښتنه د ادارې تر ارزونې لاندې ده.'),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
                TextButton(onPressed: load, child: const Text('بیا هڅه')),
              ],
            ],
          ),
    );
  }

  @override
  void dispose() { username.dispose(); email.dispose(); text.dispose(); super.dispose(); }
}

class ForceUpdatePage extends StatelessWidget {
  const ForceUpdatePage({
    super.key,
    required this.message,
    required this.version,
    required this.downloadUrl,
  });
  final String message;
  final String version;
  final String downloadUrl;

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: false,
    child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/icon.png', width: 88, height: 88),
                const SizedBox(height: 22),
                const Icon(Icons.system_update_alt_rounded, size: 44, color: brand),
                const SizedBox(height: 14),
                const Text('د نوا نوې نسخه اړینه ده',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                if (version.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text('${tr('نسخه')} $version'),
                  ),
                const SizedBox(height: 14),
                Text(message, textAlign: TextAlign.center,
                  style: const TextStyle(height: 1.7)),
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(downloadUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('نوی اپلیکیشن ډاونلوډ کړئ'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class StartupError extends StatelessWidget {
  const StartupError({super.key, required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: darkBg,
    body: Center(child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_outlined, color: Colors.white70, size: 48),
        const SizedBox(height: 14),
        const Text('Nawa', style: TextStyle(color: Colors.white, fontSize: 24)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 16),
        FilledButton(onPressed: onRetry, child: const Text('بیا هڅه وکړئ')),
      ]),
    )),
  );
}

typedef LoginAction = Future<void> Function({bool? signup});

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.api,
    required this.me,
    required this.language,
    required this.onLogin,
    required this.onLogout,
    required this.onSwitchAccount,
    required this.onAddAccount,
    required this.onMeChanged,
    required this.onSettingsChanged,
  });
  final RasanayApi api;
  final Map<String, dynamic>? me;
  final String language;
  final LoginAction onLogin;
  final Future<void> Function() onLogout;
  final Future<void> Function(String handle) onSwitchAccount;
  final LoginAction onAddAccount;
  final ValueChanged<Map<String, dynamic>?> onMeChanged;
  final ValueChanged<Map<String, dynamic>> onSettingsChanged;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;
  final feedKey = GlobalKey<FeedPageState>();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _drawerOpen = false;
  List<Map<String, dynamic>> _drawerAccounts = [];
  Map<String, dynamic> _drawerFollowCounts = {};
  bool _drawerThemeBusy = false;
  Map<String, dynamic> counts = {'notifications': 0, 'messages': 0};
  Timer? badgeTimer;
  Timer? callTimer;
  Timer? parentalTimer;
  static const String _notificationOptInPromptKey =
      'notification_opt_in_prompted_v1';
  bool _notificationPromptCheckInFlight = false;
  bool _notificationPromptCompletedInMemory = false;

  @override
  void initState() {
    super.initState();
    parentalTimer = startParentalPing(widget.api);
    callTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
      checkIncomingCall(context, widget.api);
    });
    refreshBadges();
    badgeTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        refreshBadges();
      }
    });
    // AppShell is only mounted after authentication; ask after the Home frame
    // is visible so permission is never requested on the splash or login screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_maybeShowNotificationOptInPrompt());
    });
  }

  Future<void> _maybeShowNotificationOptInPrompt() async {
    if (!Platform.isAndroid ||
        widget.me == null ||
        index != 0 ||
        _notificationPromptCheckInFlight ||
        _notificationPromptCompletedInMemory) {
      return;
    }
    _notificationPromptCheckInFlight = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferences.getBool(_notificationOptInPromptKey) == true) {
        _notificationPromptCompletedInMemory = true;
        return;
      }

      // Read the OS state first. Already-authorized users never see another prompt.
      final permissionGranted =
          await FirebasePushService.areNotificationsEnabled();
      if (!mounted || permissionGranted == null) return;
      if (permissionGranted) {
        _notificationPromptCompletedInMemory = true;
        await preferences.setBool(_notificationOptInPromptKey, true);
        return;
      }

      final permissionStatus = await Permission.notification.status;
      if (permissionStatus.isPermanentlyDenied || permissionStatus.isRestricted) {
        _notificationPromptCompletedInMemory = true;
        await preferences.setBool(_notificationOptInPromptKey, true);
        return;
      }

      // Firebase is the only code path that requests POST_NOTIFICATIONS.
      // Persist the one-time answer as soon as Android returns the result.
      await FirebasePushService.requestPermission();
      _notificationPromptCompletedInMemory = true;
      await preferences.setBool(_notificationOptInPromptKey, true);
    } catch (_) {
      // Permission or Firebase errors must never block the Home screen.
    } finally {
      _notificationPromptCheckInFlight = false;
    }
  }

  Future<void> refreshBadges() async {
    if (widget.me == null) return;
    try {
      final value = await widget.api.unreadCounts();
      if (mounted) setState(() => counts = value);
    } catch (_) {}
  }

  Future<void> _loadDrawerDetails() async {
    final handle = txt(widget.me?['h']);
    if (widget.me == null || handle.isEmpty) return;
    try {
      final saved = await SavedAccountStore.all();
      final profile = await widget.api.profile(handle);
      if (!mounted) return;
      setState(() {
        _drawerAccounts = saved;
        _drawerFollowCounts = obj(profile['counts']);
      });
    } catch (_) {
      if (mounted) setState(() => _drawerAccounts = []);
    }
  }

  void _openAccountSwitcher() {
    if (widget.me == null) return;
    unawaited(AccountSwitcherSheet.show(
      context,
      api: widget.api,
      currentHandle: txt(widget.me?['h']),
      onSwitch: widget.onSwitchAccount,
      onAddAccount: widget.onAddAccount,
    ));
  }

  Future<void> _toggleDrawerTheme() async {
    if (_drawerThemeBusy) return;
    String selected = Theme.of(context).brightness == Brightness.dark ? 'dark' : 'light';
    try {
      final settings = await widget.api.settings();
      selected = txt(settings['theme'], 'auto');
    } catch (_) {}
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('د بڼې ټاکل', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 10),
              RadioListTile<String>(
                value: 'light',
                groupValue: selected,
                onChanged: (value) => updateSheet(() => selected = value!),
                title: const Text('روښانه'),
                secondary: const Icon(Icons.light_mode_outlined),
                contentPadding: EdgeInsets.zero,
              ),
              RadioListTile<String>(
                value: 'dark',
                groupValue: selected,
                onChanged: (value) => updateSheet(() => selected = value!),
                title: const Text('تور'),
                secondary: const Icon(Icons.dark_mode_outlined),
                contentPadding: EdgeInsets.zero,
              ),
              RadioListTile<String>(
                value: 'auto',
                groupValue: selected,
                onChanged: (value) => updateSheet(() => selected = value!),
                title: const Text('د موبایل تنظیمات'),
                secondary: const Icon(Icons.settings_brightness_outlined),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext, selected),
                  child: const Text('ساتل'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() => _drawerThemeBusy = true);
    try {
      final settings = await widget.api.settings();
      final next = Map<String, dynamic>.from(settings)..['theme'] = choice;
      await widget.api.saveSettings(next);
      if (mounted) widget.onSettingsChanged(next);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => _drawerThemeBusy = false);
    }
  }

  Future<void> _quickToggleDrawerTheme() async {
    if (_drawerThemeBusy) return;
    final nextTheme = Theme.of(context).brightness == Brightness.dark ? 'light' : 'dark';
    setState(() => _drawerThemeBusy = true);
    try {
      final settings = await widget.api.settings();
      final next = Map<String, dynamic>.from(settings)..['theme'] = nextTheme;
      await widget.api.saveSettings(next);
      if (mounted) widget.onSettingsChanged(next);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => _drawerThemeBusy = false);
    }
  }

  Future<void> _showProfileQr() async {
    final handle = txt(widget.me?['h']);
    if (handle.isEmpty) return;
    final link = nawaProfileShareUrl(handle);
    final qrUrl = Uri.https('quickchart.io', '/qr', {'text': link, 'size': '260', 'margin': '2'}).toString();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('ستاسو د پروفایل QR کوډ',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: DiskCachedImage(
                qrUrl,
                width: 220,
                height: 220,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox(
                  width: 220, height: 220,
                  child: Center(child: Icon(Icons.qr_code_2_rounded, size: 96, color: Colors.black54)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Directionality(textDirection: TextDirection.ltr, child: Text('@$handle')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (mounted) showAppSnackBar(context, 'د پروفایل لینک کاپي شو.');
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('لینک کاپي'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Share.share(link, subject: 'نوا — پروفایل'),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('شریکول'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  void _openDrawerFollowList(String type) {
    final userId = txt(widget.me?['id'], txt(widget.me?['uid']));
    if (userId.isEmpty) return;
    _pushDrawerPage(FollowListPage(
      api: widget.api, userId: userId, type: type,
      onProfile: openProfile, me: widget.me, onLogin: widget.onLogin,
    ));
  }

  Future<void> _openFabMenu() async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    if (yes(widget.me?['_restricted'])) {
      showAppSnackBar(context, 'ستاسې حساب محدود شوی دی؛ اوس پوسټ نه شئ خپرولی.');
      return;
    }
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: verifiedBlue),
              title: const Text('نوی پوسټ', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () => Navigator.pop(ctx, 'post'),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, color: Colors.redAccent),
              title: const Text('ژوندۍ ویډیو', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () => Navigator.pop(ctx, 'video'),
            ),
            ListTile(
              leading: const Icon(Icons.spatial_audio_off_outlined, color: verifiedBlue),
              title: const Text('خبرو خونه (Space)', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () => Navigator.pop(ctx, 'audio'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || pick == null) return;
    if (pick == 'post') {
      await openCompose();
      return;
    }
    try {
      final created = await widget.api.startLiveSession(
        type: pick,
        title: pick == 'video' ? 'ژوندۍ خپرونه' : 'د خبرو خونه',
      );
      if (!mounted) return;
      await Navigator.push(context, _spacePageRoute<void>(LiveSessionPage(
        api: widget.api, sessionId: txt(created['id']), me: widget.me!, isHost: true,
      )));
      if (mounted) await feedKey.currentState?.loadFollowedLiveSessions();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> openCompose() async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    if (yes(widget.me?['_restricted'])) {
      showAppSnackBar(context, 'ستاسې حساب محدود شوی دی؛ اوس پوسټ نه شئ خپرولی.');
      return;
    }
    BackgroundPostUploader.onCompleted = () async {
      if (!mounted) return;
      await feedKey.currentState?.reload();
    };
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ComposePage(api: widget.api, user: widget.me!)),
    );
    if (mounted && BackgroundPostUploader.state.value.active) {
      setState(() => index = 0);
    }
    if (mounted) {
      final feed = feedKey.currentState;
      if (feed != null) await feed.loadFollowedLiveSessions();
    }
    if (done == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('ستاسې پوسټ خپور شو — تر ۱ ساعت پورې یې سمولی شئ'),
        action: SnackBarAction(label: tr('وګورئ'), onPressed: () => setState(() => index = 0)),
      ));
      setState(() => index = 0);
      await feedKey.currentState?.reload();
    }
  }

  void openPost(String id) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => PostDetailPage(
        api: widget.api,
        postId: id,
        me: widget.me,
        onLogin: widget.onLogin,
        onProfile: openProfile,
      ),
    ));
  }

  void openProfile(String handle) {
    final clean = handle.trim().replaceFirst(RegExp(r'^@+'), '');
    if (clean.isEmpty) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => ProfilePage(
        api: widget.api,
        handle: clean,
        me: widget.me,
        onLogin: widget.onLogin,
        onProfile: openProfile,
      ),
    ));
  }

  Future<void> _pushDrawerPage(Widget page) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (!mounted) return;
    setState(() {
      index = 0;
      _showTopBar = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_drawerOpen) _scaffoldKey.currentState?.openDrawer();
    });
  }

  void _openProfileFromDrawer(String handle) {
    final clean = handle.trim().replaceFirst(RegExp(r'^@+'), '');
    if (clean.isEmpty) return;
    _pushDrawerPage(ProfilePage(
      api: widget.api,
      handle: clean,
      me: widget.me,
      onLogin: widget.onLogin,
      onProfile: openProfile,
    ));
  }

  void _handlePushOpened(Map<String, String> payload) {
    if (!mounted || widget.me == null) return;
    final targetUserId = (payload['recipient_id'] ?? '').trim();
    final activeUserId = txt(widget.me?['id'], txt(widget.me?['uid']));
    if (targetUserId.isNotEmpty && targetUserId != activeUserId) return;
    final type = (payload['type'] ?? '').toLowerCase();
    final postId = (payload['post_id'] ?? '').trim();
    final senderId = (payload['sender_id'] ?? '').trim();
    if (type == 'message' && senderId.isNotEmpty) {
      setState(() { index = 4; _showTopBar = true; });
      Navigator.push(context, MaterialPageRoute(
        builder: (_) => ThreadPage(
          api: widget.api,
          user: {
            'id': senderId,
            'h': payload['sender_handle'] ?? '',
            'n': payload['sender_name'] ?? tr('نوا'),
            'avatar': payload['sender_avatar'] ?? '',
          },
          onRead: refreshBadges,
        ),
      )).then((_) => refreshBadges());
      return;
    }
    if (postId.isNotEmpty) { openPost(postId); return; }
    final senderHandle = (payload['sender_handle'] ?? '').trim();
    if (senderHandle.isNotEmpty) { openProfile(senderHandle); return; }
    if (type == 'message') {
      setState(() { index = 4; _showTopBar = true; });
    } else if (type.isNotEmpty) {
      setState(() { index = 3; _showTopBar = true; });
    }
  }

  DateTime? _lastBack;
  bool _showTopBar = true;

  void _openSettings(Map<String, dynamic> user) {
    _pushDrawerPage(SettingsPage(
      api: widget.api,
      me: user,
      onLogout: widget.onLogout,
      onSwitchAccount: widget.onSwitchAccount,
      onAddAccount: widget.onAddAccount,
      onMeChanged: widget.onMeChanged,
      onSettingsChanged: widget.onSettingsChanged,
    ));
  }

  void _openBookmarks(Map<String, dynamic> user) {
    _pushDrawerPage(BookmarksPage(
      api: widget.api,
      me: user,
      onLogin: widget.onLogin,
      onProfile: openProfile,
      onOpenPost: openPost,
    ));
  }

  void _openFollowRequests() {
    _pushDrawerPage(FollowRequestsPage(api: widget.api));
  }

  void _openSessions() {
    _pushDrawerPage(SessionsPage(api: widget.api, onLogout: widget.onLogout));
  }

  void _openBlocks() {
    _pushDrawerPage(BlockListsPage(api: widget.api));
  }

  void _openLists() {
    _pushDrawerPage(ListsPage(api: widget.api, me: widget.me));
  }

  void _openCommunities() {
    _pushDrawerPage(CommunitiesPage(api: widget.api, me: widget.me));
  }

  void _handleBack() {
    if (_drawerOpen) {
      _scaffoldKey.currentState?.closeDrawer();
      setState(() {
        index = 0;
        _showTopBar = true;
      });
      _lastBack = null;
      return;
    }
    if (index != 0) {
      setState(() => index = 0);
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < const Duration(milliseconds: 2000)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.me ?? <String, dynamic>{};
    final pages = <Widget>[
      SizedBox.expand(
        child: FeedPage(
          key: feedKey,
          api: widget.api,
        me: widget.me,
        onLogin: widget.onLogin,
        onProfile: openProfile,
        onOpenPost: openPost,
        onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
          onOpenSearch: () => setState(() => index = 1),
        ),
      ),
      ExplorePage(
        api: widget.api,
        me: widget.me,
        onLogin: widget.onLogin,
        onProfile: openProfile,
        onOpenPost: openPost,
        onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      ReelsPage(
        api: widget.api,
        me: widget.me,
        onLogin: widget.onLogin,
        onProfile: openProfile,
        onOpenPost: openPost,
      ),
      NotificationsPage(
        api: widget.api,
        onOpenPost: openPost,
        onProfile: openProfile,
        isActive: index == 3,
        onRead: refreshBadges,
      ),
      ChatsPage(
        api: widget.api,
        userId: txt(user['id']),
        onProfile: openProfile,
        onRead: refreshBadges,
      ),
    ];
    final safeIndex = index.clamp(0, 4).toInt();

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: _xTimelineBackground(context),
        key: _scaffoldKey,
        onDrawerChanged: (opened) {
          _drawerOpen = opened;
          if (opened) unawaited(_loadDrawerDetails());
        },
        appBar: safeIndex != 0 && safeIndex != 1 && _showTopBar ? AppBar(
          backgroundColor: _xTimelineBackground(context),
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          centerTitle: true,
          leading: Builder(
            builder: (drawerContext) => IconButton(
              tooltip: tr('د حساب مېنو پرانیستل'),
              onPressed: () => Scaffold.of(drawerContext).openDrawer(),
              icon: CircleAvatar(
                radius: 17,
                backgroundColor: brand.withOpacity(.16),
                backgroundImage: txt(user['avatar']).isNotEmpty
                    ? diskCachedImageProvider(widget.api.imageUrl(txt(user['avatar'])))
                    : null,
                child: txt(user['avatar']).isEmpty
                    ? Text(txt(user['n'], 'ر').substring(0, 1),
                        style: const TextStyle(color: brand, fontWeight: FontWeight.bold))
                    : null,
              ),
            ),
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.asset(
                  'assets/icon.png',
                  width: 34,
                  height: 34,
                  errorBuilder: (_, __, ___) => Container(
                    color: brand,
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    child: const Text('ر', style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 21,
                    )),
                  ),
                ),
              ),
              const SizedBox(width: 9),
            ],
          ),
          actions: [
            IconButton(
              tooltip: tr('لټون'),
              onPressed: () => setState(() => index = 1),
              icon: const Icon(Icons.search_rounded),
            ),
            const SizedBox(width: 5),
          ],
        ) : null,
        drawer: Drawer(
          backgroundColor: _xTimelineBackground(context),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          child: SafeArea(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  decoration: BoxDecoration(
                    color: _xTimelineBackground(context),
                    border: Border(bottom: BorderSide(
                      color: Theme.of(context).dividerColor,
                      width: .6,
                    )),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _Avatar(api: widget.api, user: user, size: 58),
                          const Spacer(),
                          ..._drawerAccounts
                              .where((account) =>
                                  txt(account['handle']).toLowerCase() !=
                                  txt(user['h']).toLowerCase())
                              .take(3)
                              .map((account) {
                                final miniUser = <String, dynamic>{
                                  'n': txt(account['name'], txt(account['handle'], 'ر')),
                                  'avatar': txt(account['avatar']),
                                };
                                return Padding(
                                  padding: const EdgeInsetsDirectional.only(start: 5),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: _openAccountSwitcher,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Theme.of(context).dividerColor,
                                          width: 1,
                                        ),
                                      ),
                                      child: _Avatar(
                                        api: widget.api,
                                        user: miniUser,
                                        size: 29,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                          const SizedBox(width: 7),
                          Material(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: tr('د حسابونو ترمنځ اوښتل'),
                              icon: const Icon(Icons.more_vert_rounded, size: 20),
                              onPressed: _openAccountSwitcher,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Row(children: [
                        Flexible(child: VerifiedName(
                        name: txt(user['n'], 'کارن'),
                        verified: yes(user['v']),
                        verifiedTier: txt(user['verified_tier'], 'blue'),
                        miniBadge: txt(user['mini_badge']),
                      miniBadgeLogo: txt(user['organization_logo']),
                        isSpokesperson: yes(user['is_spokesperson']),
                        organizationName: txt(user['organization_name']),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      )),
                      ]),
                      const SizedBox(height: 2),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          '@' + txt(user['h']),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(color: Theme.of(context).hintColor),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              _openDrawerFollowList('following');
                            },
                            child: RichText(text: TextSpan(
                              style: Theme.of(context).textTheme.bodySmall,
                              children: [
                                TextSpan(
                                  text: shortCount(_drawerFollowCounts['following']),
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                                TextSpan(text: ' ${tr('تعقیب')}'),
                              ],
                            )),
                          ),
                          const SizedBox(width: 18),
                          InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              _openDrawerFollowList('followers');
                            },
                            child: RichText(text: TextSpan(
                              style: Theme.of(context).textTheme.bodySmall,
                              children: [
                                TextSpan(
                                  text: shortCount(_drawerFollowCounts['followers']),
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                                TextSpan(text: ' ${tr('تعقیبوونکي')}'),
                              ],
                            )),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: const Text('پروفایل', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        onTap: () { Navigator.pop(context); _openProfileFromDrawer(txt(user['h'])); },
                      ),
                      ListTile(
                        leading: const Icon(Icons.verified_outlined),
                        title: const Text('تایید / اشتراک', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(
                            builder: (_) => VerificationHubPage(api: widget.api, user: user),
                          ));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.groups_outlined),
                        title: const Text('ټولنې', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        onTap: () { Navigator.pop(context); _openCommunities(); },
                      ),
                      ListTile(
                        leading: const Icon(Icons.bookmark_border),
                        title: const Text('خوندي شوي', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        onTap: () { Navigator.pop(context); _openBookmarks(user); },
                      ),
                      if (txt(user['verified_tier']).toLowerCase() == 'gold' ||
                          txt(user['verified_tier']).toLowerCase() == 'gray' ||
                          yes(user['can_download_video']))
                        ListTile(
                          leading: const Icon(Icons.download_for_offline_outlined),
                          title: const Text('آفلاین ویډیوګانې', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          onTap: () {
                            Navigator.pop(context);
                            _pushDrawerPage(const OfflineVideosPage());
                          },
                        ),
                      ListTile(
                        leading: const Icon(Icons.list_alt_outlined),
                        title: const Text('لېستونه', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        onTap: () { Navigator.pop(context); _openLists(); },
                      ),
                      ListTile(
                        leading: const Icon(Icons.graphic_eq),
                        title: const Text('د خبرو خونې', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        onTap: () {
                          Navigator.pop(context);
                          _pushDrawerPage(LiveSessionsPage(api: widget.api, me: user));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.rocket_launch_outlined),
                        title: const Text('د پنځوونکو سټوډیو', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        onTap: () {
                          Navigator.pop(context);
                          _pushDrawerPage(SponsoredAdsPage(api: widget.api));
                        },
                      ),
                      if (['admin', 'moderator'].contains(txt(user['role'])))
                        ListTile(
                          leading: const Icon(Icons.admin_panel_settings_outlined),
                          title: const Text('اداري برخه', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(context, MaterialPageRoute(
                              builder: (_) => AdminPage(api: widget.api, role: txt(user['role'])),
                            ));
                          },
                        ),
                      const Divider(height: 18),
                      ListTile(
                        leading: const Icon(Icons.settings_outlined),
                        title: const Text('تنظیمات او محرمیت', style: TextStyle(fontWeight: FontWeight.w600)),
                        onTap: () { Navigator.pop(context); _openSettings(user); },
                      ),
                      ListTile(
                        leading: const Icon(Icons.help_outline),
                        title: const Text('د مرستې مرکز', style: TextStyle(fontWeight: FontWeight.w600)),
                        onTap: () async {
                          Navigator.pop(context);
                          await launchUrl(Uri.parse('https://afghanrasanay.kesug.com/community-rules.html'),
                            mode: LaunchMode.externalApplication);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton.filledTonal(
                              tooltip: tr('د رڼا او تیاره حالت بدلول'),
                              onPressed: _drawerThemeBusy ? null : _quickToggleDrawerTheme,
                              icon: _drawerThemeBusy
                                  ? const SizedBox(width: 18, height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2))
                                  : Icon(Theme.of(context).brightness == Brightness.dark
                                      ? Icons.light_mode_outlined
                                      : Icons.dark_mode_outlined),
                            ),
                            IconButton.filledTonal(
                              tooltip: tr('د پروفایل QR کوډ'),
                              onPressed: () {
                                Navigator.pop(context);
                                unawaited(_showProfileQr());
                              },
                              icon: const Icon(Icons.qr_code_2_rounded),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            final show = notification.direction != ScrollDirection.reverse;
            // Keep the Home app bar fixed while the feed scrolls to avoid viewport jumps.
            if (safeIndex != 0 && show != _showTopBar && mounted) {
              setState(() => _showTopBar = show);
            }
            return false;
          },
          child: IndexedStack(index: safeIndex, children: pages),
        ),
        floatingActionButton: safeIndex == 0
            ? FloatingActionButton(
                backgroundColor: brand,
                foregroundColor: Colors.white,
                onPressed: _openFabMenu,
                tooltip: tr('نوی پوسټ'),
                child: const Icon(Icons.add_rounded, size: 30),
              )
            : null,
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 4),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<BackgroundUploadState>(
              valueListenable: BackgroundPostUploader.state,
              builder: (context, upState, _) {
                if (!upState.active && !upState.done && upState.error == null) {
                  return const SizedBox.shrink();
                }
                final isErr = upState.error != null;
                return Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _xTimelineBackground(context),
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context).dividerColor.withOpacity(0.55),
                        width: 0.6,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                upState.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isErr ? Colors.redAccent : null,
                                ),
                              ),
                            ),
                            if (upState.active)
                              InkWell(
                                onTap: BackgroundPostUploader.cancel,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  child: Text(
                                    'لغو',
                                    style: TextStyle(
                                      color: brand,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                            else if (isErr) ...[
                              InkWell(
                                onTap: () => unawaited(openCompose()),
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 6, 2),
                                  child: Text(
                                    'پېش‌لیکونه',
                                    style: TextStyle(
                                      color: brand,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: BackgroundPostUploader.dismiss,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 6, 2),
                                  child: Text(
                                    'لرې کول',
                                    style: TextStyle(
                                      color: Theme.of(context).hintColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (upState.active)
                        LinearProgressIndicator(
                          minHeight: 2.5,
                          value: upState.progress,
                          color: brand,
                          backgroundColor: brand.withOpacity(0.18),
                        )
                      else if (upState.done)
                        LinearProgressIndicator(
                          minHeight: 2.5,
                          value: 1.0,
                          color: Colors.green,
                          backgroundColor: Colors.green.withOpacity(0.18),
                        ),
                    ],
                  ),
                );
              },
            ),
            NavigationBar(
          height: 52,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
          backgroundColor: _xTimelineBackground(context),
          surfaceTintColor: Colors.transparent,
          indicatorColor: Colors.transparent,
          elevation: 0,
          selectedIndex: safeIndex,
          onDestinationSelected: (value) {
            if (value == 0) {
              if (index != 0) {
                setState(() => index = 0);
                return;
              }
              final feed = feedKey.currentState;
              if (feed != null) {
                if (feed.isAtTop) {
                  unawaited(feed.reload());
                } else {
                  unawaited(feed.scrollToTop());
                }
              }
              return;
            }
            if (value == 3) {
              setState(() {
                counts['notifications'] = 0;
                index = value;
                _showTopBar = true;
              });
              unawaited(widget.api.markNotificationsRead().catchError((_) {}));
            } else if (value == 4) {
              setState(() {
                counts['messages'] = 0;
                index = value;
                _showTopBar = true;
              });
              unawaited(widget.api.markMessagesRead().catchError((_) {}));
            } else {
              setState(() {
                index = value;
                _showTopBar = true;
              });
            }
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined, size: 24),
              selectedIcon: const Icon(Icons.home_rounded, size: 25),
              label: tr('کور'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.search_rounded, size: 24),
              selectedIcon: const Icon(Icons.search_rounded, size: 25),
              label: tr('کشف'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.video_library_outlined, size: 24),
              selectedIcon: const Icon(Icons.video_library_rounded, size: 25),
              label: tr('رېلز'),
            ),
            NavigationDestination(
              icon: _BadgeIcon(icon: Icons.notifications_none_rounded,
                count: numOf(counts['notifications']), size: 24),
              selectedIcon: _BadgeIcon(icon: Icons.notifications_rounded,
                count: numOf(counts['notifications']), size: 25),
              label: tr('خبرتیاوې'),
            ),
            NavigationDestination(
              icon: _BadgeIcon(icon: Icons.mail_outline_rounded,
                count: numOf(counts['messages']), size: 24),
              selectedIcon: _BadgeIcon(icon: Icons.mail_rounded,
                count: numOf(counts['messages']), size: 25),
              label: tr('پیغامونه'),
            ),
          ],
            ),
          ],
        ),
        ),
      ),
    );
  }
  @override
  void dispose() {
    badgeTimer?.cancel();
    callTimer?.cancel();
    parentalTimer?.cancel();
    super.dispose();
  }
}

class _BadgeIcon extends StatelessWidget {
  const _BadgeIcon({required this.icon, required this.count, this.size = 19});
  final IconData icon;
  final int count;
  final double size;
  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
    Icon(icon, size: size),
    if (count > 0)
      Positioned(
        top: -7, right: -9,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(color: verifiedBlue, borderRadius: BorderRadius.circular(20)),
          child: Text(count > 99 ? '۹۹+' : fa('$count'),
            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
        ),
      ),
  ]);
}

class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.api,
    this.initialSignup = false,
    this.initialForgot = false,
    this.initialIdentifier,
    this.accountKeyOverride,
    this.onAuthenticated,
  });
  final RasanayApi api;
  final bool initialSignup;
  final bool initialForgot;
  final String? initialIdentifier;
  final String? accountKeyOverride;
  final ValueChanged<AuthResult>? onAuthenticated;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final name = TextEditingController();
  final handle = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  RasanayApi? _accountApi;
  String? _accountHandle;
  DateTime? birthDate;

  bool signupMode = false;
  bool codeSent = false;
  bool forgotMode = false;
  bool resetCodeSent = false;
  bool termsAccepted = false;
  bool busy = false;
  String? error;
  String? notice;

  @override
  void initState() {
    super.initState();
    signupMode = widget.initialSignup;
    forgotMode = widget.initialForgot;
    if (widget.initialIdentifier != null) handle.text = widget.initialIdentifier!;
  }

  Future<RasanayApi> _apiForEnteredAccount() async {
    final handleValue = handle.text.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    if (handleValue.isEmpty) throw const ApiException('کارن نوم ولیکئ.');
    if (widget.accountKeyOverride != null) {
      _accountHandle = handleValue;
      return widget.api;
    }
    if (_accountApi != null && _accountHandle != handleValue) {
      _accountApi!.close();
      _accountApi = null;
    }
    _accountHandle = handleValue;
    _accountApi ??= await RasanayApi.create(accountKey: handleValue);
    return _accountApi!;
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final lastAllowed = DateTime(now.year - 16, now.month, now.day);
    final chosen = await showDatePicker(
      context: context,
      initialDate: birthDate ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: lastAllowed,
      helpText: tr('د زېږون نېټه وټاکئ'),
      cancelText: tr('لغوه'),
      confirmText: tr('تایید'),
    );
    if (chosen != null && mounted) setState(() => birthDate = chosen);
  }

  String _birthDateValue(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Future<void> _openLegal(String path) async {
    final url = Uri.parse('https://afghanrasanay.kesug.com/$path');
    if (!await openWebLink(url) && mounted) {
      showAppSnackBar(context, 'دا لینک نه پرانیستل کېږي.');
    }
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() { busy = true; error = null; notice = null; });
    try {
      dynamic result;
      if (forgotMode && !resetCodeSent) {
        await widget.api.forgotPassword(handle.text.trim());
        if (mounted) setState(() {
          resetCodeSent = true;
          notice = 'که دا حساب برېښنالیک ولري، د بیا ټاکلو کوډ ورته ولېږل شو.';
        });
        return;
      }
      if (forgotMode && resetCodeSent) {
        await widget.api.resetPassword(
          handle.text.trim(),
          code.text.trim(),
          password.text,
        );
        if (mounted) setState(() {
          forgotMode = false;
          resetCodeSent = false;
          signupMode = false;
          code.clear();
          password.clear();
          notice = 'پټنوم بدل شو. اوس له نوي پټنوم سره ننوځئ.';
        });
        return;
      }
      if (signupMode && !codeSent) {
        final dob = birthDate;
        if (dob == null) throw ApiException(tr('د زېږون نېټه ټاکل اړین دي.'));
        final now = DateTime.now();
        final minimumDate = DateTime(now.year - 16, now.month, now.day);
        if (dob.isAfter(minimumDate)) {
          throw const ApiException('د ثبت لپاره باید لږ تر لږه ۱۶ کلن یاست.');
        }
        if (!termsAccepted) {
          throw const ApiException('د کارولو شرایط او د ټولنې اصول ومنئ.');
        }
        final accountApi = await _apiForEnteredAccount();
        await accountApi.sendSignupCode(
          name: name.text.trim(),
          handle: handle.text.trim().replaceFirst(RegExp(r'^@'), ''),
          email: email.text.trim(),
          password: password.text,
          termsAccepted: termsAccepted,
          birthDate: _birthDateValue(birthDate!),
        );
        if (mounted) setState(() {
          codeSent = true;
          notice = 'د تایید شپږ عددي کوډ ستاسې برېښنالیک ته ولېږل شو.';
        });
        return;
      }
      final accountApi = await _apiForEnteredAccount();
      if (signupMode) {
        result = await accountApi.signup(code.text.trim());
      } else {
        final name = handle.text.trim().replaceFirst(RegExp(r'^@'), '');
        try {
          result = await accountApi.login(name, password.text);
        } catch (e) {
          if (!'$e'.contains('(2FA)') || !mounted) rethrow;
          final entered = await _askText(context, '$e');
          if (entered == null) rethrow;
          result = await accountApi.login(name, password.text, entered);
        }
      }
      if (!mounted) return;
      final user = extractUser(result);
      if (user == null) {
        throw const ApiException('حساب تایید نه شو؛ د سرور ځواب کې د کارن معلومات نشته.');
      }
      final authResult = AuthResult(user: user, api: accountApi);
      _accountApi = null;
      _accountHandle = null;
      if (Navigator.of(context).canPop()) {
        Navigator.pop(context, authResult);
      } else {
        widget.onAuthenticated?.call(authResult);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool ltr = false,
    bool obscure = false,
    TextInputType? keyboard,
    List<String>? autofillHints,
    Widget? suffix,
  }) {
    bool hidden = obscure;
    return StatefulBuilder(
      builder: (context, setFieldState) => TextField(
        controller: controller,
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        keyboardType: keyboard,
        autofillHints: autofillHints,
        obscureText: hidden,
        autocorrect: !ltr && !obscure,
        enableSuggestions: !obscure,
        textInputAction: TextInputAction.next,
        style: const TextStyle(fontSize: 19),
        decoration: InputDecoration(
          hintText: tr(label),
          suffixIcon: obscure
              ? IconButton(
                  tooltip: tr(hidden ? 'پټنوم ښودل' : 'پټنوم پټول'),
                  icon: Icon(
                    hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setFieldState(() => hidden = !hidden),
                )
              : suffix,
          filled: true,
          fillColor: Theme.of(context).brightness == Brightness.dark
              ? Theme.of(context).cardColor
              : Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide(color: Theme.of(context).dividerColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: BorderSide(color: Theme.of(context).dividerColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(17),
            borderSide: const BorderSide(color: brand, width: 1.7),
          ),
        ),
      ),
    );
  }

  Widget _legalLink(String label, String path) => TextButton(
    onPressed: () => _openLegal(path),
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      foregroundColor: brand,
      padding: const EdgeInsets.symmetric(horizontal: 7),
    ),
    child: Text(label),
  );

  @override
  Widget build(BuildContext context) {
    final title = forgotMode
        ? (resetCodeSent ? 'نوی پټنوم وټاکئ' : 'پټنوم مو هېر شوی؟')
        : signupMode
            ? (codeSent ? 'د برېښنالیک تایید' : 'نوی حساب جوړ کړئ')
            : 'ننوتل';
    final subtitle = forgotMode
        ? 'خپل کارن نوم یا برېښنالیک ولیکئ.'
        : signupMode
            ? (codeSent
                ? 'هغه شپږ عددي کوډ ولیکئ چې برېښنالیک ته مو راغلی.'
                : 'د نوا لپاره نوی حساب جوړ کړئ.')
            : 'خپل حساب ته ننوځئ او له ټولنې سره یوځای شئ.';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: _BrandLogo(size: 72)),
                  const SizedBox(height: 10),
                  Center(
                    child: SizedBox(
                      width: 148,
                      child: DropdownButtonFormField<String>(
                        value: AppLanguage.current,
                        isDense: true,
                        decoration: InputDecoration(
                          labelText: tr('ژبه'),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: [
                          DropdownMenuItem(value: 'ps', child: Text(tr('پښتو'), style: const TextStyle(fontSize: 13))),
                          DropdownMenuItem(value: 'fa', child: Text(tr('دري'), style: const TextStyle(fontSize: 13))),
                          const DropdownMenuItem(value: 'ar', child: Text('العربية', style: TextStyle(fontSize: 13))),
                          const DropdownMenuItem(value: 'ur', child: Text('اردو', style: TextStyle(fontSize: 13))),
                          const DropdownMenuItem(value: 'en', child: Text('English', style: TextStyle(fontSize: 13))),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          AppLanguage.set(value, userInitiated: true);
                          setState(() {});
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.start,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).hintColor,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (signupMode && !codeSent) ...[
                    _field(name, 'بشپړ نوم'),
                    const SizedBox(height: 13),
                    _field(handle, 'کارن نوم (انګلیسي)', ltr: true),
                    const SizedBox(height: 13),
                    _field(email, 'برېښنالیک', ltr: true,
                      keyboard: TextInputType.emailAddress),
                    const SizedBox(height: 8),
                    Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: const Icon(Icons.calendar_month_outlined),
                        title: const Text('د زېږون نېټه'),
                        subtitle: Text(
                          birthDate == null
                              ? 'حتمي ده؛ عمر باید لږ تر لږه ۱۶ کاله وي.'
                              : _birthDateValue(birthDate!),
                          textDirection: TextDirection.ltr,
                        ),
                        trailing: const Icon(Icons.edit_calendar_outlined),
                        onTap: busy ? null : _pickBirthDate,
                      ),
                    ),
                    const SizedBox(height: 13),
                    _field(password, 'پټنوم', obscure: true),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: termsAccepted,
                      onChanged: busy ? null : (v) => setState(() => termsAccepted = v ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('ما د '),
                          GestureDetector(
                            onTap: () => _openLegal('terms.html'),
                            child: const Text('کارولو شرایط', style: TextStyle(color: brand, decoration: TextDecoration.underline)),
                          ),
                          const Text(' او '),
                          GestureDetector(
                            onTap: () => _openLegal('community-rules.html'),
                            child: const Text('د ټولنې اصول', style: TextStyle(color: brand, decoration: TextDecoration.underline)),
                          ),
                          const Text(' ولوستل او منم.'),
                        ],
                      ),
                      activeColor: brand,
                    ),
                  ] else if (signupMode && codeSent) ...[
                    _field(code, 'د تایید ۶ عددي کوډ', ltr: true,
                      keyboard: TextInputType.number),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        AppLanguage.current == 'en'
                            ? "Can't find the code? Check your Spam or Junk folder."
                            : 'که کوډ په Inbox کې نه وي، Spam/Junk فولډر هم وګورئ.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        codeSent = false;
                        code.clear();
                        notice = null;
                      }),
                      child: const Text('د حساب معلومات بېرته سمول'),
                    ),
                  ] else if (forgotMode) ...[
                    _field(handle, 'کارن نوم یا برېښنالیک', ltr: true,
                      keyboard: TextInputType.emailAddress),
                    if (resetCodeSent) ...[
                      const SizedBox(height: 13),
                      _field(code, 'د تایید ۶ عددي کوډ', ltr: true,
                        keyboard: TextInputType.number),
                      const SizedBox(height: 13),
                      _field(password, 'نوی پټنوم', obscure: true),
                    ],
                  ] else ...[
                    _field(
                      handle,
                      'کارن نوم یا برېښنالیک',
                      ltr: true,
                      keyboard: TextInputType.emailAddress,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                    ),
                    const SizedBox(height: 13),
                    _field(
                      password,
                      'پټنوم',
                      obscure: true,
                      autofillHints: const [AutofillHints.password],
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: busy ? null : () => setState(() {
                          forgotMode = true;
                          resetCodeSent = false;
                          notice = null;
                          error = null;
                        }),
                        child: const Text('پټنوم مو هېر شوی؟'),
                      ),
                    ),
                  ],
                  if (notice != null) ...[
                    const SizedBox(height: 9),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: brand.withOpacity(.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(notice!, style: const TextStyle(color: brand, height: 1.5)),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 9),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(error!, style: const TextStyle(color: Colors.red, height: 1.5)),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: busy ? null : submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).brightness == Brightness.dark
                            ? brand
                            : brand,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(60),
                        shape: const StadiumBorder(),
                      ),
                      child: busy
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(
                              forgotMode
                                  ? (resetCodeSent ? 'پټنوم بدلول' : 'کوډ راولېږئ')
                                  : signupMode
                                      ? (codeSent ? 'حساب جوړ کړئ' : 'د تایید کوډ ولېږئ')
                                      : 'ننوځئ',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!forgotMode && !codeSent)
                    TextButton(
                      onPressed: busy ? null : () => setState(() {
                        signupMode = !signupMode;
                        termsAccepted = false;
                        error = null;
                        notice = null;
                      }),
                      child: Text(
                        signupMode ? 'حساب لرئ؟ ننوتل' : 'نوی حساب جوړ کړئ',
                        style: const TextStyle(color: brand, fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (forgotMode)
                    TextButton(
                      onPressed: busy ? null : () => setState(() {
                        forgotMode = false;
                        resetCodeSent = false;
                        error = null;
                        notice = null;
                      }),
                      child: const Text('بېرته ننوتل'),
                    ),
                  const SizedBox(height: 20),
                  Divider(color: Theme.of(context).dividerColor),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      _legalLink('محرمیت', 'privacy.html'),
                      _legalLink('شرایط', 'terms.html'),
                      _legalLink('د ټولنې اصول', 'community-rules.html'),
                      _legalLink('حساب حذفول', 'account-deletion.html'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    name.dispose();
    handle.dispose();
    email.dispose();
    password.dispose();
    code.dispose();
    _accountApi?.close();
    super.dispose();
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo({this.size = 42});
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .24),
    child: Image.asset(
      'assets/icon.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: size, height: size, color: brand,
        alignment: Alignment.center,
        child: Text('ر', style: TextStyle(color: Colors.white, fontSize: size * .65, fontWeight: FontWeight.bold)),
      ),
    ),
  );
}

class ReelsPage extends StatefulWidget {
  const ReelsPage({
    super.key, required this.api, required this.me, required this.onLogin,
    required this.onProfile, required this.onOpenPost,
  });
  final RasanayApi api;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;
  final ValueChanged<String> onOpenPost;

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = items.isEmpty; error = null; });
    try {
      final data = await widget.api.reels();
      final values = RasanayApi.list(data['items']).map(obj).toList();
      if (mounted) setState(() { items = values; loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading && items.isEmpty) {
      return const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2));
    }
    if (items.isEmpty && error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(error!, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        TextButton(onPressed: load, child: Text(tr('بیا هڅه'))),
      ]));
    }
    if (items.isEmpty) return Center(child: Text(tr('تر اوسه لنډې ویډیوګانې نشته.')));
    return Column(
      children: [
        if (loading) const LinearProgressIndicator(minHeight: 2),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(error!, style: const TextStyle(color: Colors.red)),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: load,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              cacheExtent: 450,
              itemCount: items.length,
              itemBuilder: (context, index) => RepaintBoundary(child: PostCard(
                api: widget.api,
                post: items[index],
                me: widget.me,
                onLogin: widget.onLogin,
                onProfile: widget.onProfile,
                onOpen: () => widget.onOpenPost(txt(items[index]['id'])),
                onOpenVideo: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => VideoSwipePlayerPage(api: widget.api, posts: items, startIndex: index,
                    me: widget.me, onLogin: widget.onLogin, onProfile: widget.onProfile),
                )),
                onUpdated: (updated) {
                  if (!mounted) return;
                  setState(() {
                    final id = txt(updated['id']);
                    final at = items.indexWhere((p) => txt(p['id']) == id);
                    if (at >= 0) items[at] = updated;
                  });
                },
              )),
            ),
          ),
        ),
      ],
    );
  }
}


class BackgroundUploadState {
  final bool active;
  final double? progress;
  final String label;
  final String? error;
  final bool done;
  const BackgroundUploadState({
    this.active = false,
    this.progress,
    this.label = '',
    this.error,
    this.done = false,
  });
}

class BackgroundPostUploader {
  BackgroundPostUploader._();
  static final ValueNotifier<BackgroundUploadState> state =
      ValueNotifier<BackgroundUploadState>(const BackgroundUploadState());
  static CancelToken? _cancelToken;
  static Future<void> Function()? onCompleted;
  static int _jobId = 0;
  static bool get isActive => state.value.active;

  static void cancel() {
    _jobId++;
    try {
      _cancelToken?.cancel('user_cancelled');
    } catch (_) {}
    _cancelToken = null;
    state.value = const BackgroundUploadState();
  }

  static void dismiss() {
    if (!state.value.active) {
      state.value = const BackgroundUploadState();
    }
  }

  static void startUpload(
    Future<void> Function(
      CancelToken token,
      void Function(double? progress, String label) onProgress,
    ) task, {
    Future<void> Function()? onSuccess,
  }) {
    if (state.value.active) return;
    _jobId++;
    final myJob = _jobId;
    try {
      _cancelToken?.cancel('superseded');
    } catch (_) {}
    final token = CancelToken();
    _cancelToken = token;
    state.value = const BackgroundUploadState(
      active: true,
      progress: null,
      label: 'پوسټ لېږل کېږي...',
    );
    unawaited(() async {
      try {
        await task(token, (p, lbl) {
          if (myJob != _jobId || token.isCancelled) return;
          state.value = BackgroundUploadState(
            active: true,
            progress: p,
            label: lbl,
          );
        });
        if (myJob != _jobId || token.isCancelled) return;
        _cancelToken = null;
        state.value = const BackgroundUploadState(
          active: false,
          progress: 1.0,
          label: 'پوسټ خپور شو',
          done: true,
        );
        try {
          await onCompleted?.call();
        } catch (_) {}
        try {
          await onSuccess?.call();
        } catch (_) {}
        await Future<void>.delayed(const Duration(seconds: 2));
        if (myJob == _jobId && state.value.done) {
          state.value = const BackgroundUploadState();
        }
      } on DioException catch (e) {
        if (CancelToken.isCancel(e) || myJob != _jobId) {
          if (myJob == _jobId) state.value = const BackgroundUploadState();
          return;
        }
        state.value = BackgroundUploadState(
          active: false,
          label: 'اپلوډ ناکام شو',
          error: e.message ?? '$e',
        );
        final toastContext = RasanayNavigator.navigatorKey.currentContext;
        if (toastContext != null) {
          showAppSnackBar(toastContext, e.message ?? '$e');
        }
      } catch (e) {
        if (myJob != _jobId || token.isCancelled) return;
        state.value = BackgroundUploadState(
          active: false,
          label: 'اپلوډ ناکام شو',
          error: '$e',
        );
        final toastContext = RasanayNavigator.navigatorKey.currentContext;
        if (toastContext != null) showAppSnackBar(toastContext, '$e');
      }
    }());
  }
}

class VideoAutoplayPolicy {
  VideoAutoplayPolicy._();
  static final ValueNotifier<bool> wifi = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> cellular = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> cellularAllowed = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> dataSaver = ValueNotifier<bool>(false);
  static StreamSubscription<List<ConnectivityResult>>? _subscription;

  static bool get canAutoplay =>
      !dataSaver.value && (wifi.value || (cellular.value && cellularAllowed.value));

  static Future<void> setDataSaver(bool value) async {
    dataSaver.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('nawa_data_saver', value);
    } catch (_) {}
  }

  static void _update(List<ConnectivityResult> results) {
    wifi.value = results.contains(ConnectivityResult.wifi);
    cellular.value = results.contains(ConnectivityResult.mobile);
  }

  static Future<void> initialize() async {
    try {
      cellularAllowed.value = await VideoAutoplayPreference.read();
    } catch (_) {
      cellularAllowed.value = false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      dataSaver.value = prefs.getBool('nawa_data_saver') ?? false;
    } catch (_) {
      dataSaver.value = false;
    }
    try {
      _update(await Connectivity().checkConnectivity());
    } catch (_) {
      wifi.value = false;
      cellular.value = false;
    }
    _subscription ??= Connectivity().onConnectivityChanged.listen(
      _update,
      onError: (_) {
        wifi.value = false;
        cellular.value = false;
      },
    );
  }
}


Future<void> showBookmarkFolderPicker(
  BuildContext context,
  RasanayApi api,
  String postId,
) async {
  try {
    final info = await api.bookmarkFolderInfo();
    if (!context.mounted) return;
    if (!yes(info['allowed'])) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => VerificationPage(
            api: api,
            initialTier: 'gold',
            initialCategory: 'journalist',
          ),
        ),
      );
      return;
    }

    var folders = RasanayApi.list(info['items']);
    while (context.mounted) {
      final selected = await showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheetContext) => ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: Text(tr('نوی فولډر')),
              onTap: () => Navigator.pop(sheetContext, '__create__'),
            ),
            for (final folder in folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(txt(obj(folder)['name'])),
                onTap: () => Navigator.pop(
                  sheetContext,
                  numOf(obj(folder)['id']).toInt().toString(),
                ),
              ),
          ],
        ),
      );
      if (selected == null) return;

      if (selected == '__create__') {
        final name = await _askText(context, tr('نوی فولډر'));
        if (name == null || name.trim().isEmpty || !context.mounted) return;
        await api.createFolder(name.trim());
        final refreshed = await api.bookmarkFolderInfo();
        folders = RasanayApi.list(refreshed['items']);
        continue;
      }

      final folderId = int.tryParse(selected);
      if (folderId == null) return;
      await api.setFolder(postId, folderId);
      if (context.mounted) {
        showAppSnackBar(
          context,
          AppLanguage.current == 'en'
              ? 'Added to your folder'
              : 'پوسټ فولډر ته اضافه شو',
        );
      }
      return;
    }
  } catch (error) {
    if (context.mounted) showAppSnackBar(context, '$error');
  }
}

void _showBookmarkToast(
  BuildContext context,
  RasanayApi api,
  String postId,
  bool added,
) {
  showAppSnackBar(
    context,
    AppLanguage.current == 'en'
        ? (added ? 'Added to Bookmarks' : 'Removed from Bookmarks')
        : (added ? 'پوسټ خوندي شو' : 'له نښه‌شویو لرې شو'),
    actionLabel: added
        ? (AppLanguage.current == 'en' ? 'Add to folder' : 'فولډر ته اضافه کړئ')
        : null,
    onAction: added
        ? () => unawaited(showBookmarkFolderPicker(context, api, postId))
        : null,
  );
}

class VideoPostPlayer extends StatefulWidget {
  const VideoPostPlayer({
    super.key, this.api, this.url, this.posterUrl, this.filePath, this.postId = '',
    this.durationSeconds,
    this.autoPlayOnWifi = false, this.fullScreen = false,
    this.autoStart = false, this.onOpenFullscreen,
    this.showFullScreenControls = true, this.onControllerChanged,
    this.preload = false,
  });
  final RasanayApi? api;
  final String? url;
  final String? posterUrl;
  final String? filePath;
  final String postId;
  final int? durationSeconds;
  final bool autoPlayOnWifi;
  final bool fullScreen;
  final bool autoStart;
  final VoidCallback? onOpenFullscreen;
  final bool showFullScreenControls;
  final ValueChanged<VideoPlayerController?>? onControllerChanged;
  final bool preload;

  @override
  State<VideoPostPlayer> createState() => _VideoPostPlayerState();
}

class _VideoPostPlayerState extends State<VideoPostPlayer> with WidgetsBindingObserver {
  VideoPlayerController? controller;
  bool failed = false, visible = false, userPaused = false, manualPlay = false, _initStarted = false;
  bool muted = false;
  bool _playRequested = false;
  bool _pendingPlay = false;
  bool _initializing = false;
  bool _lastPlaying = false;
  bool _lastBuffering = false;
  VideoPlayerController? _listenedController;
  Duration _lastKnownDuration = Duration.zero;

  void _attachPlayerListener(VideoPlayerController player) {
    _listenedController?.removeListener(_handlePlayerValueChanged);
    _listenedController = player;
    _lastPlaying = player.value.isPlaying;
    _lastBuffering = player.value.isBuffering;
    player.addListener(_handlePlayerValueChanged);
  }

  void _handlePlayerValueChanged() {
    final player = _listenedController;
    if (!mounted || player == null) return;
    final value = player.value;
    final wasRequested = _playRequested;
    if (value.isPlaying) {
      _playRequested = false;
      _pendingPlay = false;
    }
    final changed = _lastPlaying != value.isPlaying ||
        _lastBuffering != value.isBuffering ||
        wasRequested != _playRequested;
    _lastPlaying = value.isPlaying;
    _lastBuffering = value.isBuffering;
    if (changed) setState(() {});
  }

  void _requestPlay(VideoPlayerController player) {
    if (player.value.isPlaying || _playRequested) return;
    _pendingPlay = false;
    _playRequested = true;
    if (mounted) setState(() {});
    unawaited(player.play().catchError((_) {
      if (mounted) {
        setState(() {
          _playRequested = false;
          _pendingPlay = false;
        });
      }
    }));
  }

  void _requestPause(VideoPlayerController player) {
    _pendingPlay = false;
    _playRequested = false;
    unawaited(player.pause());
    if (mounted) setState(() {});
  }

  bool _showCenterPlay(VideoPlayerValue value) =>
      !value.isPlaying && !value.isBuffering && !_playRequested;

  Duration _effectiveDuration(VideoPlayerValue value) {
    if (value.duration > Duration.zero) {
      _lastKnownDuration = value.duration;
      return value.duration;
    }
    if (_lastKnownDuration > Duration.zero) return _lastKnownDuration;
    final fallback = widget.durationSeconds ?? 0;
    if (fallback > 0) return Duration(seconds: fallback);
    return Duration.zero;
  }
  double speed = 1;
  int loadVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    VideoAutoplayPolicy.wifi.addListener(_networkChanged);
    VideoAutoplayPolicy.cellular.addListener(_networkChanged);
    VideoAutoplayPolicy.cellularAllowed.addListener(_networkChanged);
    VideoAutoplayPolicy.dataSaver.addListener(_networkChanged);
    // Keep feed initialization bounded to visible posts; pre-initializing every
    // cached list child can start many simultaneous video streams and delay them all.
    // Only the active fullscreen item (autoStart) or a local preview initializes
    // immediately. Neighbouring pages wait until they become visible and eligible.
    if (widget.autoStart || widget.preload || (widget.filePath?.isNotEmpty ?? false)) {
      _initStarted = true;
      _initializing = true;
      unawaited(_initialize());
    }
  }

  void _ensureInitialized() {
    if (_initStarted || failed) return;
    _initStarted = true;
    _initializing = true;
    unawaited(_initialize());
    if (mounted) setState(() {});
  }

  void _networkChanged() {
    if (!mounted) return;
    if (!widget.fullScreen && visible && !_initStarted &&
        VideoAutoplayPolicy.canAutoplay) {
      _ensureInitialized();
    }
    _syncPlayback();
  }

  void _visibilityChanged(VisibilityInfo info) {
    final next = info.visibleFraction >= (widget.fullScreen ? .65 : .35);
    if (visible == next) return;
    visible = next;
    if (!visible) {
      manualPlay = false;
      final player = controller;
      if (player?.value.isPlaying == true) _requestPause(player!);
    } else {
      // Prepare only the video actually entering the viewport. This warms the
      // decoder before a manual tap but never overrides autoplay/data-saver policy.
      if (!_initStarted && VideoAutoplayPolicy.canAutoplay) {
        _ensureInitialized();
      } else {
        _syncPlayback();
      }
    }
  }

  void _syncPlayback() {
    final player = controller;
    if (player == null || !player.value.isInitialized) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final resumed = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    if (widget.fullScreen) {
      if (resumed && widget.autoStart) {
        if (!player.value.isPlaying && !_playRequested) _requestPlay(player);
      } else if (player.value.isPlaying || _playRequested) {
        _requestPause(player);
      }
      return;
    }
    final active = visible && resumed;
    if (!active) {
      if (player.value.isPlaying || _playRequested) _requestPause(player);
      return;
    }
    final canAutoplay = VideoAutoplayPolicy.canAutoplay;
    if ((manualPlay || (widget.autoPlayOnWifi && canAutoplay)) &&
        !userPaused && !player.value.isPlaying && !_playRequested) {
      _requestPlay(player);
    } else if (!canAutoplay && !manualPlay && player.value.isPlaying) {
      _requestPause(player);
    }
  }

  void _togglePlayback() {
    final player = controller;
    if (player == null || !player.value.isInitialized) {
      // Preserve the very first tap while the network controller is being prepared.
      // _initialize() starts playback immediately after its initialize future resolves.
      userPaused = false;
      manualPlay = true;
      _pendingPlay = true;
      _ensureInitialized();
      if (mounted) setState(() {});
      return;
    }
    if (player.value.isPlaying || _playRequested) {
      userPaused = true;
      manualPlay = false;
      _requestPause(player);
    } else {
      userPaused = false;
      manualPlay = true;
      _requestPlay(player);
    }
  }

  String _videoClock(Duration value) {
    final seconds = value.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Future<VideoPlayerController> _createNetworkVideoController(Uri uri) async {
    final headers = await widget.api?.videoHeaders(uri.toString()) ??
        const <String, String>{};
    if (!mounted) throw StateError('ویډیو پلیر تړل شوی دی');

    final mobileData = VideoAutoplayPolicy.cellular.value &&
        !VideoAutoplayPolicy.wifi.value;
    final fast = cloudinaryPlayback(uri, mobileData: mobileData);
    Object? lastError;

    if (fast != uri) {
      final fastController = VideoPlayerController.networkUrl(
        fast,
        httpHeaders: headers,
      );
      try {
        // A slow Cloudinary transcode must not hold the original URL hostage.
        await fastController.initialize().timeout(
          const Duration(milliseconds: 1300),
        );
        if (fastController.value.isInitialized) return fastController;
        lastError = StateError('د چټکې ویډیو بڼه چمتو نه شوه');
      } catch (error) {
        lastError = error;
        try {
          await fastController.dispose();
        } catch (_) {}
      }
    }

    final attempts = <Map<String, String>>[
      headers,
      if (headers.isNotEmpty) const <String, String>{},
    ];
    for (final requestHeaders in attempts) {
      final candidate = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: requestHeaders,
      );
      try {
        await candidate.initialize();
        if (candidate.value.isInitialized) return candidate;
        lastError = StateError('ویډیو چمتو نه شوه');
      } catch (error) {
        lastError = error;
      }
      try {
        await candidate.dispose();
      } catch (_) {}
    }

    if (widget.api != null) {
      try {
        final cached = await widget.api!.downloadVideoToCache(uri.toString());
        final fileCtrl = VideoPlayerController.file(cached);
        await fileCtrl.initialize();
        if (fileCtrl.value.isInitialized) return fileCtrl;
        await fileCtrl.dispose();
      } catch (error) {
        lastError = error;
      }
    }
    throw StateError('د ویډیو جریان پرانیستل نه شو: $lastError');
  }

  Future<void> _initialize() async {
    _initializing = true;
    final version = ++loadVersion;
    VideoPlayerController? source;
    try {
      if (widget.filePath != null && widget.filePath!.isNotEmpty) {
        source = VideoPlayerController.file(File(widget.filePath!));
      } else {
        final uri = Uri.tryParse(widget.url?.trim() ?? '');
        if (uri == null || uri.host.isEmpty ||
            (uri.scheme != 'https' && uri.scheme != 'http')) {
          if (mounted && version == loadVersion) setState(() => failed = true);
          return;
        }
        source = await _createNetworkVideoController(uri);
      }
      if (!mounted || version != loadVersion) {
        await source?.dispose();
        return;
      }
      final player = source!;
      controller = player;
      if (!player.value.isInitialized) await player.initialize();
      _attachPlayerListener(player);
      await player.setVolume(muted ? 0.0 : 1.0);
      if (!mounted || version != loadVersion) return;
      if (player.value.duration > Duration.zero) {
        _lastKnownDuration = player.value.duration;
      }
      if (!player.value.isInitialized ||
          (player.value.duration <= Duration.zero && (widget.durationSeconds ?? 0) <= 0)) {
        _listenedController?.removeListener(_handlePlayerValueChanged);
        _listenedController = null;
        controller = null;
        widget.onControllerChanged?.call(null);
        await player.dispose();
        if (mounted) setState(() => failed = true);
        return;
      }
      widget.onControllerChanged?.call(player);
      if (_pendingPlay) {
        _pendingPlay = false;
        _requestPlay(player);
      } else {
        _syncPlayback();
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (source != null && identical(controller, source)) {
        _listenedController?.removeListener(_handlePlayerValueChanged);
        _listenedController = null;
        controller = null;
        widget.onControllerChanged?.call(null);
        await source.dispose();
      }
      _pendingPlay = false;
      _playRequested = false;
      if (mounted && version == loadVersion) setState(() => failed = true);
    } finally {
      if (mounted) {
        _initializing = false;
        setState(() {});
      }
    }
  }

  @override
  void didUpdateWidget(covariant VideoPostPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.filePath != widget.filePath || oldWidget.api != widget.api) {
      final old = controller;
      _listenedController?.removeListener(_handlePlayerValueChanged);
      _listenedController = null;
      _playRequested = false;
      _pendingPlay = false;
      _initializing = false;
      controller = null; failed = false; userPaused = false; manualPlay = false; _initStarted = false; _lastKnownDuration = Duration.zero;
      if (old != null) {
        widget.onControllerChanged?.call(null);
        unawaited(old.dispose());
      }
      if (widget.autoStart || visible || (widget.filePath?.isNotEmpty ?? false)) {
        _initStarted = true;
        _initialize();
      }
    }
    if ((!oldWidget.autoStart && widget.autoStart ||
         !oldWidget.preload && widget.preload) &&
        !_initStarted && !failed) {
      _ensureInitialized();
    }
    if (oldWidget.autoStart != widget.autoStart ||
        oldWidget.fullScreen != widget.fullScreen) {
      _syncPlayback();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      final player = controller;
      if (player?.value.isPlaying == true) unawaited(player!.pause());
    } else {
      _syncPlayback();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    VideoAutoplayPolicy.wifi.removeListener(_networkChanged);
    VideoAutoplayPolicy.cellular.removeListener(_networkChanged);
    VideoAutoplayPolicy.cellularAllowed.removeListener(_networkChanged);
    VideoAutoplayPolicy.dataSaver.removeListener(_networkChanged);
    loadVersion++;
    _listenedController?.removeListener(_handlePlayerValueChanged);
    _listenedController = null;
    final old = controller;
    controller = null;
    if (old != null) {
      widget.onControllerChanged?.call(null);
      old.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = controller;
    if (failed) {
      return AspectRatio(
        aspectRatio: widget.fullScreen ? 9 / 16 : 16 / 9,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('دا ویډیو نه شي پرانیستل کېدای.'),
              TextButton.icon(
                onPressed: () {
                  setState(() => failed = false);
                  unawaited(_initialize());
                },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('بیا هڅه وکړئ'),
              ),
            ],
          ),
        ),
      );
    }
    if (player == null || !player.value.isInitialized) {
      return VisibilityDetector(
        key: ValueKey('video-ph-${identityHashCode(this)}-${widget.postId}'),
        onVisibilityChanged: _visibilityChanged,
        child: GestureDetector(
          onTap: _togglePlayback,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.fullScreen ? 0 : 12),
            child: AspectRatio(
              aspectRatio: widget.fullScreen ? 9/16 : 16/9,
              child: VideoPosterBox(
            url: widget.url,
            posterUrl: (widget.posterUrl?.trim().isNotEmpty ?? false)
                ? (widget.api?.imageUrl(widget.posterUrl!.trim()) ?? widget.posterUrl!.trim())
                : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: _pendingPlay
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                  ),
                ),
                if ((widget.durationSeconds ?? 0) > 0)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.all(Radius.circular(20))),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(
                          _videoClock(Duration(seconds: widget.durationSeconds!)),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
              ),
            ),
          ),
        ),
      );
    }
    final ratio = player.value.aspectRatio > 0 ? player.value.aspectRatio : 16/9;
    final video = GestureDetector(
      onTap: widget.fullScreen
          ? null
          : () {
              if (!player.value.isPlaying) {
                _togglePlayback();
              } else {
                widget.onOpenFullscreen?.call();
              }
            },
      child: VideoPlayer(player),
    );
    return VisibilityDetector(
      key: ValueKey('video-${identityHashCode(this)}-${widget.postId}'),
      onVisibilityChanged: _visibilityChanged,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.fullScreen ? 0 : 12),
        child: widget.fullScreen
            ? Stack(
                alignment: Alignment.center,
                children: [
                  Center(child: AspectRatio(aspectRatio: ratio, child: video)),
                  if (_playRequested)
                    const IgnorePointer(
                      child: SizedBox(
                        width: 25,
                        height: 25,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.3,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                        ),
                      ),
                    )
                  else if (_showCenterPlay(player.value))
                    Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        color: Colors.white,
                        iconSize: 56,
                        onPressed: _togglePlayback,
                        icon: const Icon(Icons.play_arrow),
                      ),
                    ),
                  if (widget.showFullScreenControls) ...[
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 49,
                      child: VideoProgressIndicator(
                        player,
                        allowScrubbing: true,
                        colors: const VideoProgressColors(
                          playedColor: brand,
                          bufferedColor: Colors.white54,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 7,
                      right: 7,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(.42),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(children: [
                          IconButton(
                            color: Colors.white,
                            onPressed: _togglePlayback,
                            icon: Icon(player.value.isPlaying ? Icons.pause : Icons.play_arrow),
                          ),
                          IconButton(
                            color: Colors.white,
                            onPressed: () {
                              muted = !muted;
                              unawaited(player.setVolume(muted ? 0 : 1));
                              setState(() {});
                            },
                            icon: Icon(muted ? Icons.volume_off_outlined : Icons.volume_up_outlined),
                          ),
                          Text(
                            _effectiveDuration(player.value) > Duration.zero
                                ? '${_videoClock(player.value.position)} / ${_videoClock(_effectiveDuration(player.value))}'
                                : _videoClock(player.value.position),
                            style: const TextStyle(color: Colors.white, fontSize: 11),
                          ),
                          const Spacer(),
                          PopupMenuButton<double>(
                            initialValue: speed,
                            color: Colors.black87,
                            onSelected: (value) {
                              speed = value;
                              player.setPlaybackSpeed(value);
                              setState(() {});
                            },
                            itemBuilder: (_) => <double>[1, 1.25, 1.5].map(
                              (value) => PopupMenuItem<double>(
                                value: value,
                                child: Text('${value}x', style: const TextStyle(color: Colors.white)),
                              ),
                            ).toList(),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text('${speed}x', style: const TextStyle(color: Colors.white)),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ],
              )
            : AspectRatio(aspectRatio:ratio,child:Stack(alignment:Alignment.center,children:[
                Positioned.fill(child:video),
                if (_playRequested)
                  const IgnorePointer(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.1,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                      ),
                    ),
                  )
                else if(_showCenterPlay(player.value))
                  Material(color:Colors.black54,shape:const CircleBorder(),child:IconButton(
                    color:Colors.white,iconSize:42,onPressed:_togglePlayback,icon:const Icon(Icons.play_arrow_rounded))),
                Positioned(left:8,right:8,bottom:5,child:VideoProgressIndicator(player,allowScrubbing:true,
                  colors:const VideoProgressColors(playedColor:brand,bufferedColor:Colors.white54,backgroundColor:Colors.white24))),
                Positioned(bottom:35,right:7,child:Material(
                  color:Colors.black.withOpacity(.42),
                  shape:const CircleBorder(),
                  child:IconButton(
                    visualDensity:VisualDensity.compact,
                    constraints:const BoxConstraints.tightFor(width:34,height:34),
                    padding:EdgeInsets.zero,
                    tooltip:tr(muted?'غږ فعالول':'غږ غلی کول'),
                    color:Colors.white,
                    onPressed:(){
                      muted=!muted;unawaited(player.setVolume(muted?0:1));setState((){});
                    },
                    icon:Icon(muted?Icons.volume_off_outlined:Icons.volume_up_outlined,size:17),
                  ),
                )),
                Positioned(top:8,right:8,child:ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable:player,
                  builder:(context,val,_){
                    final total=_effectiveDuration(val);
                    if(total<=Duration.zero) return const SizedBox.shrink();
                    final rem=total-val.position;
                    final show=val.isPlaying&&rem>Duration.zero?rem:total;
                    return DecoratedBox(
                      decoration:const BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.all(Radius.circular(20))),
                      child:Padding(
                        padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
                        child:Text(_videoClock(show),
                          style:const TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.w700)),
                      ),
                    );
                  },
                )),
                if(widget.autoPlayOnWifi&&!VideoAutoplayPolicy.canAutoplay&&!player.value.isPlaying)
                  const Positioned(top:8,left:8,child:DecoratedBox(
                    decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.all(Radius.circular(20))),
                    child:Padding(padding:EdgeInsets.symmetric(horizontal:8,vertical:4),
                      child:Text('په ډاټا کې د پلی تڼۍ ووهئ',style:TextStyle(color:Colors.white,fontSize:11))))),
              ])),
      ),
    );
  }
}

class VideoSwipePlayerPage extends StatefulWidget {
  const VideoSwipePlayerPage({
    super.key,
    required this.api,
    required this.posts,
    required this.startIndex,
    required this.me,
    required this.onLogin,
    required this.onProfile,
  });
  final RasanayApi api;
  final List<Map<String, dynamic>> posts;
  final int startIndex;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;

  @override
  State<VideoSwipePlayerPage> createState() => _VideoSwipePlayerPageState();
}

class _VideoSwipePlayerPageState extends State<VideoSwipePlayerPage> {
  late final PageController pages;
  late List<Map<String, dynamic>> items;
  final Set<String> followedAuthors = <String>{};
  final Map<int, VideoPlayerController> _players = <int, VideoPlayerController>{};
  VideoPlayerController? _activePlayer;
  int index = 0;
  bool busy = false;
  bool followBusy = false;
  bool muted = false;
  bool landscape = false;
  bool autoAdvance = true;
  bool _holdingFor2x = false;
  bool _holdSpeedLocked = false;
  double speed = 1;
  VideoPlayerController? _autoAdvancePlayer;
  int _lastAutoAdvanceIndex = -1;

  @override
  void initState() {
    super.initState();
    items = widget.posts.map((post) => Map<String, dynamic>.from(post)).toList();
    index = widget.startIndex.clamp(0, items.length - 1).toInt();
    pages = PageController(initialPage: index);
  }

  Map<String, dynamic> get currentPost => items[index];
  Map<String, dynamic> get currentUser => obj(currentPost['user']);

  String _clock(Duration value) {
    final seconds = value.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  void _bindAutoAdvancePlayer(VideoPlayerController? player) {
    if (_autoAdvancePlayer == player) return;
    _autoAdvancePlayer?.removeListener(_handleAutoAdvance);
    _autoAdvancePlayer = player;
    _autoAdvancePlayer?.addListener(_handleAutoAdvance);
  }

  void _handleAutoAdvance() {
    final player = _autoAdvancePlayer;
    if (!autoAdvance || player == null || !player.value.isInitialized ||
        _lastAutoAdvanceIndex == index) return;
    final value = player.value;
    if (value.duration > Duration.zero &&
        value.position >= value.duration &&
        !value.isPlaying) {
      _lastAutoAdvanceIndex = index;
      if (index + 1 < items.length && pages.hasClients) {
        unawaited(pages.nextPage(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        ));
      }
    }
  }

  void _playerChanged(int pageIndex, VideoPlayerController? player) {
    if (player == null) {
      _players.remove(pageIndex);
    } else {
      _players[pageIndex] = player;
    }
    if (mounted && pageIndex == index) {
      _bindAutoAdvancePlayer(player);
      setState(() {
        _activePlayer = player;
        muted = false;
        speed = 1;
      });
    }
  }

  void _toggleMute() {
    final player = _activePlayer;
    if (player == null) return;
    muted = !muted;
    unawaited(player.setVolume(muted ? 0 : 1));
    setState(() {});
  }

  void _toggleVideoPlayback() {
    final player = _activePlayer;
    if (player == null || !player.value.isInitialized) return;
    if (player.value.isPlaying) {
      unawaited(player.pause());
    } else {
      unawaited(player.play());
    }
  }

  Future<void> react(String kind) async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    if (items.isEmpty) return;
    final postId = txt(currentPost['id']);
    final at = index;
    final before = Map<String, dynamic>.from(items[at]);
    final wasBookmarked = yes(before['bm']);
    final wasReposted = yes(before['rted']);
    setState(() {
      if (kind == 'like') {
        items[at]['liked'] = !yes(items[at]['liked']);
        items[at]['likes'] = numOf(items[at]['likes']) + (yes(items[at]['liked']) ? 1 : -1);
      } else if (kind == 'rt') {
        items[at]['rted'] = !yes(items[at]['rted']);
        items[at]['rts'] = numOf(items[at]['rts']) + (yes(items[at]['rted']) ? 1 : -1);
      } else {
        items[at]['bm'] = !yes(items[at]['bm']);
      }
    });
    try {
      final value = await widget.api.react(postId, kind);
      if (mounted && at < items.length && txt(items[at]['id']) == postId) {
        setState(() => items[at] = value);
      }
      if (mounted && kind == 'bm') {
        _showBookmarkToast(context, widget.api, postId, !wasBookmarked);
      } else if (mounted && kind == 'rt') {
        showAppSnackBar(
          context,
          AppLanguage.current == 'en'
              ? (wasReposted ? 'Repost removed' : 'Reposted')
              : (wasReposted ? 'بیاپوسټ بېرته واخیستل شو' : 'پوسټ بیا خپور شو'),
        );
      }
    } catch (e) {
      if (mounted && at < items.length && txt(items[at]['id']) == postId) {
        setState(() => items[at] = before);
        showAppSnackBar(context, '$e');
      }
    }
  }

  Future<void> followCurrent() async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    final authorId = txt(currentUser['id']);
    if (authorId.isEmpty || authorId == txt(widget.me?['id']) || followBusy) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      followBusy = true;
      followedAuthors.add(authorId);
    });
    try {
      final result = await widget.api.follow(authorId);
      if (!mounted) return;
      if (txt(obj(result)['status']) == 'requested') {
        showAppSnackBar(context, 'د تعقیب غوښتنه واستول شوه.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => followedAuthors.remove(authorId));
        showAppSnackBar(context, '$e');
      }
    } finally {
      if (mounted) setState(() => followBusy = false);
    }
  }

  Future<void> comment() async {
    if (items.isEmpty) return;
    final item = currentPost;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PostDetailPage(
      api: widget.api,
      postId: txt(item['id']),
      me: widget.me,
      onLogin: widget.onLogin,
      onProfile: widget.onProfile,
    )));
  }

  Future<void> share() async {
    if (items.isEmpty) return;
    final item = currentPost;
    await Share.share(nawaPostShareUrl(item['id']), subject: 'نوا');
  }

  String get _currentVideoUrl =>
      widget.api.videoUrl(txt(currentPost['video'], txt(currentPost['video_path'])));

  Future<void> _setVideoSpeed(double value) async {
    speed = value;
    final player = _activePlayer;
    if (player != null && player.value.isInitialized) {
      await player.setPlaybackSpeed(value);
    }
    if (mounted) setState(() {});
  }

  Future<void> _startHoldSpeed() async {
    if (_holdingFor2x) return;
    _holdingFor2x = true;
    _holdSpeedLocked = false;
    await _setVideoSpeed(2);
  }

  void _moveHoldSpeed(LongPressMoveUpdateDetails details) {
    if (_holdingFor2x && details.localOffsetFromOrigin.dy > 28) {
      _holdSpeedLocked = true;
    }
  }

  Future<void> _endHoldSpeed() async {
    if (!_holdingFor2x) return;
    _holdingFor2x = false;
    if (!_holdSpeedLocked) {
      await _setVideoSpeed(1);
    } else if (mounted) {
      showAppSnackBar(context, 'د ۲x سرعت قفل شو؛ د سرعت له مېنو عادي یې کړئ.');
    }
  }

  Future<void> _toggleVideoOrientation() async {
    landscape = !landscape;
    await SystemChrome.setPreferredOrientations(
      landscape
          ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : const [DeviceOrientation.portraitUp],
    );
    if (mounted) setState(() {});
  }

  String _videoQuality = 'auto';

  Future<void> _showVideoOptions() async {
    const speeds = <double>[0.5, 1, 1.25, 1.5, 2];
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF16181C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) {
          final resText = _activePlayer != null && _activePlayer!.value.isInitialized
              ? '${_activePlayer!.value.size.height.toInt()}p'
              : '720p';
          final qualityLabel = _videoQuality == 'auto'
              ? 'خودکار ($resText)'
              : _videoQuality;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16, 4, 16, 18 + MediaQuery.viewInsetsOf(sheetContext).bottom),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF25282D),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: speeds.map((value) {
                      final selected = speed == value;
                      final label = value == 1 ? '1x' : '${value}x';
                      return Expanded(
                        child: GestureDetector(
                          onTap: () {
                            updateSheet(() => speed = value);
                            unawaited(_setVideoSpeed(value));
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: selected ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              label,
                              style: TextStyle(
                                color: selected ? Colors.black : Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  textColor: Colors.white,
                  iconColor: Colors.white,
                  leading: const Icon(Icons.tune_rounded),
                  title: Text(tr('کیفیت')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(qualityLabel, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                    ],
                  ),
                  onTap: () {
                    const opts = ['auto', '720p', '360p'];
                    final next = opts[(opts.indexOf(_videoQuality) + 1) % opts.length];
                    updateSheet(() => _videoQuality = next);
                    if (mounted) setState(() => _videoQuality = next);
                  },
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  textColor: Colors.white,
                  iconColor: Colors.white,
                  leading: const Icon(Icons.play_circle_outline_rounded),
                  title: Text(tr('په خپله بلې ویډیو ته تګ')),
                  trailing: Switch.adaptive(
                    activeColor: brand,
                    value: autoAdvance,
                    onChanged: (value) {
                      updateSheet(() => autoAdvance = value);
                      if (mounted) setState(() => autoAdvance = value);
                    },
                  ),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  textColor: Colors.white,
                  iconColor: Colors.white,
                  leading: const Icon(Icons.article_outlined),
                  title: Text(tr('پوسټ ته تګ')),
                  onTap: () => Navigator.pop(sheetContext, 'post'),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  textColor: Colors.white,
                  iconColor: Colors.white,
                  leading: const Icon(Icons.add_rounded),
                  title: Text(tr('آفلاین ته اضافه کول')),
                  onTap: () => Navigator.pop(sheetContext, 'download'),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  textColor: Colors.white,
                  iconColor: Colors.white,
                  leading: const Icon(Icons.sentiment_dissatisfied_outlined),
                  title: Text(tr('زما خوښ نه شو')),
                  onTap: () => Navigator.pop(sheetContext, 'not_interested'),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  textColor: Colors.white,
                  iconColor: Colors.white,
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(tr('راپور ورکول')),
                  onTap: () => Navigator.pop(sheetContext, 'report'),
                ),
              ]),
            ),
          );
        },
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: _currentVideoUrl));
      if (mounted) showAppSnackBar(context, 'د ویډیو پیوند کاپي شو.');
    } else if (action == 'share') {
      await Share.share(nawaPostShareUrl(currentPost['id']), subject: 'نوا — ویډیو');
    } else if (action == 'download') {
      await _downloadShareVideo();
    } else if (action == 'post') {
      await comment();
    } else if (action == 'not_interested') {
      showAppSnackBar(context, 'دا ویډیو به ستاسې په وړاندیزونو کې کمه ښودل شي.');
      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
    } else if (action == 'report') {
      try {
        await widget.api.report('post', txt(currentPost['id']), 'other', 'د ویډیو راپور');
        if (mounted) showAppSnackBar(context, 'د ویډیو راپور ولېږل شو.');
      } catch (e) {
        if (mounted) showAppSnackBar(context, '$e');
      }
    }
  }

  Future<void> _downloadShareVideo() async {
    final myTier = txt(widget.me?['verified_tier'], 'none').toLowerCase();
    if (myTier != 'gold' && myTier != 'gray') {
      if (mounted) showAppSnackBar(context, 'د ویډیو ډاونلوډ یوازې د طلايي او خړ بلوټیک لرونکو لپاره دی.');
      return;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    File? temporaryFile;
    try {
      final request = await client.getUrl(Uri.parse(_currentVideoUrl))
          .timeout(const Duration(seconds: 20));
      final headers = await widget.api.videoHeaders(_currentVideoUrl);
      headers.forEach((key, value) => request.headers.set(key, value));
      final response = await request.close()
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('ویډیو ډاونلوډ نه شوه؛ د سرور ځواب ناسم دی.');
      }

      // Preserve the actual MP4/MOV format when saving to Android MediaStore.
      final videoPath = Uri.parse(_currentVideoUrl).path.toLowerCase();
      final extension = videoPath.endsWith('.mov') ? 'mov' : 'mp4';
      final mimeType = extension == 'mov' ? 'video/quicktime' : 'video/mp4';
      temporaryFile = File(
        '${Directory.systemTemp.path}/afghan-rasanay-video-${DateTime.now().microsecondsSinceEpoch}.$extension',
      );
      await _streamMediaResponseToFile(response, temporaryFile);
      await GalleryMediaSaver.saveFile(
        temporaryFile,
        displayName: 'afghan-rasanay-video-${DateTime.now().millisecondsSinceEpoch}.$extension',
        mimeType: mimeType,
      );
      if (mounted) showAppSnackBar(context, 'ګالري ته خوندي شو.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      client.close(force: true);
      final temp = temporaryFile;
      if (temp != null) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {}
      }
    }
  }

  Widget _videoAction({
    required IconData icon,
    required String label,
    required dynamic count,
    required VoidCallback onTap,
    Color color = Colors.white,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(height: 2),
              Text(
                count == null ? label : shortCount(count),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Stack(children: [
        PageView.builder(
          controller: pages,
          scrollDirection: Axis.vertical,
          allowImplicitScrolling: true,
          itemCount: items.length,
          onPageChanged: (value) {
            final prevPlayer = _players[index];
            if (prevPlayer != null && prevPlayer.value.isPlaying) {
              unawaited(prevPlayer.pause());
            }
            setState(() {
              index = value;
              _activePlayer = _players[value];
              muted = false;
              _holdingFor2x = false;
              _holdSpeedLocked = false;
              speed = 1;
              followBusy = false;
            });
            _bindAutoAdvancePlayer(_players[value]);
            final player = _players[value];
            if (player != null) {
              unawaited(player.setVolume(1.0));
              unawaited(player.setPlaybackSpeed(1));
              if (player.value.isInitialized && !player.value.isPlaying) {
                unawaited(player.play());
              }
            }
          },
          itemBuilder: (context, pageIndex) {
            final post = items[pageIndex];
            final path = txt(post['video'], txt(post['video_path']));
            return Center(
              child: GestureDetector(
                onLongPressStart: (_) => unawaited(_startHoldSpeed()),
                onLongPressMoveUpdate: _moveHoldSpeed,
                onLongPressEnd: (_) => unawaited(_endHoldSpeed()),
                onLongPressCancel: () => unawaited(_endHoldSpeed()),
                child: VideoPostPlayer(
                  key: ValueKey('full-video-${txt(post['id'])}'),
                  api: widget.api,
                  url: widget.api.videoUrl(path),
                  posterUrl: videoPosterSource(post),
                  postId: txt(post['id']),
                  durationSeconds: numOf(post['video_duration'] ?? post['duration']),
                  autoStart: pageIndex == index,
                  preload: pageIndex == index + 1,
                  fullScreen: true,
                  showFullScreenControls: false,
                  onControllerChanged: (player) => _playerChanged(pageIndex, player),
                ),
              ),
            );
          },
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(.12),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(.88),
                  ],
                  stops: const [0, .28, .58, 1],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 5,
          start: 6,
          child: Material(
            color: Colors.black.withOpacity(.55),
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: tr('بېرته'),
              color: Colors.white,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
        ),
        if (_holdingFor2x)
          Positioned(
            top: 54,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(.72),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Text('2x · د قفل کولو لپاره لاندې کش کړئ', style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12,
                )),
              ),
            ),
          ),
        PositionedDirectional(
          top: 5,
          end: 6,
          child: Material(
            color: Colors.black.withOpacity(.55),
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: tr('د ویډیو نور انتخابونه'),
              color: Colors.white,
              onPressed: _showVideoOptions,
              icon: const Icon(Icons.more_vert_rounded),
            ),
          ),
        ),
        if (items.isNotEmpty)
          Positioned(
            left: 14,
            right: 14,
            bottom: 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  GestureDetector(
                    onTap: () => widget.onProfile(txt(currentUser['h'])),
                    child: _Avatar(api: widget.api, user: currentUser, size: 40),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => widget.onProfile(txt(currentUser['h'])),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          VerifiedName.fromUser(
                            currentUser,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '@${txt(currentUser['h'])}',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (txt(currentUser['id']) != txt(widget.me?['id']))
                    OutlinedButton(
                      onPressed: followBusy ||
                              followedAuthors.contains(txt(currentUser['id']))
                          ? null
                          : followCurrent,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white70),
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        followBusy
                            ? '...'
                            : followedAuthors.contains(txt(currentUser['id']))
                                ? 'غوښتنه شوې'
                                : 'تعقیب',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                    ),
                ]),
                if (txt(currentPost['text']).trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text(
                      txt(currentPost['text']),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, height: 1.4, fontSize: 13),
                    ),
                  ),
                const SizedBox(height: 7),
                Row(children: [
                  _videoAction(
                    icon: Icons.mode_comment_outlined,
                    label: 'تبصره',
                    count: currentPost['cm'],
                    onTap: comment,
                  ),
                  _videoAction(
                    icon: Icons.repeat,
                    label: 'بیا خپرول',
                    count: currentPost['rts'],
                    onTap: () => react('rt'),
                  ),
                  _videoAction(
                    icon: Icons.bar_chart_rounded,
                    label: 'لیدنې',
                    count: currentPost['views'],
                    onTap: comment,
                  ),
                  _videoAction(
                    icon: yes(currentPost['liked']) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    label: 'خوښول',
                    count: currentPost['likes'],
                    color: yes(currentPost['liked']) ? const Color(0xFFF91880) : Colors.white,
                    onTap: () => react('like'),
                  ),
                  _videoAction(
                    icon: yes(currentPost['bm']) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    label: 'خوندي',
                    count: null,
                    color: yes(currentPost['bm']) ? brand : Colors.white,
                    onTap: () => react('bm'),
                  ),
                  _videoAction(
                    icon: Icons.share_rounded,
                    label: 'شریکول',
                    count: null,
                    onTap: share,
                  ),
                ]),
                if (_activePlayer != null)
                  AnimatedBuilder(
                    animation: _activePlayer!,
                    builder: (context, _) {
                      final player = _activePlayer!;
                      if (!player.value.isInitialized) return const SizedBox.shrink();
                      final fallbackSecs = numOf(currentPost['video_duration'] ?? currentPost['duration']);
                      final totalDur = player.value.duration > Duration.zero
                          ? player.value.duration
                          : (fallbackSecs > 0 ? Duration(seconds: fallbackSecs) : Duration.zero);
                      final safeProgress = totalDur > Duration.zero
                          ? (player.value.position.inMilliseconds / totalDur.inMilliseconds).clamp(0.0, 1.0)
                          : 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(.58),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (player.value.duration > Duration.zero)
                                VideoProgressIndicator(
                                  player,
                                  allowScrubbing: true,
                                  padding: const EdgeInsets.symmetric(vertical: 5),
                                  colors: const VideoProgressColors(
                                    playedColor: brand,
                                    bufferedColor: Colors.white54,
                                    backgroundColor: Colors.white24,
                                  ),
                                )
                              else
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 5),
                                  child: LinearProgressIndicator(
                                    value: safeProgress,
                                    color: brand,
                                    backgroundColor: Colors.white24,
                                    minHeight: 3,
                                  ),
                                ),
                              Row(children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                  padding: EdgeInsets.zero,
                                  color: Colors.white,
                                  onPressed: _toggleVideoPlayback,
                                  icon: Icon(player.value.isPlaying ? Icons.pause : Icons.play_arrow),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                  padding: EdgeInsets.zero,
                                  color: Colors.white,
                                  onPressed: _toggleMute,
                                  icon: Icon(muted ? Icons.volume_off_outlined : Icons.volume_up_outlined),
                                ),
                                Text(
                                  totalDur > Duration.zero
                                      ? '${_clock(player.value.position)} / ${_clock(totalDur)}'
                                      : _clock(player.value.position),
                                  style: const TextStyle(color: Colors.white, fontSize: 10),
                                ),
                                const Spacer(),
                                PopupMenuButton<double>(
                                  initialValue: speed,
                                  tooltip: tr('د ویډیو سرعت'),
                                  color: Colors.black87,
                                  onSelected: (value) {
                                    speed = value;
                                    unawaited(player.setPlaybackSpeed(value));
                                    setState(() {});
                                  },
                                  itemBuilder: (_) => <double>[0.5, 1, 1.25, 1.5, 2].map(
                                    (value) => PopupMenuItem<double>(
                                      value: value,
                                      child: Text('${value}x', style: const TextStyle(color: Colors.white)),
                                    ),
                                  ).toList(),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                                    child: Text('${speed}x', style: const TextStyle(color: Colors.white)),
                                  ),
                                ),
                                IconButton(
                                  tooltip: landscape ? tr('عمودي بڼه') : tr('افقي بڼه'),
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                  padding: EdgeInsets.zero,
                                  color: Colors.white,
                                  onPressed: _toggleVideoOrientation,
                                  icon: Icon(landscape
                                      ? Icons.stay_current_portrait_rounded
                                      : Icons.screen_rotation_rounded),
                                ),
                              ]),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        if (busy)
          const Positioned(
            top: 10,
            right: 12,
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
          ),
      ]),
    ),
  );

  @override
  void dispose() {
    _autoAdvancePlayer?.removeListener(_handleAutoAdvance);
    pages.dispose();
    unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
    super.dispose();
  }
}

Color _xTimelineBackground(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);

Color _xTimelineDivider(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF2F3336)
        : const Color(0xFFEFF3F4);

class FeedPage extends StatefulWidget {
  const FeedPage({
    super.key, required this.api, required this.me, required this.onLogin,
    required this.onProfile, required this.onOpenPost,
    required this.onOpenDrawer, required this.onOpenSearch,
  });
  final RasanayApi api;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;
  final ValueChanged<String> onOpenPost;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenSearch;
  @override
  FeedPageState createState() => FeedPageState();
}

class FeedPageState extends State<FeedPage> with WidgetsBindingObserver, TickerProviderStateMixin {
  final ScrollController scroll = ScrollController();
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> followedLiveSessions = [];
  String? cursor;
  bool more = false, loading = true, loadingMore = false, followingTab = false;
  bool refreshing = false;
  int since = 0, newCount = 0;
  List<Map<String, dynamic>> newAuthors = [];
  Timer? poll;
  Timer? liveSpacePoll;
  late final AnimationController _refreshSpin;
  String? error;
  bool _offline = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _offlineRetryTimer;
  String get tab => followingTab ? 'fl' : 'fy';

  List<Map<String, dynamic>> get visibleItems => items
      .where((post) => !MutedWordsStore.mutesPost(post))
      .toList();

  void _mutedWordsChanged() {
    if (mounted) setState(() {});
  }

  String get _feedCacheKey => 'feed_cache_${txt(widget.me?['id'], 'guest')}_$tab';

  Future<void> _restoreCachedFeed() async {
    if (!mounted || items.isNotEmpty) return;
    try {
      final userId = txt(widget.me?['id'], txt(widget.me?['uid'], 'guest'));
      final durable = await OfflineCacheStore.loadFeed(userId, tab);
      var cached = (durable ?? const <dynamic>[])
          .map(obj).where((post) => post.isNotEmpty).toList();
      if (cached.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_feedCacheKey);
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is List) cached = decoded.map(obj).where((post) => post.isNotEmpty).toList();
        }
      }
      if (cached.isEmpty || !mounted || items.isNotEmpty) return;
      setState(() { items = cached; loading = false; error = null; });
    } catch (_) {}
  }

  Future<void> _saveCachedFeed(List<Map<String, dynamic>> values) async {
    try {
      final userId = txt(widget.me?['id'], txt(widget.me?['uid'], 'guest'));
      final snapshot = values.take(25).toList();
      await OfflineCacheStore.saveFeed(userId, tab, snapshot);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_feedCacheKey, jsonEncode(snapshot));
    } catch (_) {}
  }

  void _setOffline(bool value) {
    if (!mounted) return;
    if (value) {
      if (!_offline || loading || refreshing) {
        setState(() {
          _offline = true;
          loading = false;
          refreshing = false;
        });
        _refreshSpin.stop();
      }
      _offlineRetryTimer ??= Timer.periodic(const Duration(seconds: 35), (_) {
        if (!mounted || !_offline || loading || refreshing || loadingMore) return;
        unawaited(load(refresh: true));
      });
    } else {
      if (_offline) setState(() => _offline = false);
      _offlineRetryTimer?.cancel();
      _offlineRetryTimer = null;
    }
  }

  bool _isNetworkFailure(Object value) {
    if (value is SocketException || value is TimeoutException) return true;
    if (value is DioException) return value.response == null;
    return RegExp(r'(socket|network|connection|timeout|host lookup|internet|unreachable)', caseSensitive: false).hasMatch(value.toString());
  }

  Future<void> _initializeConnectivity() async {
    try {
      final current = await Connectivity().checkConnectivity();
      _handleConnectivityChange(current);
      _connectivitySub ??= Connectivity().onConnectivityChanged.listen(
        _handleConnectivityChange,
        onError: (_) => _setOffline(true),
      );
    } catch (_) {
      _setOffline(true);
    }
  }

  void _handleConnectivityChange(List<ConnectivityResult> results) {
    final online = results.any((value) => value != ConnectivityResult.none);
    if (!online) {
      _setOffline(true);
    } else if (_offline) {
      _setOffline(false);
      unawaited(load(refresh: true));
    }
  }

  List<String> _onboardingTopics = [];

  Future<List<String>> _loadSavedTopics() async {
    final uid = txt(widget.me?['id'], txt(widget.me?['uid']));
    if (uid.isEmpty) return [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final ts = prefs.getInt('nawa_topics_ts_' + uid) ?? 0;
      if (ts > 0 && DateTime.now().millisecondsSinceEpoch - ts > 14 * 86400000) {
        return [];
      }
      return prefs.getStringList('nawa_topics_' + uid) ?? [];
    } catch (_) {
      return [];
    }
  }

  Future<void> _maybeShowInterestOnboarding() async {
    final uid = txt(widget.me?['id'], txt(widget.me?['uid']));
    if (uid.isEmpty || !mounted || yes(widget.me?['restricted'])) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('nawa_onboarded_' + uid) == true) return;
      await prefs.setBool('nawa_onboarded_' + uid, true);
      if (!mounted) return;
      final topicOptions = <Map<String, String>>[
        {'id': 'news', 'label': 'خبرونه', 'kw': 'خبرونه,خبر,تازه,افغانستان,news'},
        {'id': 'sports', 'label': 'سپورټ', 'kw': 'سپورټ,کرکټ,فوټبال,cricket,sport'},
        {'id': 'tech', 'label': 'ټکنالوژي', 'kw': 'ټکنالوژي,سافټویر,موبایل,tech,ai'},
        {'id': 'literature', 'label': 'ادب او کلتور', 'kw': 'شعر,ادب,تاریخ,کتاب,پښتو'},
        {'id': 'business', 'label': 'سوداګري', 'kw': 'اقتصاد,سوداګري,بازار,تجارت,business'},
        {'id': 'science', 'label': 'دین او علم', 'kw': 'دین,اسلام,علم,پوهنتون,زده‌کړه'},
      ];
      final picked = <String>{'news'};
      final langs = <String>{'ps', 'fa', 'en'};
      final saved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: _xTimelineBackground(context),
        builder: (sheetCtx) => StatefulBuilder(
          builder: (sheetCtx, setSheet) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ستاسې د خوښې موضوعګانې', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('تر ۵ پورې موضوعګانې او ژبې وټاکئ ترڅو ستاسې فېډ هماغه ډول برابر شي.', style: Theme.of(sheetCtx).textTheme.bodySmall),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final opt in topicOptions)
                        FilterChip(
                          label: Text(opt['label']!),
                          selected: picked.contains(opt['id']),
                          onSelected: (v) => setSheet(() {
                            if (v && picked.length < 5) {
                              picked.add(opt['id']!);
                            } else if (!v && picked.length > 1) {
                              picked.remove(opt['id']!);
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('د محتوا ژبې', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final l in const {'ps': 'پښتو', 'fa': 'دري', 'en': 'English', 'ar': 'العربية', 'ur': 'اردو'}.entries)
                        FilterChip(
                          label: Text(l.value),
                          selected: langs.contains(l.key),
                          onSelected: (v) => setSheet(() {
                            if (v) {
                              langs.add(l.key);
                            } else if (langs.length > 1) {
                              langs.remove(l.key);
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetCtx, false),
                          child: const Text('تېرېدل'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(sheetCtx, true),
                          child: const Text('پیل کول'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (saved == true) {
        final kws = <String>[];
        for (final opt in topicOptions) {
          if (picked.contains(opt['id'])) {
            kws.addAll(opt['kw']!.split(','));
          }
        }
        await prefs.setStringList('nawa_topics_' + uid, kws);
        await prefs.setInt('nawa_topics_ts_' + uid, DateTime.now().millisecondsSinceEpoch);
        _onboardingTopics = kws;
        try {
          final cur = await widget.api.settings();
          final next = Map<String, dynamic>.from(cur)..['content_languages'] = langs.toList();
          await widget.api.saveSettings(next);
        } catch (_) {}
        if (mounted) unawaited(load(refresh: true));
      }
    } catch (_) {}
  }

  Future<void> _loadAccountFeed() async {
    final topicsFuture = _loadSavedTopics();
    unawaited(MutedWordsStore.loadFor(widget.api));
    unawaited(load(refresh: true));
    _onboardingTopics = await topicsFuture;
    if (mounted) unawaited(_maybeShowInterestOnboarding());
  }

  @override
  void initState() {
    super.initState();
    _refreshSpin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    WidgetsBinding.instance.addObserver(this);
    scroll.addListener(_scrollListen);
    MutedWordsStore.words.addListener(_mutedWordsChanged);
    final bootstrapUserId = txt(widget.me?['id'], txt(widget.me?['uid'], 'guest'));
    final bootstrapFeed = widget.api.swr['bootstrap_feed_${bootstrapUserId}_fy'];
    if (bootstrapFeed is List) {
      items = bootstrapFeed.map(obj).where((post) => post.isNotEmpty).toList();
      loading = items.isEmpty;
    }
    unawaited(_restoreCachedFeed());
    unawaited(_loadAccountFeed());
    unawaited(_initializeConnectivity());
    unawaited(loadFollowedLiveSessions());
    _startLiveSpacePolling();
  }

  void _startLiveSpacePolling() {
    liveSpacePoll?.cancel();
    if (widget.me == null || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    liveSpacePoll = Timer.periodic(const Duration(seconds: 25), (_) {
      if (mounted && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(loadFollowedLiveSessions());
      }
    });
  }

  void _scrollListen() {
    if (!scroll.hasClients || !scroll.position.hasContentDimensions) return;
    if (scroll.position.pixels > scroll.position.maxScrollExtent - 450) loadMore();
  }

  Future<void> reload() => load(refresh: true);

  bool get isAtTop => !scroll.hasClients || scroll.offset <= 2.0;

  Future<void> scrollToTop() async {
    if (!mounted || !scroll.hasClients) return;
    try {
      await scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } catch (_) {}
  }

  Future<void> loadFollowedLiveSessions() async {
    final userId = txt(widget.me?['id'], txt(widget.me?['uid']));
    if (widget.me == null || userId.isEmpty) {
      if (mounted && followedLiveSessions.isNotEmpty) {
        setState(() => followedLiveSessions = []);
      }
      return;
    }
    try {
      final results = await Future.wait<List<dynamic>>([
        widget.api.liveSessions(),
        widget.api.followList(userId, 'following'),
      ]);
      final following = <String, Map<String, dynamic>>{
        for (final value in results[1].map(obj)) txt(value['id']): value,
      };
      final liveSessions = results[0].map(obj).toList();
      final participantCandidates = liveSessions.where((session) =>
        !following.containsKey(txt(session['host_user_id']))
      ).toList();
      final participantDetails = <String, Map<String, dynamic>>{};

      // The liveSessions list intentionally stays light-weight; fetch participant rows
      // only for rooms whose host is not followed, in small concurrent batches.
      for (var offset = 0; offset < participantCandidates.length; offset += 5) {
        final batch = participantCandidates.skip(offset).take(5).toList();
        final details = await Future.wait<Map<String, dynamic>>(
          batch.map((session) async {
            try {
              return await widget.api.liveSessionDetail(txt(session['id']));
            } catch (_) {
              return <String, dynamic>{};
            }
          }),
        );
        for (var index = 0; index < batch.length; index++) {
          participantDetails[txt(batch[index]['id'])] = details[index];
        }
        if (!mounted) return;
      }

      final next = liveSessions.where((session) {
        if (following.containsKey(txt(session['host_user_id']))) return true;
        final detail = participantDetails[txt(session['id'])] ?? const <String, dynamic>{};
        if (txt(detail['status']) != 'live' || detail['ended'] != null) return false;
        final activeMembers = RasanayApi.list(detail['members'] ?? detail['participants']);
        return activeMembers.any((member) =>
          following.containsKey(txt(obj(member)['id']))
        );
      }).map((session) {
        final hostId = txt(session['host_user_id']);
        final host = following[hostId] ?? obj(session['host']);
        final detail = participantDetails[txt(session['id'])];
        return <String, dynamic>{
          ...session,
          if (detail != null && detail.isNotEmpty) ...detail,
          'host_avatar': txt(session['host_avatar'], txt(host['avatar'])),
          'host_name': txt(session['host_name'], txt(host['n'], txt(host['name']))),
          'host_handle': txt(session['host_handle'], txt(host['h'], txt(host['handle']))),
        };
      }).toList();
      if (mounted) setState(() => followedLiveSessions = next);
    } catch (_) {
      // Never keep a stale LIVE marker when the server cannot confirm an active room.
      if (mounted && followedLiveSessions.isNotEmpty) setState(() => followedLiveSessions = []);
    }
  }

  Future<void> _openFollowedLiveSession(Map<String, dynamic> session) async {
    final sessionId = txt(session['id']);
    try {
      if (txt(session['type']) == 'audio') {
        final options = await showSpacePreJoin(context, api: widget.api, session: session);
        if (options == null || !mounted) return;
        await widget.api.joinLiveSession(sessionId, anonymous: yes(options['anonymous']));
      } else if (!yes(session['joined'])) {
        await widget.api.joinLiveSession(sessionId);
      }
      if (!mounted) return;
      await Navigator.push(context, _spacePageRoute<void>(
        LiveSessionPage(api: widget.api, sessionId: sessionId, me: widget.me!),
      ));
      await loadFollowedLiveSessions();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Widget _followedLiveBanner() {
    if (followedLiveSessions.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 72,
      child: ListView.separated(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 10, 7),
        scrollDirection: Axis.horizontal,
        itemCount: followedLiveSessions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final session = followedLiveSessions[index];
          final avatar = txt(session['host_avatar']);
          return SizedBox(
            width: MediaQuery.sizeOf(context).width * .84,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(28),
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: () => _openFollowedLiveSession(session),
                child: Ink(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF6C3CE9), Color(0xFF925CF4)],
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                    ),
                    borderRadius: BorderRadius.all(Radius.circular(28)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 23,
                          backgroundColor: Colors.white24,
                          backgroundImage: avatar.isEmpty
                              ? null
                              : diskCachedImageProvider(widget.api.imageUrl(avatar)),
                          child: avatar.isEmpty
                              ? const Icon(Icons.person_outline, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                txt(session['host_name'], txt(session['host_handle'])),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                txt(session['title']),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFF4545),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                tr('ژوندۍ'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> load({bool refresh = false}) async {
    if (loadingMore) return;
    if (!mounted) return;
    if (refresh) {
      cursor = null;
      since = 0;
      newCount = 0;
      newAuthors = [];
    }
    setState(() {
      loading = items.isEmpty && !_offline;
      refreshing = refresh && items.isNotEmpty && !_offline;
      if (refreshing) _refreshSpin.repeat();
      error = null;
    });
    try {
      final data = await widget.api.feed(
        tab: tab,
        cursor: refresh ? null : cursor,
        topics: tab == 'fy' ? _onboardingTopics : null,
      ).timeout(const Duration(seconds: 5));
      final values = RasanayApi.list(data['items']).map(obj).toList();
      if (!mounted) return;
      setState(() {
        if (refresh || cursor == null) items = values;
        else items.addAll(values);
        cursor = data['next_cursor']?.toString();
        more = yes(data['has_more']);
        loading = false;
        refreshing = false;
        error = null;
        _refreshSpin.stop();
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final maxItemStamp = values.fold<int>(refresh ? 0 : since, (m, p) {
          final stamp = numOf(p['activity_at'] ?? p['t']);
          return m > stamp ? m : stamp;
        });
        since = (refresh || since == 0) ? (maxItemStamp > nowMs ? maxItemStamp : nowMs) : maxItemStamp;
      });
      if (refresh || cursor == null || items.length <= values.length) {
        unawaited(_saveCachedFeed(items));
      }
      _setOffline(false);
      startPolling();
    } catch (e) {
      if (mounted) setState(() {
        loading = false;
        refreshing = false;
        _refreshSpin.stop();
        if (items.isEmpty && !_isNetworkFailure(e)) error = '$e';
      });
      if (_isNetworkFailure(e)) _setOffline(true);
    }
  }

  Future<void> loadMore() async {
    if (!more || loadingMore || cursor == null) return;
    setState(() => loadingMore = true);
    try {
      final data = await widget.api.feed(tab: tab, cursor: cursor, topics: tab == 'fy' ? _onboardingTopics : null);
      final values = RasanayApi.list(data['items']).map(obj).toList();
      if (mounted) setState(() {
        items.addAll(values);
        cursor = data['next_cursor']?.toString();
        more = yes(data['has_more']);
        loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => loadingMore = false);
    }
  }

  void startPolling() {
    poll?.cancel();
    if (widget.me == null || followingTab ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    poll = Timer.periodic(const Duration(seconds: 60), (_) async {
      unawaited(loadFollowedLiveSessions());
      try {
        final result = await widget.api.feedNew(tab: 'fy', since: since);
        if (mounted) {
          final count = numOf(result['count']);
          setState(() {
            newCount = count > 0 ? count : 0;
            newAuthors = RasanayApi.list(result['avatars']).map(obj).toList();
          });
        }
      } catch (_) {}
    });
  }

  Future<void> insertNewPosts() async {
    if (scroll.hasClients) {
      await scroll.animateTo(
        0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic,
      );
    }
    if (!mounted) return;
    await load(refresh: true);
    if (mounted) setState(() { newCount = 0; newAuthors = []; });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_initializeConnectivity());
      startPolling();
      _startLiveSpacePolling();
      unawaited(loadFollowedLiveSessions());
    } else {
      poll?.cancel();
      liveSpacePoll?.cancel();
    }
  }

  @override
  void didUpdateWidget(covariant FeedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api.accountKey != widget.api.accountKey) {
      unawaited(_loadAccountFeed());
    }
    if (txt(oldWidget.me?['id']) != txt(widget.me?['id'])) {
      poll?.cancel();
      items.clear(); cursor = null; since = 0; newCount = 0;
      unawaited(_restoreCachedFeed());
      load(refresh: true);
      unawaited(loadFollowedLiveSessions());
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Positioned.fill(child: ColoredBox(color: _xTimelineBackground(context))),
      RefreshIndicator(
        edgeOffset: MediaQuery.paddingOf(context).top + (widget.me != null ? 84 : 44),
        displacement: 24,
        color: brand,
        backgroundColor: _xTimelineBackground(context),
        onRefresh: () => load(refresh: true),
        child: CustomScrollView(
          primary: false,
          controller: scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const _XBalancedScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          cacheExtent: 1200,
          slivers: [
            SliverAppBar(
              floating: true,
              snap: false,
              pinned: false,
              toolbarHeight: 44,
              collapsedHeight: widget.me != null ? 84 : 44,
              centerTitle: true,
              backgroundColor: Colors.transparent,
              foregroundColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : Colors.black,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              automaticallyImplyLeading: false,
              titleSpacing: 0,
              flexibleSpace: ClipRect(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _xTimelineBackground(context).withOpacity(0.72),
                      border: Border(
                        bottom: BorderSide(
                          color: _xTimelineDivider(context).withOpacity(0.6),
                          width: 0.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              leading: IconButton(
                tooltip: tr('د حساب مېنو پرانیستل'),
                onPressed: widget.onOpenDrawer,
                icon: CircleAvatar(
                  radius: 15,
                  backgroundColor: brand.withOpacity(.16),
                  backgroundImage: txt(widget.me?['avatar']).isNotEmpty
                      ? diskCachedImageProvider(widget.api.imageUrl(txt(widget.me?['avatar'])))
                      : null,
                  child: txt(widget.me?['avatar']).isEmpty
                      ? const Icon(Icons.person_outline, color: brand, size: 17)
                      : null,
                ),
              ),
              title: Semantics(
                label: 'Nawa',
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (refreshing)
                        RotationTransition(
                          turns: _refreshSpin,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: SweepGradient(
                                colors: [
                                  brand.withOpacity(0.0),
                                  brand.withOpacity(0.95),
                                  const Color(0xFF38BDF8),
                                  brand.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (refreshing)
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _xTimelineBackground(context),
                          ),
                        ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset('assets/icon.png', width: 26, height: 26,
                          errorBuilder: (_, __, ___) => const Icon(Icons.public_outlined, color: brand, size: 22)),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                IconButton(tooltip: tr('لټون'), onPressed: widget.onOpenSearch,
                  icon: const Icon(Icons.search_rounded, size: 22)),
                const SizedBox(width: 4),
              ],
              bottom: widget.me == null
                  ? null
                  : PreferredSize(
                      preferredSize: const Size.fromHeight(40),
                      child: Material(
                        color: Colors.transparent,
                        child: Row(children: [
                          Expanded(child: _FeedTab(
                            label: 'ستاسو لپاره', active: !followingTab,
                            onTap: () {
                              if (!followingTab) return;
                              setState(() { followingTab = false; items.clear(); });
                              unawaited(_restoreCachedFeed());
                              load(refresh: true);
                            },
                          )),
                          Expanded(child: _FeedTab(
                            label: 'تعقیب', active: followingTab,
                            onTap: () {
                              if (followingTab) return;
                              setState(() { followingTab = true; items.clear(); });
                              poll?.cancel();
                              unawaited(_restoreCachedFeed());
                              load(refresh: true);
                            },
                          )),
                        ]),
                      ),
                    ),
            ),
            if (_offline)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.72),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    Icon(Icons.cloud_off_outlined, size: 17, color: Theme.of(context).hintColor),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      AppLanguage.current == 'en'
                          ? "You're offline — showing saved posts"
                          : 'انټرنیټ نشته — خوندي پوسټونه ښکاري',
                      style: Theme.of(context).textTheme.bodySmall,
                    )),
                    TextButton(
                      onPressed: () {
                        unawaited(_restoreCachedFeed());
                        unawaited(load(refresh: true));
                      },
                      child: Text(AppLanguage.current == 'en' ? 'Retry' : 'بیا هڅه'),
                    ),
                  ]),
                ),
              ),
            if (yes(widget.me?['_restricted']))
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer.withOpacity(.55),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.error.withOpacity(.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lock_person_outlined,
                              color: Theme.of(context).colorScheme.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              tr('ستاسې حساب لنډمهاله ځنډول شوی دی'),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr('تاسې کولی شئ پوسټونه وګورئ، خو پوسټ کول، خوښول، تبصره او پیغام لېږل محدود دي.'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.tonal(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AppealPage(
                                  api: widget.api,
                                  user: widget.me!,
                                  onExit: () {},
                                  onAccountRestored: (_) => load(refresh: true),
                                ),
                              ),
                            );
                          },
                          child: Text(tr('د بیاکتنې غوښتنه')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (widget.me != null && followedLiveSessions.isNotEmpty)
              SliverToBoxAdapter(child: _followedLiveBanner()),

            if (error != null && !_offline)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 12, 6),
                  child: Row(children: [
                    Expanded(child: Text(tr('پوسټونه تازه نه شول: ') + error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error))),
                    TextButton(onPressed: () => load(refresh: true), child: Text(tr('بیا هڅه'))),
                  ]),
                ),
              ),
            if (visibleItems.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: loading
                    ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
                    : error != null && !_offline
                        ? _ErrorPanel(message: error!, retry: () => load(refresh: true))
                        : items.isNotEmpty
                            ? const _EmptyPanel('د خاموشو کلمو له امله پوسټونه پټ شوي دي.')
                            : _offline
                                ? _EmptyPanel(
                                    AppLanguage.current == 'en'
                                        ? 'No saved posts yet. Connect to load your feed.'
                                        : 'خوندي پوسټونه نشته؛ د فیډ د ترلاسه کولو لپاره انټرنیټ سره وصل شئ.',
                                  )
                                : const _EmptyPanel('لا تر اوسه پوسټ نشته.'),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final post = visibleItems[i];
                    return RepaintBoundary(
                      child: PostCard(
                        key: ValueKey(txt(post['id'])),
                        api: widget.api, post: post, me: widget.me,
                        onLogin: widget.onLogin, onProfile: widget.onProfile,
                        onOpen: () => widget.onOpenPost(txt(post['id'])),
                        onOpenVideo: () {
                          final videos = visibleItems.where((p) => txt(p['video'], txt(p['video_path'])).isNotEmpty).toList();
                          final start = videos.indexWhere((p) => txt(p['id']) == txt(post['id']));
                          if (start >= 0) Navigator.push(context, MaterialPageRoute(
                            builder: (_) => VideoSwipePlayerPage(api: widget.api, posts: videos, startIndex: start,
                              me: widget.me, onLogin: widget.onLogin, onProfile: widget.onProfile),
                          ));
                        },
                        onUpdated: (value) {
                          if (!mounted) return;
                          setState(() {
                            final originalIndex = items.indexWhere(
                              (item) => txt(item['id']) == txt(post['id']),
                            );
                            if (yes(value['_deleted'])) {
                              if (originalIndex >= 0) items.removeAt(originalIndex);
                            } else if (originalIndex >= 0) {
                              items[originalIndex] = value;
                            }
                          });
                        },
                      ),
                    );
                  },
                  childCount: visibleItems.length,
                ),
              ),
            if (more)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(22),
                  child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))),
              ),
          ],
        ),
      ),
      if (newCount > 0)
        Positioned(
          top: MediaQuery.paddingOf(context).top + 105,
          left: 0, right: 0,
          child: Center(
            child: Material(
              color: brand, elevation: 5, borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24), onTap: insertNewPosts,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 15, 7),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 18),
                    if (newAuthors.isNotEmpty) ...[
                      const SizedBox(width: 7),
                      SizedBox(
                        width: (newAuthors.length.clamp(0, 3) * 20.0 + 14.0).toDouble(),
                        height: 28,
                        child: Stack(children: [
                          for (var i = 0; i < newAuthors.length.clamp(0, 3); i++)
                            PositionedDirectional(
                              start: i * 18.0,
                              child: CircleAvatar(
                                radius: 14, backgroundColor: Colors.white,
                                backgroundImage: txt(newAuthors[i]['avatar']).isNotEmpty
                                    ? diskCachedImageProvider(widget.api.imageUrl(txt(newAuthors[i]['avatar'])))
                                    : null,
                                child: txt(newAuthors[i]['avatar']).isEmpty
                                    ? Text(txt(newAuthors[i]['n'], 'ر').substring(0, 1),
                                        style: const TextStyle(color: brand, fontSize: 10, fontWeight: FontWeight.bold))
                                    : null,
                              ),
                            ),
                        ]),
                      ),
                    ],
                    const SizedBox(width: 7),
                    Text('${localizeDigits('$newCount')} ${tr('نوي پوسټونه')}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  @override
  void dispose() {
    _refreshSpin.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySub?.cancel();
    _offlineRetryTimer?.cancel();
    poll?.cancel();
    liveSpacePoll?.cancel();
    scroll.removeListener(_scrollListen);
    MutedWordsStore.words.removeListener(_mutedWordsChanged);
    scroll.dispose();
    super.dispose();
  }
}

class _FeedTabsDelegate extends SliverPersistentHeaderDelegate {
  const _FeedTabsDelegate({required this.child});
  final Widget child;
  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      Material(color: _xTimelineBackground(context), child: child);
  @override
  bool shouldRebuild(covariant _FeedTabsDelegate oldDelegate) => oldDelegate.child != child;
}

class StoriesStrip extends StatefulWidget {
  const StoriesStrip({super.key, required this.api, required this.me, required this.onProfile});
  final RasanayApi api;
  final Map<String, dynamic> me;
  final ValueChanged<String> onProfile;

  @override
  State<StoriesStrip> createState() => _StoriesStripState();
}

class _StoriesStripState extends State<StoriesStrip> {
  List<dynamic> items = [];
  bool loading = true;
  bool uploading = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final values = await widget.api.stories();
      if (mounted) setState(() { items = values; loading = false; });
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> addStory() async {
    if (uploading) return;
    try {
      final source = await chooseImageSource(
        context,
        title: 'د کیسې انځور',
      );
      if (!mounted || source == null) return;
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1440,
        maxHeight: 1440,
      );
      if (!mounted || file == null) return;
      setState(() => uploading = true);
      final data = await compressImage(file);
      if (!mounted) return;
      await widget.api.createStory(data);
      if (!mounted) return;
      await load();
      if (mounted) showAppSnackBar(context, 'ستاسې کیسه خپره شوه.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = items;
    return SizedBox(
      height: 94,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        children: [
          SizedBox(
            width: 72,
            child: InkWell(
              onTap: uploading ? null : addStory,
              borderRadius: BorderRadius.circular(14),
              child: Column(children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    _Avatar(api: widget.api, user: widget.me, size: 54),
                    PositionedDirectional(
                      bottom: -2,
                      end: -2,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(color: brand, shape: BoxShape.circle),
                        child: uploading
                            ? const Padding(padding: EdgeInsets.all(4), child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.white))
                            : const Icon(Icons.add, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('کیسه', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11)),
              ]),
            ),
          ),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: SizedBox(width: 42, child: LinearProgressIndicator(minHeight: 2)),
            )
          else
            ...visible.map((value) {
              final story = obj(value);
              final user = obj(story['user']);
              final url = widget.api.imageUrl(txt(story['image']));
              return SizedBox(
                width: 72,
                child: InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => StoryViewerPage(api: widget.api, story: story),
                  )),
                  onLongPress: () {
                    if (txt(user['id']) == txt(widget.me['id'])) {
                      widget.api.deleteStory(txt(story['id'])).then((_) => load());
                    }
                  },
                  child: Column(children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: brand, width: 2),
                      ),
                      child: CircleAvatar(
                        radius: 25,
                        backgroundImage: url.isNotEmpty ? diskCachedImageProvider(url) : null,
                        backgroundColor: brand.withOpacity(.12),
                        child: url.isEmpty ? const Icon(Icons.image_outlined, color: brand) : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(txt(user['n'], 'کیسه'), maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11)),
                  ]),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class StoryViewerPage extends StatelessWidget {
  const StoryViewerPage({super.key, required this.api, required this.story});
  final RasanayApi api;
  final Map<String, dynamic> story;

  @override
  Widget build(BuildContext context) {
    final user = obj(story['user']);
    final url = api.imageUrl(txt(story['image']));
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Row(children: [
          _Avatar(api: api, user: user, size: 34),
          const SizedBox(width: 9),
          VerifiedName.fromUser(user, overflow: TextOverflow.ellipsis),
        ]),
      ),
      body: Center(
        child: InteractiveViewer(
          child: DiskCachedImage(
            url,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white, size: 50),
          ),
        ),
      ),
      bottomNavigationBar: null,
    );
  }
}

bool _looksForeign(String value) {
  final cleaned = value
      .replaceAll(RegExp(r'https?://\S+'), ' ')
      .replaceAll(RegExp(r'@[A-Za-z0-9_.]+'), ' ')
      .replaceAll(RegExp(r'#[A-Za-z0-9_]+'), ' ')
      .trim();
  if (cleaned.isEmpty) return false;
  final hasLatin = RegExp(r'[A-Za-z]{3,}').hasMatch(cleaned);
  final hasNonLatin = RegExp(r'[\u0600-\u06FF\u0400-\u04FF\u4E00-\u9FFF\u0900-\u097F]{2,}').hasMatch(cleaned);
  if (AppLanguage.current == 'en') {
    return hasNonLatin;
  }
  final hasArabic = RegExp(r'[\u0600-\u06FF]{2,}').hasMatch(cleaned);
  return (hasLatin && !hasArabic) || RegExp(r'[\u0400-\u04FF\u4E00-\u9FFF\u0900-\u097F]{2,}').hasMatch(cleaned);
}

class _InlineTranslationResult {
  final String translatedText;
  final String sourceLang;
  const _InlineTranslationResult(this.translatedText, this.sourceLang);
}

final Map<String, _InlineTranslationResult> _inlineTranslationCache = {};

String _langDisplayName(String code) {
  switch (code.toLowerCase()) {
    case 'en':
      return tr('انګلیسي');
    case 'ps':
      return tr('پښتو');
    case 'fa':
      return tr('دري / فارسي');
    case 'ar':
      return tr('عربي');
    case 'ur':
      return tr('اردو');
    case 'tr':
      return tr('ترکي');
    case 'fr':
      return tr('فرانسوي');
    case 'de':
      return tr('جرمني');
    case 'ru':
      return tr('روسي');
    case 'es':
      return tr('هسپانوي');
    case 'hi':
      return tr('هندي');
    case 'zh':
    case 'zh-cn':
    case 'zh-tw':
      return tr('چینايي');
    default:
      return code.isEmpty ? tr('بله ژبه') : code.toUpperCase();
  }
}

String _translatedFromLabel(String sourceCode) {
  final lang = _langDisplayName(sourceCode);
  return tr('له {lang} ژباړل شوی').replaceAll('{lang}', lang);
}

Future<_InlineTranslationResult?> _translateInline(String value) async {
  final target = AppLanguage.current;
  final clipped = value.runes.length > 1800 ? truncatePostAt(value, 1800) : value;
  final key = '$target::$clipped';
  final cached = _inlineTranslationCache[key];
  if (cached != null) return cached;
  try {
    final res = await Dio().get(
      'https://translate.googleapis.com/translate_a/single',
      queryParameters: {
        'client': 'gtx',
        'sl': 'auto',
        'tl': target,
        'dt': 't',
        'q': clipped,
      },
      options: Options(
        responseType: ResponseType.json,
        receiveTimeout: const Duration(seconds: 10),
        sendTimeout: const Duration(seconds: 10),
      ),
    );
    final data = res.data is String ? jsonDecode(res.data as String) : res.data;
    if (data is List && data.isNotEmpty && data[0] is List) {
      final buf = StringBuffer();
      for (final seg in (data[0] as List)) {
        if (seg is List && seg.isNotEmpty && seg[0] != null) {
          buf.write(seg[0].toString());
        }
      }
      final out = buf.toString().trim();
      final src = (data.length > 2 && data[2] != null) ? data[2].toString().toLowerCase() : '';
      if (out.isNotEmpty) {
        final result = _InlineTranslationResult(out, src);
        if (_inlineTranslationCache.length > 200) _inlineTranslationCache.clear();
        _inlineTranslationCache[key] = result;
        return result;
      }
    }
  } catch (_) {}
  return null;
}

class _InlineTranslatableBio extends StatefulWidget {
  const _InlineTranslatableBio({required this.bio});
  final String bio;

  @override
  State<_InlineTranslatableBio> createState() => _InlineTranslatableBioState();
}

class _InlineTranslatableBioState extends State<_InlineTranslatableBio> {
  bool _translating = false;
  bool _showTranslated = false;
  _InlineTranslationResult? _result;

  @override
  void didUpdateWidget(covariant _InlineTranslatableBio oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bio != widget.bio) {
      _translating = false;
      _showTranslated = false;
      _result = null;
    }
  }

  Future<void> _toggle() async {
    if (_showTranslated) {
      setState(() => _showTranslated = false);
      return;
    }
    if (_result != null) {
      setState(() => _showTranslated = true);
      return;
    }
    if (_translating) return;
    setState(() => _translating = true);
    final res = await _translateInline(widget.bio);
    if (!mounted) return;
    if (res == null) {
      setState(() => _translating = false);
      showAppSnackBar(context, tr('ژباړه ونه شوه'));
      return;
    }
    setState(() {
      _translating = false;
      _result = res;
      _showTranslated = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final active = _showTranslated && _result != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (active)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 2,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.translate_rounded, size: 14, color: Theme.of(context).hintColor),
                    const SizedBox(width: 4),
                    Text(
                      _translatedFromLabel(_result!.sourceLang),
                      style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor),
                    ),
                  ],
                ),
                InkWell(
                  onTap: _toggle,
                  child: Text(
                    tr('اصلي متن وښایاست'),
                    style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        Text(active ? _result!.translatedText : widget.bio, style: const TextStyle(height: 1.7)),
        if (!active && _looksForeign(widget.bio))
          InkWell(
            onTap: _translating ? null : _toggle,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _translating
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 1.8),
                        ),
                        const SizedBox(width: 6),
                        Text(tr('ژباړل کېږي...'),
                          style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 13.5)),
                      ],
                    )
                  : Text(tr('ژباړه وښایاست'),
                      style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 14)),
            ),
          ),
      ],
    );
  }
}

Future<String?> _askText(BuildContext context, String title, {bool secret = false}) {
  final input = TextEditingController();
  bool hidden = secret;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: input,
          obscureText: hidden,
          autofocus: true,
          decoration: secret
              ? InputDecoration(
                  suffixIcon: IconButton(
                    icon: Icon(
                      hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setDialog(() => hidden = !hidden),
                  ),
                )
              : null,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغوه'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, input.text.trim()), child: Text(tr('تایید'))),
        ],
      ),
    ),
  );
}

class _FeedTab extends StatelessWidget {
  const _FeedTab({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: SizedBox(
      height: 39,
      child: Center(
        child: IntrinsicWidth(
          child: Column(children: [
            Expanded(child: Center(child: Text(tr(label), style: TextStyle(
              fontSize: 14.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w500,
              color: active ? null : const Color(0xFF71767B),
            )))),
            Container(height: 3, decoration: BoxDecoration(
              color: active ? brand : Colors.transparent,
              borderRadius: BorderRadius.circular(3),
            )),
          ]),
        ),
      ),
    ),
  );
}

class PostCard extends StatefulWidget {
  const PostCard({
    super.key, required this.api, required this.post, required this.me,
    required this.onLogin, required this.onProfile, required this.onOpen,
    required this.onUpdated,
    this.onOpenVideo,
  });
  final RasanayApi api;
  final Map<String, dynamic> post;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;
  final VoidCallback onOpen;
  final ValueChanged<Map<String, dynamic>> onUpdated;
  final VoidCallback? onOpenVideo;
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late Map<String, dynamic> post;
  bool busy = false;
  bool reacting = false;
  bool expandedText = false;
  static final Map<String, Map<String, dynamic>?> _linkPreviewCache = {};

  Future<void> _showVideoLongPressMenu(String rawVideoUrl) async {
    final tier = txt(widget.me?['verified_tier']).toLowerCase();
    final canDownloadOffline = tier == 'gold' || tier == 'gray' || yes(widget.me?['can_download_video']);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_note_outlined),
              title: const Text('پوسټ کول (Quote Video)'),
              onTap: () => Navigator.pop(ctx, 'quote'),
            ),
            ListTile(
              leading: const Icon(Icons.link_outlined),
              title: const Text('د ویډیو لینک کاپي کول'),
              onTap: () => Navigator.pop(ctx, 'copy'),
            ),
            if (canDownloadOffline) ...[
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: const Text('ویډیو ډاونلوډ'),
                onTap: () => Navigator.pop(ctx, 'download'),
              ),
              ListTile(
                leading: const Icon(Icons.add_circle_outline),
                title: const Text('آفلاین ویډیوګانو ته اضافه کول'),
                onTap: () => Navigator.pop(ctx, 'offline'),
              ),
            ],
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'quote') {
      if (widget.me == null) {
        await widget.onLogin();
        return;
      }
      final done = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => ComposePage(api: widget.api, user: widget.me!, initialQuote: post),
        ),
      );
      if (done == true && mounted) {
        showAppSnackBar(context, 'پوسټ خپور شو');
      }
      return;
    }
    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: rawVideoUrl));
      if (mounted) showAppSnackBar(context, 'د ویډیو لینک کاپي شو');
      return;
    }
    if ((action == 'download' || action == 'offline') && canDownloadOffline) {
      try {
        showAppSnackBar(context, 'ویډیو خوندي کېږي...');
        final dir = await getApplicationDocumentsDirectory();
        final offDir = Directory('${dir.path}/offline_videos');
        if (!await offDir.exists()) await offDir.create(recursive: true);
        final pid = txt(post['id']).isNotEmpty ? txt(post['id']) : DateTime.now().millisecondsSinceEpoch.toString();
        final filePath = '${offDir.path}/video_$pid.mp4';
        await Dio().download(rawVideoUrl, filePath);
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getStringList('offline_videos_list') ?? <String>[];
        if (!saved.contains(filePath)) {
          saved.insert(0, filePath);
          await prefs.setStringList('offline_videos_list', saved);
        }
        if (mounted) {
          showAppSnackBar(context, action == 'offline' ? 'آفلاین ویډیوګانو ته اضافه شوه' : 'ویډیو خوندي شوه');
        }
      } catch (e) {
        if (mounted) showAppSnackBar(context, 'ویډیو خوندي نه شوه');
      }
    }
  }
  String? _previewUrl;
  Map<String, dynamic>? _linkPreview;
  bool _pressed = false;
  int _reactSeq = 0;
  bool _translating = false;
  bool _showTranslated = false;
  _InlineTranslationResult? _translationResult;

  @override
  void initState() {
    super.initState();
    post = Map.of(widget.post);
    _loadLinkPreview(txt(post['text']));
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post != widget.post) {
      final oldId = txt(oldWidget.post['id']);
      final oldText = txt(post['text']);
      post = Map.of(widget.post);
      final nextId = txt(widget.post['id']);
      final nextText = txt(post['text']);
      if (oldId != nextId || oldText != nextText) {
        expandedText = false;
        _translating = false;
        _showTranslated = false;
        _translationResult = null;
      }
      if (oldText != nextText) {
        _previewUrl = null;
        _linkPreview = null;
        _loadLinkPreview(nextText);
      }
    }
  }

  void _loadLinkPreview(String content) {
    final url = firstPostUrl(content);
    if (url == _previewUrl) return;
    _previewUrl = url;
    if (url != null && _linkPreviewCache.containsKey(url)) {
      _linkPreview = _linkPreviewCache[url];
      return;
    }
    _linkPreview = null;
    if (url != null) unawaited(_fetchLinkPreview(url));
  }

  Future<void> _fetchLinkPreview(String url) async {
    try {
      final value = await widget.api.linkPreview(url);
      final parsed = yes(value['available']) ? value : null;
      if (_linkPreviewCache.length > 100) _linkPreviewCache.clear();
      _linkPreviewCache[url] = parsed;
      if (!mounted || _previewUrl != url) return;
      setState(() => _linkPreview = parsed);
    } catch (_) {
      if (mounted && _previewUrl == url) {
        setState(() => _linkPreview = null);
      }
    }
  }

  Future<void> _toggleInlineTranslation(String value) async {
    if (_showTranslated) {
      setState(() => _showTranslated = false);
      return;
    }
    if (_translationResult != null) {
      setState(() => _showTranslated = true);
      return;
    }
    if (_translating) return;
    setState(() => _translating = true);
    final res = await _translateInline(value);
    if (!mounted) return;
    if (res == null) {
      setState(() => _translating = false);
      showAppSnackBar(context, tr('ژباړه ونه شوه'));
      return;
    }
    setState(() {
      _translating = false;
      _translationResult = res;
      _showTranslated = true;
    });
  }

  Widget _buildPostText(String value) {
    final active = _showTranslated && _translationResult != null;
    final displayText = active ? _translationResult!.translatedText : value;
    final isLong = displayText.runes.length > 200;
    final shown = isLong && !expandedText ? truncatePostAt(displayText, 200) : displayText;
    final body = _buildLinkifiedText(displayText, isLong, shown);
    if (!active && !_looksForeign(value)) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (active)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 2,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.translate_rounded, size: 14, color: Theme.of(context).hintColor),
                    const SizedBox(width: 4),
                    Text(
                      _translatedFromLabel(_translationResult!.sourceLang),
                      style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor),
                    ),
                  ],
                ),
                InkWell(
                  onTap: () => _toggleInlineTranslation(value),
                  child: Text(
                    tr('اصلي متن وښایاست'),
                    style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        body,
        if (!active)
          InkWell(
            onTap: _translating ? null : () => _toggleInlineTranslation(value),
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _translating
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 1.8),
                        ),
                        const SizedBox(width: 6),
                        Text(tr('ژباړل کېږي...'),
                          style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 13.5)),
                      ],
                    )
                  : Text(tr('ژباړه وښایاست'),
                      style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 14)),
            ),
          ),
      ],
    );
  }

  Widget _buildLinkifiedText(String value, bool isLong, String shown) {
    return _LinkifiedPostText(
      text: isLong && !expandedText ? '$shown…' : shown,
      trailingText: isLong ? tr(expandedText ? 'لږ وښایاست' : 'نور وښایاست') : null,
      onTrailingTap: isLong
          ? () => setState(() => expandedText = !expandedText)
          : null,
      onHashtagTap: _openHashtagSearch,
      onMentionTap: widget.onProfile,
      style: const TextStyle(fontSize: 15, height: 1.45),
    );
  }

  void _openHashtagSearch(String tag) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => ExplorePage(
        api: widget.api,
        me: widget.me,
        onLogin: widget.onLogin,
        onProfile: widget.onProfile,
        initialQuery: '#$tag',
        onOpenPost: (postId) => Navigator.push(context, MaterialPageRoute(
          builder: (_) => PostDetailPage(
            api: widget.api,
            postId: postId,
            me: widget.me,
            onLogin: widget.onLogin,
            onProfile: widget.onProfile,
          ),
        )),
      ),
    ));
  }

  Widget _linkPreviewCard() {
    final preview = _linkPreview;
    if (preview == null) return const SizedBox.shrink();
    final url = txt(preview['url'], _previewUrl ?? '');
    final title = txt(preview['title'], txt(preview['domain'], url));
    final domain = txt(preview['domain']);
    final image = txt(preview['image']);
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Stack(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () {
              final uri = Uri.tryParse(url);
              if (uri != null) unawaited(openWebLink(uri));
            },
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(13),
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  if (image.isNotEmpty)
                    DiskCachedImage(
                      image, width: 96, height: 92, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(width: 96, height: 92),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 42, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (domain.isNotEmpty) ...[
                            const SizedBox(height: 7),
                            Text(domain, maxLines: 1, overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          PositionedDirectional(
            top: 2,
            end: 2,
            child: Material(
              color: Theme.of(context).colorScheme.surface.withOpacity(.94),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: tr('مخکتنه بندول'),
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : () => setState(() {
                  _linkPreview = null;
                  _previewUrl = null;
                }),
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> react(String kind) async {
    if (widget.me == null) { await widget.onLogin(); return; }
    if (reacting) return;
    unawaited(HapticFeedback.selectionClick());
    final before = Map<String, dynamic>.from(post);
    final wasBookmarked = yes(before['bm']);
    final wasReposted = yes(before['rted']);
    setState(() {
      reacting = true;
      if (kind == 'like') {
        post['liked'] = !yes(post['liked']);
        post['likes'] = (numOf(post['likes']) + (yes(post['liked']) ? 1 : -1)).clamp(0, 999999999);
      } else if (kind == 'rt') {
        post['rted'] = !yes(post['rted']);
        post['rts'] = (numOf(post['rts']) + (yes(post['rted']) ? 1 : -1)).clamp(0, 999999999);
      } else {
        post['bm'] = !yes(post['bm']);
      }
    });
    widget.onUpdated(Map<String, dynamic>.from(post));
    final seq = ++_reactSeq;
    try {
      final updated = await widget.api.react(txt(post['id']), kind);
      if (mounted && seq == _reactSeq) setState(() => post = updated);
      if (seq == _reactSeq) widget.onUpdated(updated);
      if (mounted && seq == _reactSeq && kind == 'bm') {
        _showBookmarkToast(context, widget.api, txt(post['id']), !wasBookmarked);
      } else if (mounted && seq == _reactSeq && kind == 'rt') {
        showAppSnackBar(
          context,
          AppLanguage.current == 'en'
              ? (wasReposted ? 'Repost removed' : 'Reposted')
              : (wasReposted ? 'بیاپوسټ بېرته واخیستل شو' : 'پوسټ بیا خپور شو'),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => post = before);
        widget.onUpdated(Map<String, dynamic>.from(before));
        showAppSnackBar(context, '$e');
      }
    } finally {
      if (mounted) setState(() => reacting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = obj(post['user']);
    if (txt(post['id']).startsWith('ad-')) {
      final imagePath = txt(post['img']);
      final sponsorImages = RasanayApi.list(post['images'])
          .map((value) => txt(value))
          .where((value) => value.isNotEmpty)
          .take(4)
          .toList();
      if (sponsorImages.isEmpty && imagePath.isNotEmpty) sponsorImages.add(imagePath);
      final videoPath = txt(post['video'], txt(post['video_path']));
      final link = txt(post['link_url']);
      final normalizedLink = link.isEmpty || link.startsWith('https://') || link.startsWith('http://')
          ? link : 'https://$link';
      final sponsorUri = Uri.tryParse(normalizedLink);
      final sponsorDomain = txt(post['domain'], sponsorUri?.host ?? link);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          widget.api.swr['seed:${txt(post['id'])}'] = Map<String, dynamic>.from(post);
          widget.onOpen();
        },
        child: AnimatedScale(
          scale: _pressed ? 1.015 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: _xTimelineBackground(context),
          border: Border(bottom: BorderSide(
            color: _xTimelineDivider(context),
            width: .6,
          )),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _Avatar(api: widget.api, user: user, size: 40),
              const SizedBox(width: 9),
              Expanded(
                child: GestureDetector(
                  onTap: () => widget.onProfile(txt(user['h'])),
                  child: Row(children: [
                    Flexible(
                      flex: 3,
                      child: Text(
                        txt(user['n'], tr('اعلان ورکوونکی')),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (yes(user['v']))
                      Icon(
                        Icons.verified_rounded, size: 15,
                        color: txt(user['verified_tier']) == 'gold'
                            ? const Color(0xFFD4AF37)
                            : txt(user['verified_tier']) == 'gray'
                                ? const Color(0xFF536471) : verifiedBlue,
                      ),
                    if (txt(user['mini_badge']) == 'staff')
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: Image.asset('assets/icon.png', width: 13, height: 13, fit: BoxFit.cover),
                      )
                    else if (txt(user['mini_badge']) == 'organization')
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: txt(user['organization_logo']).isEmpty
                            ? const Icon(Icons.apartment_outlined, size: 13, color: Color(0xFFD4AF37))
                            : DiskCachedImage(
                                txt(user['organization_logo']), width: 13, height: 13, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(Icons.apartment_outlined, size: 13, color: Color(0xFFD4AF37)),
                              ),
                      ),
                    if (yes(user['is_spokesperson']))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF536471).withOpacity(.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('ویاند', style: TextStyle(fontSize: 9, color: Color(0xFF536471))),
                      ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '@${txt(user['h'])}',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '· ${relativeTime(post['activity_at'] ?? post['t'])}',
                      maxLines: 1,
                      softWrap: false,
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF71767B),
                      ),
                    ),
                  ]),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).hintColor.withOpacity(.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('سپانسر',
                  style: TextStyle(color: Theme.of(context).hintColor, fontWeight: FontWeight.w700, fontSize: 11)),
              ),
              IconButton(
                tooltip: tr('نور انتخابونه'),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                onPressed: _showPostOptions,
                icon: const Icon(Icons.more_horiz_rounded, size: 20),
              ),
            ]),
            const SizedBox(height: 9),
            if (txt(post['text']).isNotEmpty)
              _buildPostText(txt(post['text'])),
            _linkPreviewCard(),
            if (videoPath.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: GestureDetector(
                  onLongPress: () => unawaited(_showVideoLongPressMenu(widget.api.videoUrl(videoPath))),
                  child: VideoPostPlayer(
                    key: ValueKey('sponsored-video-${txt(post['id'])}'),
                    api: widget.api,
                    url: widget.api.videoUrl(videoPath),
                    posterUrl: videoPosterSource(post),
                    postId: txt(post['id']),
                    durationSeconds: numOf(post['video_duration'] ?? post['duration']),
                    autoPlayOnWifi: true,
                    onOpenFullscreen: widget.onOpenVideo,
                  ),
                ),
              ),
            if (sponsorImages.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: _PhotoGrid(api: widget.api, paths: sponsorImages),
              ),
            if (link.isNotEmpty) ...[
              const SizedBox(height: 9),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  if (sponsorUri != null &&
                      (sponsorUri.scheme == 'https' || sponsorUri.scheme == 'http')) {
                    await openWebLink(sponsorUri);
                  }
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    border: Border.all(color: _xTimelineDivider(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(children: [
                    const Icon(Icons.public_outlined, size: 17, color: Color(0xFF71767B)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      sponsorDomain,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 12),
                    )),
                    const Icon(Icons.open_in_new_rounded, size: 16, color: Color(0xFF71767B)),
                  ]),
                ),
              ),
            ],
            if (post['poll'] is Map) PollWidget(
              api: widget.api, postId: txt(post['id']),
              poll: obj(post['poll']), signedIn: widget.me != null,
              onLogin: widget.onLogin,
            ),
            CommunityNotes(api: widget.api, post: post, signedIn: widget.me != null),
            const SizedBox(height: 7),
            Row(children: [
              Expanded(child: _PostAction(icon: Icons.chat_bubble_outline_rounded, value: post['cm'], onTap: widget.onOpen)),
              Expanded(child: _PostAction(icon: Icons.repeat_rounded, value: post['rts'], active: yes(post['rted']), activeColor: const Color(0xFF00BA7C), onTap: showRepostMenu)),
              Expanded(child: _PostAction(
                icon: yes(post['liked']) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                value: post['likes'], active: yes(post['liked']),
                activeColor: const Color(0xFFF91880), onTap: () => react('like'),
              )),
              Expanded(child: _PostAction(icon: Icons.bar_chart_rounded, value: post['views'], onTap: widget.onOpen)),
              Expanded(child: _PostAction(
                icon: yes(post['bm']) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                value: null, active: yes(post['bm']), onTap: () => react('bm'),
              )),
              Expanded(child: _PostAction(icon: Icons.share_outlined, value: null, onTap: sharePost)),
            ]),
          ]),
        ),
      )));
    }
    final pics = RasanayApi.list(post['images']).map((e) => txt(e)).where((e) => e.isNotEmpty).toList();
    if (pics.isEmpty && txt(post['img']).isNotEmpty) pics.add(txt(post['img']));
    final videoPath = txt(post['video']).isNotEmpty
        ? txt(post['video'])
        : txt(post['video_path']);
    final reposted = post['reposted_by'] != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        widget.api.swr['seed:${txt(post['id'])}'] = Map<String, dynamic>.from(post);
        widget.onOpen();
      },
      child: AnimatedScale(
        scale: _pressed ? 1.015 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _xTimelineBackground(context),
        border: Border(bottom: BorderSide(
          color: _xTimelineDivider(context),
          width: .6,
        )),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (yes(post['sponsored']))
            Text('سپانسر', style: Theme.of(context).textTheme.bodySmall),
          if (yes(post['pinned']))
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text('${tr('پین شوی پوسټ')}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).hintColor,
                  fontWeight: FontWeight.w600,
                )),
            ),
          if (reposted)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text('${txt(obj(post['reposted_by'])['n'])} ${tr('بیا پوسټ کړ')}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor)),
            ),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            GestureDetector(
              onTap: () => widget.onProfile(txt(user['h'])),
              child: _Avatar(api: widget.api, user: user, size: 40),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => widget.onProfile(txt(user['h'])),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        txt(user['n']),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (yes(user['v']))
                      Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: txt(user['verified_tier']) == 'gold'
                            ? const Color(0xFFD4AF37)
                            : txt(user['verified_tier']) == 'gray'
                                ? const Color(0xFF536471)
                                : verifiedBlue,
                      ),
                    if (txt(user['mini_badge']) == 'staff') ...[
                      const SizedBox(width: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: Image.asset('assets/icon.png',
                          width: 14, height: 14, fit: BoxFit.cover),
                      ),
                    ] else if (txt(user['mini_badge']) == 'organization') ...[
                      const SizedBox(width: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: txt(user['organization_logo']).isEmpty
                            ? Container(
                                width: 14, height: 14,
                                color: const Color(0xFFD4AF37).withOpacity(.18),
                                child: const Icon(Icons.apartment_outlined,
                                  size: 11, color: Color(0xFFD4AF37)),
                              )
                            : DiskCachedImage(
                                txt(user['organization_logo']),
                                width: 14, height: 14, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.apartment_outlined, size: 13,
                                  color: Color(0xFFD4AF37)),
                              ),
                      ),
                    ],
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '@${txt(user['h'])}',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF71767B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '· ${relativeTime(post['activity_at'] ?? post['t'])}',
                      maxLines: 1,
                      softWrap: false,
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF71767B),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: tr('نور انتخابونه'),
              onPressed: _showPostOptions,
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          ]),
          const SizedBox(height: 8),
          if (txt(post['text']).isNotEmpty)
            _buildPostText(txt(post['text'])),
          _linkPreviewCard(),
          if (post['quote'] != null)
            _QuoteCard(api: widget.api, quote: obj(post['quote']), onProfile: widget.onProfile),
          if (videoPath.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: GestureDetector(
                onLongPress: () => unawaited(_showVideoLongPressMenu(widget.api.videoUrl(videoPath))),
                child: VideoPostPlayer(
                  key: ValueKey('feed-video-${txt(post['id'])}'),
                  api: widget.api,
                  url: widget.api.videoUrl(videoPath),
                  posterUrl: videoPosterSource(post),
                  postId: txt(post['id']),
                  durationSeconds: numOf(post['video_duration'] ?? post['duration']),
                  autoPlayOnWifi: true,
                  onOpenFullscreen: widget.onOpenVideo,
                ),
              ),
            ),
          if (pics.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: _PhotoGrid(api: widget.api, paths: pics.take(4).toList(), postId: txt(post['id'])),
            ),
          const SizedBox(height: 7),
          Row(children: [
            Expanded(child: _PostAction(icon: Icons.chat_bubble_outline_rounded, value: post['cm'], onTap: widget.onOpen)),
            Expanded(child: _PostAction(icon: Icons.repeat_rounded, value: post['rts'], active: yes(post['rted']), activeColor: const Color(0xFF00BA7C), onTap: showRepostMenu)),
            Expanded(child: _PostAction(
              icon: yes(post['liked']) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              value: post['likes'],
              active: yes(post['liked']),
              activeColor: const Color(0xFFF91880),
              glow: yes(post['liked']),
              onTap: () => react('like'),
            )),
            Expanded(child: _PostAction(
              icon: Icons.bar_chart_rounded,
              value: post['views'],
              onTap: () {
                final ownPost = yes(post['mine']) ||
                    (txt(user['id']).isNotEmpty &&
                     txt(user['id']) == txt(widget.me?['id']));
                if (ownPost) {
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => PostActivityPage(api: widget.api, post: Map<String, dynamic>.from(post)),
                  ));
                } else {
                  widget.onOpen();
                }
              },
            )),
            Expanded(child: _PostAction(
              icon: yes(post['bm']) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              value: null, active: yes(post['bm']), onTap: () => react('bm'),
            )),
            Expanded(child: _PostAction(icon: Icons.share_outlined, value: null, onTap: sharePost)),
          ]),
        ]),
      ),
    )));
  }

  Future<void> _showPostOptions() async {
    final mine = yes(post['mine']);
    final user = obj(post['user']);
    final options = <Map<String, dynamic>>[];
    void add(String value, IconData icon, String label) {
      options.add({'value': value, 'icon': icon, 'label': label});
    }

    if (mine) {
      add('boost', Icons.campaign_outlined, 'سپانسر کول');
      if (DateTime.now().millisecondsSinceEpoch - numOf(post['t']) <= 3600000) {
        add('edit', Icons.edit_outlined, 'پوسټ سمول');
      }
      add('pin', Icons.push_pin_outlined,
        yes(post['pinned']) ? 'له پروفایل څخه پین لرې کول' : 'پروفایل ته پین کول');
      add('delete', Icons.delete_outline_rounded, 'پوسټ ړنګول');
    } else {
      add('follow', Icons.person_add_alt_outlined, tr('تعقیبول @') + txt(user['h']));
      add('mute', Icons.volume_off_outlined, 'خاموشول');
      add('block', Icons.block_outlined, 'بلاک کول');
      add('report', Icons.flag_outlined, 'د پوسټ راپور');
    }
    add('copy', Icons.link_outlined, 'لینک کاپي کول');
    add('share', Icons.share_outlined, 'له نورو سره شریکول');
    add('send_dm', Icons.send_outlined, 'په پیغام کې لېږل');
    add('bookmark', Icons.bookmark_border_rounded, 'خوندي کول / لرې کول');
    if (yes(post['edited'])) add('history', Icons.history_rounded, tr('د سمون تاریخچه'));

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * .85),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('د پوسټ انتخابونه',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ),
              for (final option in options)
                ListTile(
                  leading: Icon(option['icon'] as IconData),
                  title: Text(option['label'] as String, softWrap: true),
                  onTap: () => Navigator.pop(sheetContext, option['value'] as String),
                ),
              const SizedBox(height: 7),
            ]),
          ),
        ),
      ),
    );
    if (selected != null && mounted) await menuAction(selected);
  }

  Future<void> openBoostSheet() async {
    if (widget.me == null) { await widget.onLogin(); return; }
    final sent = await BoostPostSheet.show(context, api: widget.api, postId: txt(post['id']));
    if (sent == true && mounted) showAppSnackBar(context, 'غوښتنه د ادارې ارزونې ته واستول شوه.');
  }
  String get postLink => nawaPostShareUrl(post['id']);

  Future<void> sharePost() async {
    try {
      await Share.share(postLink, subject: 'نوا — پوسټ');
      if (mounted) showAppSnackBar(context, 'پوسټ شریک شو.');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: postLink));
      if (mounted) showAppSnackBar(context, 'د پوسټ لینک کاپي شو.');
    }
  }

  Future<void> showRepostMenu() async {
    if (widget.me == null) { await widget.onLogin(); return; }
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.repeat, color: brand),
            title: const Text('بیا پوسټ کول'),
            onTap: () => Navigator.pop(ctx, 'repost'),
          ),
          ListTile(
            leading: const Icon(Icons.format_quote),
            title: const Text('له خپل نظر سره خپرول'),
            onTap: () => Navigator.pop(ctx, 'quote'),
          ),
          if (yes(post['rted']))
            ListTile(
              leading: const Icon(Icons.undo),
              title: const Text('بیاپوسټ بېرته اخیستل'),
              onTap: () => Navigator.pop(ctx, 'undo'),
            ),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'repost') {
      await react('rt');
    } else if (choice == 'undo') {
      await react('rt');
    } else if (choice == 'quote') {
      await menuAction('quote');
    }
  }

  Future<void> menuAction(String action) async {
    try {
      final userId = txt(obj(post['user'])['id']);
      if (action == 'share') {
        await sharePost();
        return;
      }
      if (action == 'copy') {
        await Clipboard.setData(ClipboardData(text: postLink));
        if (mounted) showAppSnackBar(context, 'د پوسټ لینک کاپي شو.');
        return;
      }
      if (widget.me == null) {
        await widget.onLogin();
        return;
      }
      if (action == 'boost') { await openBoostSheet(); return; }
      if (action == 'send_dm') {
        final sent = await Navigator.push<bool>(context, MaterialPageRoute(
          builder: (_) => SendPostToChatPage(api: widget.api, postLink: postLink),
        ));
        if (sent == true && mounted) {
          showAppSnackBar(context, 'پوسټ په پیغام کې ولېږل شو.');
        }
        return;
      }
      if (action == 'history') {
        final items = await widget.api.postHistory(txt(post['id']));
        if (!mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => ListView(children: [
            ListTile(title: Text(tr('د سمون تاریخچه'), style: const TextStyle(fontWeight: FontWeight.bold))),
            if (items.isEmpty) ListTile(title: Text(tr('پخوانۍ نسخه نشته'))),
            for (final e in items) ListTile(title: Text(txt(obj(e)['text']))),
          ]),
        );
        return;
      }
      if (action == 'bookmark') {
        await react('bm');
        return;
      }
      if (action == 'follow') {
        unawaited(HapticFeedback.selectionClick());
        unawaited(widget.api.follow(userId).catchError((e) {
          if (mounted) showAppSnackBar(context, '$e');
          return <String, dynamic>{};
        }));
      } else if (action == 'report') {
        await _reportDialog();
        if (mounted) showAppSnackBar(context, 'راپور ولېږل شو.');
      } else if (action == 'mute') {
        unawaited(HapticFeedback.selectionClick());
        widget.onUpdated({'id': txt(post['id']), '_deleted': true});
        unawaited(widget.api.relation('muteUser', userId).catchError((e) {
          if (mounted) showAppSnackBar(context, '$e');
          return <String, dynamic>{};
        }));
        return;
      } else if (action == 'block') {
        unawaited(HapticFeedback.selectionClick());
        widget.onUpdated({'id': txt(post['id']), '_deleted': true});
        unawaited(widget.api.relation('blockUser', userId).catchError((e) {
          if (mounted) showAppSnackBar(context, '$e');
          return <String, dynamic>{};
        }));
        return;
      } else if (action == 'delete') {
        final ok = await _confirm('دا پوسټ ړنګ کړئ؟');
        if (ok) {
          unawaited(HapticFeedback.selectionClick());
          widget.onUpdated({'id': txt(post['id']), '_deleted': true});
          unawaited(widget.api.deletePost(txt(post['id'])).catchError((e) {
            if (mounted) showAppSnackBar(context, '$e');
            return <String, dynamic>{};
          }));
          widget.onUpdated({'id': txt(post['id']), '_deleted': true});
          return;
        }
      } else if (action == 'pin') {
        final next = !yes(post['pinned']);
        if (mounted) setState(() => post['pinned'] = next);
        try {
          await widget.api.pinPost(txt(post['id']), next);
        } catch (_) {
          if (mounted) setState(() => post['pinned'] = !next);
          rethrow;
        }
        if (mounted) showAppSnackBar(context, next ? 'پوسټ پین شو.' : 'له پروفایل څخه پین لرې شو.');
        widget.onUpdated(Map<String, dynamic>.from(post));
      } else if (action == 'edit') {
        final c = TextEditingController(text: txt(post['text']));
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('پوسټ سمول'),
            content: TextField(controller: c, maxLines: 4, maxLength: verifiedPostLimit(widget.me)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('لغوه'))),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('خوندي کول')),
            ],
          ),
        );
        if (ok == true) {
          final updated = await widget.api.editPost(txt(post['id']), c.text.trim());
          if (mounted) setState(() => post = updated);
          widget.onUpdated(updated);
          if (mounted) showAppSnackBar(context, 'پوسټ سم شو.');
        }
        c.dispose();
      } else if (action == 'quote') {
        await Navigator.push(context, MaterialPageRoute(
          builder: (_) => ComposePage(
            api: widget.api,
            user: widget.me!,
            initialQuote: Map<String, dynamic>.from(post),
          ),
        ));
      }

    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<bool> _confirm(String message) async =>
      await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('هو')),
        ],
      )) ?? false;

  Future<void> _reportDialog() async {
    const reasons = {
      'spam': 'سپم',
      'harassment': 'ځورونه',
      'hate': 'کرکه',
      'violence': 'تاوتریخوالی',
      'fake_account': 'جعلي حساب',
      'other': 'نور',
      'profanity': 'بدې کلمې',
    'nsfw': 'فحشا / نامناسب انځور',
    'child_safety': 'د ماشومانو خوندیتوب',
    };
    var reason = 'spam';
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: const Text('د راپور لامل'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: reason,
            items: reasons.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (v) => update(() => reason = v ?? 'spam'),
          ),
          TextField(controller: note, maxLength: 500, maxLines: 3, decoration: InputDecoration(labelText: tr('یادونه (اختیاري)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('راپور ولېږئ')),
        ],
      )),
    );
    if (ok == true) {
      await widget.api.report('post', txt(post['id']), reason, note.text.trim());
    }
    note.dispose();
  }
}


String truncatePostAt(String value, int limit) {
  final points = value.runes.toList();
  if (points.length <= limit) return value;
  final head = String.fromCharCodes(points.take(limit));
  final spaceAt = head.lastIndexOf(' ');
  final lineAt = head.lastIndexOf('\n');
  final boundary = spaceAt > lineAt ? spaceAt : lineAt;
  return (boundary >= limit - 20 ? head.substring(0, boundary) : head)
      .trimRight();
}

String? firstPostUrl(String value) {
  final match = RegExp(r"""https?://[^\s<>"']+""", caseSensitive: false)
      .firstMatch(value);
  if (match == null) return null;
  var url = match.group(0)!;
  while (url.isNotEmpty && '.,!?;:)]}'.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  return url.isEmpty ? null : url;
}

class _LinkifiedPostText extends StatelessWidget {
  const _LinkifiedPostText({
    required this.text,
    required this.style,
    this.trailingText,
    this.onTrailingTap,
    this.onHashtagTap,
    this.onMentionTap,
  });
  final String text;
  final TextStyle style;
  final String? trailingText;
  final VoidCallback? onTrailingTap;
  final ValueChanged<String>? onHashtagTap;
  final ValueChanged<String>? onMentionTap;

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r"""https?://[^\s<>"']+|#[\w\u0600-\u06FF]+|@[A-Za-z0-9_.]+""",
      caseSensitive: false,
    );
    var last = 0;
    for (final match in pattern.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(last, match.start)));
      final token = match.group(0)!;
      if (token.startsWith('http')) {
        var url = token;
        var suffix = '';
        while (url.isNotEmpty && '.,!?;:)]}'.contains(url[url.length - 1])) {
          suffix = url[url.length - 1] + suffix;
          url = url.substring(0, url.length - 1);
        }
        if (url.isNotEmpty) {
          spans.add(WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: GestureDetector(
              onTap: () async {
                final uri = Uri.tryParse(url);
                if (uri != null &&
                    (uri.scheme == 'http' || uri.scheme == 'https')) {
                  try {
                    await openWebLink(uri);
                  } catch (_) {}
                }
              },
              child: Text(
                url,
                textDirection: TextDirection.ltr,
                style: style.copyWith(
                  color: brand,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ));
        }
        if (suffix.isNotEmpty) spans.add(TextSpan(text: suffix));
      } else {
        final hashtag = token.startsWith('#');
        final callback = hashtag ? onHashtagTap : onMentionTap;
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: GestureDetector(
            onTap: callback == null ? null : () => callback(token.substring(1)),
            child: Text(
              token,
              textDirection: TextDirection.ltr,
              style: style.copyWith(color: brand, fontWeight: FontWeight.w700),
            ),
          ),
        ));
      }
      last = match.end;
    }
    spans.add(TextSpan(text: text.substring(last)));
    if (trailingText != null && onTrailingTap != null) {
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: GestureDetector(
          onTap: onTrailingTap,
          child: Text(
            ' $trailingText',
            style: style.copyWith(color: brand, fontWeight: FontWeight.w700),
          ),
        ),
      ));
    }
    return SelectableText.rich(TextSpan(children: spans), style: style);
  }
}


class PostActivityPage extends StatelessWidget {
  const PostActivityPage({super.key, required this.post, this.api});
  final Map<String, dynamic> post;
  final RasanayApi? api;

  Widget _statCell(BuildContext context, String label, dynamic value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).hintColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.info_outline_rounded, size: 14, color: Theme.of(context).hintColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            shortCount(value),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = obj(post['user']);
    final likes = numOf(post['likes']);
    final replies = numOf(post['cm']);
    final reposts = numOf(post['rts']);
    final engagements = likes + replies + reposts;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      appBar: AppBar(
        backgroundColor: _xTimelineBackground(context),
        surfaceTintColor: Colors.transparent,
        title: const Text('د پوسټ فعالیت', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    border: Border.all(color: _xTimelineDivider(context)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (api != null) ...[
                            _Avatar(api: api!, user: user, size: 24),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              '${txt(user['n'])} @${txt(user['h'])} · ${relativeTime(post['t'])}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        txt(post['text'], 'د پوسټ فعالیت'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: _xTimelineDivider(context)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            Icon(Icons.favorite_border_rounded, size: 20, color: Theme.of(context).hintColor),
                            const SizedBox(height: 6),
                            Text(shortCount(likes), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Icon(Icons.repeat_rounded, size: 20, color: Theme.of(context).hintColor),
                            const SizedBox(height: 6),
                            Text(shortCount(reposts), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Icon(Icons.chat_bubble_outline_rounded, size: 20, color: Theme.of(context).hintColor),
                            const SizedBox(height: 6),
                            Text(shortCount(replies), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('لیدنې', style: TextStyle(fontSize: 14, color: Theme.of(context).hintColor, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 4),
                    Icon(Icons.info_outline_rounded, size: 15, color: Theme.of(context).hintColor),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  shortCount(post['views']),
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    _statCell(context, 'تعاملونه', engagements),
                    _statCell(context, 'د جزئیاتو خلاصول', post['detail_expands'] ?? 0),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    _statCell(context, 'د پروفایل لیدنې', post['profile_visits'] ?? 0),
                    _statCell(context, 'د لینک کلیکونه', post['link_clicks'] ?? 0),
                  ],
                ),
              ],
            ),
          ),
          if (api != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: dark ? Colors.white : Colors.black,
                      foregroundColor: dark ? Colors.black : Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () async {
                      final sent = await BoostPostSheet.show(context, api: api!, postId: txt(post['id']));
                      if (sent == true && context.mounted) {
                        showAppSnackBar(context, 'غوښتنه د ادارې ارزونې ته واستول شوه.');
                      }
                    },
                    child: const Text('پوسټ پورته کول', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PostAction extends StatelessWidget {
  const _PostAction({
    required this.icon, required this.value, required this.onTap,
    this.active = false, this.activeColor, this.glow = false,
  });
  final IconData icon;
  final dynamic value;
  final VoidCallback onTap;
  final bool active;
  final Color? activeColor;
  final bool glow;
  String _compactCount() {
    final count = numOf(value);
    if (count >= 1000000) {
      return '${fa((count / 1000000).toStringAsFixed(count % 1000000 == 0 ? 0 : 1))}M';
    }
    if (count >= 1000) {
      return '${fa((count / 1000).toStringAsFixed(count % 1000 == 0 ? 0 : 1))}K';
    }
    return fa('$count');
  }

  @override
  Widget build(BuildContext context) {
    final color = active ? (activeColor ?? brand) : Theme.of(context).hintColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 7),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: active ? 1 : 0),
            duration: const Duration(milliseconds: 180),
            builder: (_, v, child) => Transform.scale(
              scale: 1 + 1.5 * v * (1 - v),
              child: Container(
                decoration: glow
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: color.withOpacity(0.45),
                            blurRadius: 12,
                            spreadRadius: 1,
                          ),
                        ],
                      )
                    : null,
                child: child,
              ),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          if (numOf(value) > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 3),
              child: Text(
                _compactCount(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: active ? color : null,
                  fontWeight: active ? FontWeight.w700 : null,
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.api, required this.user, this.size = 42});
  final RasanayApi api;
  final Map<String, dynamic> user;
  final double size;
  @override
  Widget build(BuildContext context) {
    final url = api.imageUrl(txt(user['avatar']));
    if (txt(user['verified_tier']) == 'gold' && url.isNotEmpty) {
      return ClipRRect(borderRadius: BorderRadius.circular(8), child: DiskCachedImage(url, width: size, height: size, fit: BoxFit.cover));
    }
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: brand.withOpacity(.13),
      backgroundImage: url.isEmpty ? null : diskCachedImageProvider(url),
      child: url.isEmpty
          ? Text(
              txt(user['n'], 'ر').isEmpty ? 'ر' : txt(user['n'], 'ر').substring(0, 1),
              style: TextStyle(color: brand, fontWeight: FontWeight.bold, fontSize: size * .42),
            )
          : null,
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({
    required this.api,
    required this.quote,
    required this.onProfile,
    this.autoPlayOnWifi = true,
  });
  final RasanayApi api;
  final Map<String, dynamic> quote;
  final ValueChanged<String> onProfile;
  final bool autoPlayOnWifi;

  @override
  Widget build(BuildContext context) {
    final user = obj(quote['user']);
    final handle = txt(user['h'], txt(user['handle']));
    final name = txt(user['n'], txt(user['name'], handle));
    final qVideo = txt(quote['video'], txt(quote['video_path']));
    final images = RasanayApi.list(quote['images'])
        .map((value) => txt(value)).where((value) => value.isNotEmpty).toList();
    if (images.isEmpty && txt(quote['img']).isNotEmpty) images.add(txt(quote['img']));
    final body = txt(quote['text']);

    Widget authorHeader({bool overlay = false}) => InkWell(
      onTap: handle.isEmpty ? null : () => onProfile(handle),
      borderRadius: BorderRadius.circular(18),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _Avatar(api: api, user: user, size: overlay ? 18 : 30),
        SizedBox(width: overlay ? 6 : 8),
        Flexible(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(
                name.isEmpty ? tr('اصلي پوسټ') : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: overlay ? Colors.white : null,
                  fontSize: overlay ? 12 : 13,
                  fontWeight: FontWeight.w800,
                ),
              )),
              if (yes(user['v'])) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.verified_rounded,
                  size: overlay ? 13 : 15,
                  color: txt(user['verified_tier']) == 'gold'
                      ? const Color(0xFFD4AF37)
                      : txt(user['verified_tier']) == 'gray'
                          ? const Color(0xFF9AA4AE)
                          : verifiedBlue,
                ),
              ],
            ]),
            if (!overlay && handle.isNotEmpty)
              Text(
                '@$handle',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        )),
      ]),
    );

    if (yes(quote['deleted'])) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 9),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          tr('اصلي پوسټ حذف شوی یا نور شتون نه لري.'),
          style: TextStyle(color: Theme.of(context).hintColor, fontStyle: FontStyle.italic),
        ),
      );
    }

    if (qVideo.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (body.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(body, style: const TextStyle(fontSize: 14, height: 1.4)),
            ),
          Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: VideoPostPlayer(
                api: api,
                url: api.videoUrl(qVideo),
                posterUrl: videoPosterSource(quote),
                postId: 'quote-${txt(quote['id'])}',
                durationSeconds: numOf(quote['video_duration'] ?? quote['duration']),
                autoPlayOnWifi: autoPlayOnWifi,
              ),
            ),
            PositionedDirectional(
              bottom: 10,
              start: 10,
              child: Material(
                color: Colors.black.withOpacity(0.58),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  child: authorHeader(overlay: true),
                ),
              ),
            ),
          ]),
          if (images.isNotEmpty) ...[
            const SizedBox(height: 7),
            _PhotoGrid(api: api, paths: images.take(4).toList(), postId: txt(quote['id'])),
          ],
        ]),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        authorHeader(),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 7),
          Text(body, style: const TextStyle(fontSize: 14, height: 1.45)),
        ],
        if (images.isNotEmpty) ...[
          const SizedBox(height: 8),
          _PhotoGrid(api: api, paths: images.take(4).toList(), postId: txt(quote['id'])),
        ],
        if (body.isEmpty && images.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(
              tr('اصلي پوسټ کې متن یا رسنۍ نشته.'),
              style: TextStyle(color: Theme.of(context).hintColor, fontStyle: FontStyle.italic),
            ),
          ),
      ]),
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({required this.api, required this.paths, this.postId});
  final RasanayApi api;
  final List<String> paths;
  final String? postId;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: paths.length == 1 ? 1 : 2,
        crossAxisSpacing: 3,
        mainAxisSpacing: 3,
        childAspectRatio: paths.length == 1 ? 1.35 : 1.1,
      ),
      itemCount: paths.length,
      itemBuilder: (context, i) => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => PhotoViewerPage(api: api, paths: paths, initialIndex: i, postId: postId),
        )),
        child: Image(
           image: cachedFeedImageProvider(api.imageUrl(paths[i])),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: Colors.black12,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image_outlined),
          ),
        ),
      ),
    ),
  );
}

class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.api,
    required this.paths,
    this.initialIndex = 0,
    this.postId,
  });
  final RasanayApi api;
  final List<String> paths;
  final int initialIndex;
  final String? postId;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

Future<void> _streamMediaResponseToFile(
  HttpClientResponse response,
  File destination, {
  int? maximumBytes,
}) async {
  final sink = destination.openWrite();
  var written = 0;
  try {
    await for (final chunk in response) {
      written += chunk.length;
      if (maximumBytes != null && written > maximumBytes) {
        throw StateError('د رسنۍ فایل د خوندي کولو له ټاکلي حد څخه لوی دی.');
      }
      sink.add(chunk);
    }
    await sink.flush();
  } finally {
    await sink.close();
  }
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final PageController controller = PageController(initialPage: widget.initialIndex);
  int index = 0;

  @override
  void initState() {
    super.initState();
    index = widget.initialIndex;
  }

  String get _currentUrl => widget.api.imageUrl(widget.paths[index]);
  String get _shareUrl => (widget.postId ?? '').trim().isNotEmpty
      ? nawaPostShareUrl(widget.postId)
      : _currentUrl;

  Future<void> _showPhotoOptions() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(0xFF16181C),
      builder: (sheetContext) => SafeArea(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text('د عکس انتخابونه',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ),
          ListTile(
            textColor: Colors.white,
            iconColor: Colors.white,
            leading: const Icon(Icons.download_outlined),
            title: const Text('ذخیره عکس / د وسیلې ګالري ته لېږل'),
            onTap: () => Navigator.pop(sheetContext, 'save'),
          ),
          ListTile(
            textColor: Colors.white,
            iconColor: Colors.white,
            leading: const Icon(Icons.copy_outlined),
            title: const Text('کاپي عکس لینک'),
            onTap: () => Navigator.pop(sheetContext, 'copy'),
          ),
          ListTile(
            textColor: Colors.white,
            iconColor: Colors.white,
            leading: const Icon(Icons.share_outlined),
            title: const Text('هم‌رسانی'),
            onTap: () => Navigator.pop(sheetContext, 'share'),
          ),
          const SizedBox(height: 8),
        ],
      )),
    );
    if (!mounted || choice == null) return;
    if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: _shareUrl));
      if (mounted) showAppSnackBar(
        context,
        (widget.postId ?? '').trim().isNotEmpty ? 'د پوسټ لینک کاپي شو.' : 'د عکس لینک کاپي شو.',
      );
    } else if (choice == 'share') {
      await Share.share(
        _shareUrl,
        subject: (widget.postId ?? '').trim().isNotEmpty ? 'نوا — پوسټ' : 'نوا — عکس',
      );
    } else if (choice == 'save') {
      await _savePhotoForDevice();
    }
  }

  Future<void> _savePhotoForDevice() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    File? temporaryFile;
    try {
      final request = await client.getUrl(Uri.parse(_currentUrl))
          .timeout(const Duration(seconds: 15));
      request.headers.set(HttpHeaders.acceptHeader, 'image/*');
      final response = await request.close()
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('عکس ډاونلوډ نه شو: د سرور ځواب ناسم دی.');
      }
      const maximumImageBytes = 32 * 1024 * 1024;
      if (response.contentLength > maximumImageBytes) {
        throw StateError('د عکس فایل تر ۳۲ مېګابایټ لوی دی؛ کوچنی انځور وټاکئ.');
      }

      final uriPath = Uri.parse(_currentUrl).path.toLowerCase();
      final extension = uriPath.endsWith('.png')
          ? 'png'
          : uriPath.endsWith('.webp')
              ? 'webp'
              : uriPath.endsWith('.gif')
                  ? 'gif'
                  : 'jpg';
      temporaryFile = File(
        '${Directory.systemTemp.path}/afghan-rasanay-photo-${DateTime.now().microsecondsSinceEpoch}.$extension',
      );
      await _streamMediaResponseToFile(
        response,
        temporaryFile,
        maximumBytes: maximumImageBytes,
      );

      final mimeType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };
      await GalleryMediaSaver.saveFile(
        temporaryFile,
        displayName: 'afghan-rasanay-photo-${DateTime.now().millisecondsSinceEpoch}.$extension',
        mimeType: mimeType,
      );
      if (mounted) showAppSnackBar(context, 'ګالري ته خوندي شو.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      client.close(force: true);
      final temp = temporaryFile;
      if (temp != null) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {}
      }
    }
  }

  Widget _roundAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.black.withOpacity(.58),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        color: Colors.white,
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(children: [
      PageView.builder(
        controller: controller,
        itemCount: widget.paths.length,
        onPageChanged: (v) => setState(() => index = v),
        itemBuilder: (_, i) => Center(
          child: GestureDetector(
            onLongPress: _showPhotoOptions,
            child: InteractiveViewer(
              minScale: .8,
              maxScale: 4,
              child: DiskCachedImage(
                widget.api.imageUrl(widget.paths[i]),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined, color: Colors.white, size: 54,
                ),
              ),
            ),
          ),
        ),
      ),
      PositionedDirectional(
        top: MediaQuery.paddingOf(context).top + 8,
        start: 8,
        child: _roundAction(
          icon: Icons.arrow_back_rounded,
          tooltip: tr('بېرته'),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      PositionedDirectional(
        top: MediaQuery.paddingOf(context).top + 8,
        end: 8,
        child: _roundAction(
          icon: Icons.more_vert_rounded,
          tooltip: tr('نور انتخابونه'),
          onPressed: _showPhotoOptions,
        ),
      ),
      Positioned(
        top: MediaQuery.paddingOf(context).top + 17,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child: Text(
              '${fa('${index + 1}')} / ${fa('${widget.paths.length}')}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    ]),
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class _ImageEditorDrawingPainter extends CustomPainter {
  const _ImageEditorDrawingPainter(this.paths);

  final List<List<Offset>> paths;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()
      ..color = const Color(0xFFFF3B50)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final path in paths) {
      if (path.length < 2) continue;
      final drawing = Path()..moveTo(path.first.dx, path.first.dy);
      for (final point in path.skip(1)) {
        drawing.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(drawing, brush);
    }
  }

  @override
  bool shouldRepaint(covariant _ImageEditorDrawingPainter oldDelegate) => true;
}

class ComposePage extends StatefulWidget {
  const ComposePage({super.key, required this.api, required this.user, this.initialText = '', this.initialQuote});
  final RasanayApi api;
  final Map<String, dynamic> user;
  final String initialText;
  final Map<String, dynamic>? initialQuote;
  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  final text = TextEditingController();
  final pollOptionControllers = <TextEditingController>[TextEditingController(), TextEditingController()];
  bool pollEnabled = false;
  int pollDurationSeconds = 86400;
  final picker = ImagePicker();
  final images = <String>[];
  final imageAltTexts = <String>[];
  final threadParts = <TextEditingController>[];
  final undoStack = <String>[];
  final redoStack = <String>[];
  final suggestions = <Map<String, dynamic>>[];
  final taggedPeople = <Map<String, dynamic>>[];
  Timer? suggestionTimer;
  Timer? _composerPreviewTimer;
  String? _composerPreviewUrl;
  Map<String, dynamic>? _composerLinkPreview;
  bool _composerPreviewDismissed = false;
  String trackedText = '';
  String suggestionKind = '';
  String audience = 'everyone';
  String replyPolicy = 'everyone';
  String locationName = '';
  bool paidPartnership = false;
  bool aiGenerated = false;
  String? communityId;
  String? communityName;
  Map<String, dynamic>? quote;
  XFile? videoFile;
  Duration? videoDuration;
  bool _videoPreparing = false;
  bool _videoCompressionInFlight = false;
  double _videoPrepProgress = 0;
  Future<String>? _videoPrepFuture;
  int _videoPreparationGeneration = 0;
  bool busy = false;
  bool draftsBusy = false;
  DateTime? scheduledAt;
  String? error;

  int get characterLimit => verifiedPostLimit(widget.user);
  bool get hasContent => text.text.trim().isNotEmpty ||
      threadParts.any((part) => part.text.trim().isNotEmpty) ||
      images.isNotEmpty || videoFile != null || quote != null;

  @override
  void initState() {
    super.initState();
    text.text = widget.initialText;
    if (widget.initialQuote != null) {
      quote = Map<String, dynamic>.from(widget.initialQuote!);
    }
    trackedText = text.text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scheduleComposerLinkPreview(text.text);
    });
  }

  void _scheduleComposerLinkPreview(String content) {
    final url = firstPostUrl(content);
    if (url == _composerPreviewUrl) return;
    _composerPreviewTimer?.cancel();
    _composerPreviewUrl = url;
    _composerLinkPreview = null;
    _composerPreviewDismissed = false;
    if (url != null) {
      _composerPreviewTimer = Timer(
        const Duration(milliseconds: 450),
        () => unawaited(_fetchComposerLinkPreview(url)),
      );
    }
    if (mounted) setState(() {});
  }

  Future<void> _fetchComposerLinkPreview(String url) async {
    try {
      final value = await widget.api.linkPreview(url);
      if (!mounted || _composerPreviewUrl != url || _composerPreviewDismissed) return;
      setState(() {
        _composerLinkPreview = yes(value['available']) ? value : null;
      });
    } catch (_) {
      if (mounted && _composerPreviewUrl == url) {
        setState(() => _composerLinkPreview = null);
      }
    }
  }

  Widget _composerLinkPreviewCard() {
    final preview = _composerLinkPreview;
    if (preview == null || _composerPreviewDismissed) {
      return const SizedBox.shrink();
    }
    final url = txt(preview['url'], _composerPreviewUrl ?? '');
    final title = txt(preview['title'], txt(preview['domain'], url));
    final domain = txt(preview['domain']);
    final image = txt(preview['image']);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Stack(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () {
              final uri = Uri.tryParse(url);
              if (uri != null) unawaited(openWebLink(uri));
            },
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(13),
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  if (image.isNotEmpty)
                    DiskCachedImage(
                      image,
                      width: 92,
                      height: 88,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(width: 92, height: 88),
                    ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 42, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (domain.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(domain, maxLines: 1, overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          PositionedDirectional(
            top: 2,
            end: 2,
            child: Material(
              color: Theme.of(context).colorScheme.surface.withOpacity(.94),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: tr('مخکتنه بندول'),
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : () => setState(() {
                  _composerPreviewDismissed = true;
                  _composerLinkPreview = null;
                }),
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<File> _draftFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File(directory.path + '/afghan_rasanay_drafts.json');
  }

  Future<List<Map<String, dynamic>>> _readDrafts() async {
    final file = await _draftFile();
    if (!await file.exists()) return <Map<String, dynamic>>[];
    try {
      final decoded = jsonDecode(await file.readAsString());
      return RasanayApi.list(decoded)
          .map((value) => Map<String, dynamic>.from(obj(value))).toList();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  Future<void> _writeDrafts(List<Map<String, dynamic>> drafts) async {
    final file = await _draftFile();
    await file.writeAsString(jsonEncode(drafts), flush: true);
  }

  Future<String?> _saveDraftRecord() async {
    if (!hasContent) return null;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    String? savedVideoPath;
    if (videoFile != null) {
      final appDir = await getApplicationDocumentsDirectory();
      final mediaDir = Directory('${appDir.path}/post_drafts');
      await mediaDir.create(recursive: true);
      var currentPath = videoFile!.path;
      final preparation = _videoPrepFuture;
      if (preparation != null) {
        try {
          currentPath = await preparation;
        } catch (_) {
          // Keep the original media in the draft if preparation itself failed.
        }
      }
      final mediaPrefix = mediaDir.path + Platform.pathSeparator;
      if (currentPath.startsWith(mediaPrefix) && await File(currentPath).exists()) {
        savedVideoPath = currentPath;
      } else {
        final source = File(currentPath);
        if (await source.exists()) {
          final extension = currentPath.toLowerCase().endsWith('.mov') ? '.mov' : '.mp4';
          savedVideoPath = (await source.copy('${mediaDir.path}/video_$id$extension')).path;
        }
      }
    }
    final drafts = await _readDrafts();
    drafts.insert(0, {
      'id': id,
      'text': text.text,
      'thread': threadParts.map((part) => part.text).toList(),
      'images': List<String>.from(images),
      'alt_texts': List<String>.from(imageAltTexts),
      'video_path': savedVideoPath ?? '',
      'video_duration_seconds': videoDuration?.inSeconds ?? 0,
      'audience': audience,
      'community_id': communityId,
      'community_name': communityName,
      'quote': quote,
      'reply_policy': replyPolicy,
      'location_name': locationName,
      'paid_partnership': paidPartnership,
      'ai_generated': aiGenerated,
      'tagged_people': taggedPeople,
      'saved_at': DateTime.now().toIso8601String(),
    });
    final retainedDrafts = drafts.take(30).toList();
    final expiredDrafts = drafts.skip(30).toList();
    await _writeDrafts(retainedDrafts);
    for (final expired in expiredDrafts) {
      await _removeDraftMedia(expired);
    }
    return id;
  }

  Future<void> _removeDraftMedia(Map<String, dynamic> draft) async {
    final path = txt(draft['video_path']);
    if (path.isEmpty) return;
    try {
      // Reopened drafts can share the same copied video file. Keep it until
      // the last remaining draft reference has been removed.
      final remainingDrafts = await _readDrafts();
      if (remainingDrafts.any((item) => txt(item['video_path']) == path)) return;
      final appDir = await getApplicationDocumentsDirectory();
      final mediaDir = Directory('${appDir.path}/post_drafts');
      final prefix = mediaDir.path + Platform.pathSeparator;
      if (path.startsWith(prefix)) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
    } catch (_) {}
  }

  Future<void> _removeDraftRecord(String id) async {
    final drafts = await _readDrafts();
    final index = drafts.indexWhere((draft) => txt(draft['id']) == id);
    if (index < 0) return;
    final removed = drafts.removeAt(index);
    await _writeDrafts(drafts);
    await _removeDraftMedia(removed);
  }

  Future<void> _saveDraft({bool notify = true}) async {
    if (!hasContent) return;
    try {
      await _saveDraftRecord();
      if (notify && mounted) showAppSnackBar(context, 'پېش‌لیک خوندي شو.');
    } catch (e) {
      if (notify && mounted) showAppSnackBar(context, 'پېش‌لیک خوندي نه شو: $e');
    }
  }

  Future<void> _pickScheduledTime() async {
    final now = DateTime.now();
    final chosenDate = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year, now.month, now.day),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
      helpText: 'د پوسټ د خپرېدو ورځ وټاکئ',
      cancelText: 'لغوه',
      confirmText: 'بل پړاو',
    );
    if (chosenDate == null || !mounted) return;
    final chosenTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
      helpText: 'د خپرېدو وخت وټاکئ',
      cancelText: 'لغوه',
      confirmText: 'وخت خوندي کول',
    );
    if (chosenTime == null || !mounted) return;
    final value = DateTime(
      chosenDate.year, chosenDate.month, chosenDate.day,
      chosenTime.hour, chosenTime.minute,
    );
    if (!value.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      showAppSnackBar(context, 'د خپرېدو وخت باید لږ تر لږه یوه دقیقه راتلونکی وي.');
      return;
    }
    setState(() => scheduledAt = value);
  }

  String _scheduledDateLabel(DateTime value) =>
      '${localizeDigits(value.year.toString())}/${localizeDigits(value.month.toString().padLeft(2, '0'))}/${localizeDigits(value.day.toString().padLeft(2, '0'))}  ${localizeDigits(value.hour.toString().padLeft(2, '0'))}:${localizeDigits(value.minute.toString().padLeft(2, '0'))}';

  Future<void> _openScheduledPosts() async {
    List<dynamic> items;
    try {
      items = await widget.api.scheduledPosts();
    } catch (error) {
      if (mounted) showAppSnackBar(context, '$error');
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refreshSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .68,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('مهال‌وېش شوي پوسټونه',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                ),
                Expanded(
                  child: items.isEmpty
                    ? const _EmptyPanel('اوس مهال مهال‌وېش شوی پوسټ نشته.')
                    : ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = obj(items[index]);
                          final date = DateTime.fromMillisecondsSinceEpoch(numOf(item['scheduled_at']));
                          return ListTile(
                            leading: const Icon(Icons.schedule_outlined),
                            title: Text(txt(item['text'], 'د انځور پوسټ'),
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(_scheduledDateLabel(date)),
                            trailing: IconButton(
                              tooltip: tr('مهال‌وېش ړنګول'),
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () async {
                                try {
                                  await widget.api.deleteScheduledPost(txt(item['id']));
                                  items.removeAt(index);
                                  refreshSheet(() {});
                                  if (mounted) showAppSnackBar(context, 'مهال‌وېش حذف شو.');
                                } catch (error) {
                                  if (mounted) showAppSnackBar(context, '$error');
                                }
                              },
                            ),
                          );
                        },
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openDrafts() async {
    if (draftsBusy) return;
    setState(() => draftsBusy = true);
    final drafts = await _readDrafts();
    List<dynamic> scheduled = [];
    try {
      scheduled = await widget.api.scheduledPosts();
    } catch (_) {}
    if (!mounted) return;
    setState(() => draftsBusy = false);
    if (drafts.isEmpty && scheduled.isEmpty) {
      showAppSnackBar(context, 'تر اوسه پېش‌لیک یا مهال‌وېش شوی پوسټ نشته.');
      return;
    }
    var editMode = false;
    final selectedIndexes = <int>{};
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => DefaultTabController(
        length: 2,
        child: StatefulBuilder(
          builder: (sheetContext, refreshSheet) => SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(sheetContext).height * .85,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                      const Text('پېش‌لیکونه', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                      const Spacer(),
                      if (!editMode && drafts.isNotEmpty)
                        TextButton(
                          onPressed: () => refreshSheet(() {
                            editMode = true;
                            selectedIndexes.clear();
                          }),
                          child: const Text('سمون', style: TextStyle(color: verifiedBlue, fontWeight: FontWeight.w700)),
                        )
                      else if (editMode) ...[
                        TextButton(
                          onPressed: () => refreshSheet(() {
                            if (selectedIndexes.length == drafts.length) {
                              selectedIndexes.clear();
                            } else {
                              selectedIndexes.addAll(List.generate(drafts.length, (i) => i));
                            }
                          }),
                          child: const Text('ټول ټاکل', style: TextStyle(color: verifiedBlue)),
                        ),
                        if (selectedIndexes.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              final sorted = selectedIndexes.toList()..sort((a, b) => b.compareTo(a));
                              for (final idx in sorted) {
                                if (idx >= 0 && idx < drafts.length) {
                                  final removed = drafts.removeAt(idx);
                                  await _removeDraftMedia(removed);
                                }
                              }
                              await _writeDrafts(drafts);
                              refreshSheet(() {
                                selectedIndexes.clear();
                                editMode = false;
                              });
                            },
                            child: const Text('حذفول', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700)),
                          ),
                        TextButton(
                          onPressed: () => refreshSheet(() {
                            editMode = false;
                            selectedIndexes.clear();
                          }),
                          child: const Text('لغوه'),
                        ),
                      ],
                    ],
                  ),
                ),
                const TabBar(
                  tabs: [
                    Tab(text: 'خوندي شوي'),
                    Tab(text: 'مهال‌وېش شوي'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      drafts.isEmpty
                          ? const _EmptyPanel('تر اوسه پېش‌لیک نشته.')
                          : ListView.separated(
                              itemCount: drafts.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final draft = drafts[index];
                                final checked = selectedIndexes.contains(index);
                                return ListTile(
                                  leading: editMode
                                      ? Checkbox(
                                          value: checked,
                                          onChanged: (v) => refreshSheet(() {
                                            if (v == true) {
                                              selectedIndexes.add(index);
                                            } else {
                                              selectedIndexes.remove(index);
                                            }
                                          }),
                                        )
                                      : const Icon(Icons.description_outlined),
                                  title: Text(txt(draft['text'], 'بې‌متنه پېش‌لیک'),
                                    maxLines: 2, overflow: TextOverflow.ellipsis),
                                  subtitle: Text(txt(draft['saved_at'])),
                                  trailing: editMode
                                      ? null
                                      : IconButton(
                                          tooltip: tr('حذفول'),
                                          icon: const Icon(Icons.delete_outline),
                                          onPressed: () async {
                                            final removed = drafts.removeAt(index);
                                            await _writeDrafts(drafts);
                                            await _removeDraftMedia(removed);
                                            refreshSheet(() {});
                                          },
                                        ),
                                  onTap: () {
                                    if (editMode) {
                                      refreshSheet(() {
                                        if (checked) {
                                          selectedIndexes.remove(index);
                                        } else {
                                          selectedIndexes.add(index);
                                        }
                                      });
                                    } else {
                                      Navigator.pop(sheetContext, draft);
                                    }
                                  },
                                );
                              },
                            ),
                      scheduled.isEmpty
                          ? const _EmptyPanel('اوس مهال مهال‌وېش شوی پوسټ نشته.')
                          : ListView.separated(
                              itemCount: scheduled.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final item = obj(scheduled[index]);
                                final date = DateTime.fromMillisecondsSinceEpoch(numOf(item['scheduled_at']));
                                return ListTile(
                                  leading: const Icon(Icons.schedule_outlined),
                                  title: Text(txt(item['text'], 'د انځور پوسټ'),
                                    maxLines: 2, overflow: TextOverflow.ellipsis),
                                  subtitle: Text(_scheduledDateLabel(date)),
                                  trailing: IconButton(
                                    tooltip: tr('مهال‌وېش ړنګول'),
                                    icon: const Icon(Icons.delete_outline_rounded),
                                    onPressed: () async {
                                      try {
                                        await widget.api.deleteScheduledPost(txt(item['id']));
                                        scheduled.removeAt(index);
                                        refreshSheet(() {});
                                        if (mounted) showAppSnackBar(context, 'مهال‌وېش حذف شو.');
                                      } catch (error) {
                                        if (mounted) showAppSnackBar(context, '$error');
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    if (selected == null || !mounted) return;
    text.text = txt(selected['text']);
    for (final part in threadParts) {
      part.dispose();
    }
    threadParts
      ..clear()
      ..addAll(RasanayApi.list(selected['thread'])
          .map((value) => TextEditingController(text: txt(value))));
    images
      ..clear()
      ..addAll(RasanayApi.list(selected['images']).map((value) => txt(value)));
    imageAltTexts
      ..clear()
      ..addAll(RasanayApi.list(selected['alt_texts']).map((value) => txt(value)));
    _videoPreparationGeneration++;
    videoFile = null;
    videoDuration = null;
    _videoPrepFuture = null;
    _videoPreparing = false;
    _videoPrepProgress = 0;
    final savedVideoPath = txt(selected['video_path']);
    if (savedVideoPath.isNotEmpty) {
      if (await File(savedVideoPath).exists()) {
        videoFile = XFile(savedVideoPath);
        final durationSeconds = numOf(selected['video_duration_seconds']).toInt();
        if (durationSeconds > 0) videoDuration = Duration(seconds: durationSeconds);
      } else if (mounted) {
        showAppSnackBar(context, 'د پېش‌لیک ویډیو په دې وسیله کې ونه موندل شوه؛ بېرته یې وټاکئ.');
      }
    }
    audience = txt(selected['audience'], 'everyone');
    communityId = txt(selected['community_id']).isEmpty ? null : txt(selected['community_id']);
    communityName = txt(selected['community_name']).isEmpty ? null : txt(selected['community_name']);
    quote = selected['quote'] is Map
        ? Map<String, dynamic>.from(obj(selected['quote'])) : null;
    replyPolicy = txt(selected['reply_policy'], 'everyone');
    locationName = txt(selected['location_name']);
    paidPartnership = yes(selected['paid_partnership']);
    aiGenerated = yes(selected['ai_generated']);
    taggedPeople
      ..clear()
      ..addAll(RasanayApi.list(selected['tagged_people'])
          .map((value) => Map<String, dynamic>.from(obj(value))));
    trackedText = text.text;
    _scheduleComposerLinkPreview(text.text);
    undoStack.clear();
    redoStack.clear();
    setState(() {});
  }

  Future<void> _closeComposer() async {
    if (!hasContent) {
      Navigator.maybePop(context);
      return;
    }
    final answer = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('په پېش‌لیک کې خوندي شي؟'),
        content: const Text('ستاسې متن او ټاکل شوې رسنۍ په همدې وسیله کې خوندي کړو؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'discard'),
            child: const Text('نه؛ پرېښودل'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'save'),
            child: const Text('پېش‌لیک خوندي کول'),
          ),
        ],
      ),
    );
    if (answer == 'save') await _saveDraft();
    if (answer != null && mounted) Navigator.maybePop(context);
  }

  Future<void> _pickReplyPolicy() async {
    const choices = <String, String>{
      'everyone': 'هر څوک ځواب ورکولی شي',
      'following': 'هغه حسابونه چې تعقیبوم',
      'verified': 'تایید شوي حسابونه',
      'mentioned': 'یوازې یاد شوي حسابونه',
    };
    final selected = await showModalBottomSheet<String>(
      context: context, showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const ListTile(title: Text('د ځواب اجازه')),
        for (final item in choices.entries)
          ListTile(title: Text(item.value),
            trailing: replyPolicy == item.key ? const Icon(Icons.check, color: brand) : null,
            onTap: () => Navigator.pop(ctx, item.key)),
      ])),
    );
    if (selected != null && mounted) setState(() => replyPolicy = selected);
  }

  Future<void> _composerMetadata() async {
    await showModalBottomSheet<void>(
      context: context, showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: Text('د منځپانګې روڼتیا')),
          SwitchListTile(
            title: const Text('مالي ملګرتیا'),
            value: paidPartnership,
            onChanged: (value) {
              update(() => paidPartnership = value);
              if (mounted) setState(() => paidPartnership = value);
            },
          ),
          SwitchListTile(
            title: const Text('په مصنوعي ځیرکتیا جوړ شوی'),
            value: aiGenerated,
            onChanged: (value) {
              update(() => aiGenerated = value);
              if (mounted) setState(() => aiGenerated = value);
            },
          ),
          const SizedBox(height: 8),
        ]),
      )),
    );
  }

  Future<void> _setLocation() async {
    final controller = TextEditingController(text: locationName);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ځای ورزیات کړئ'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 120,
          decoration: InputDecoration(hintText: tr('د ځای نوم ولیکئ')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('لرې کول')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('وساتئ')),
        ],
      ),
    );
    controller.dispose();
    if (value != null && mounted) setState(() => locationName = value);
  }

  Future<void> _pickAudience() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: Text('مخاطب وټاکئ', style: TextStyle(fontWeight: FontWeight.w800))),
          ListTile(
            leading: const Icon(Icons.public_outlined),
            title: const Text('هر څوک'),
            trailing: audience == 'everyone' ? const Icon(Icons.check, color: brand) : null,
            onTap: () => Navigator.pop(sheetContext, 'everyone'),
          ),
          ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: const Text('زما ټولنې'),
            trailing: audience == 'community' ? const Icon(Icons.check, color: brand) : null,
            onTap: () => Navigator.pop(sheetContext, 'community'),
          ),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'everyone') {
      setState(() {
        audience = 'everyone';
        communityId = null;
        communityName = null;
      });
      return;
    }
    try {
      final communities = await widget.api.communities();
      if (!mounted) return;
      final selected = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        showDragHandle: true,
        backgroundColor: _xTimelineBackground(context),
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .6,
            child: Column(children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('زما ټولنې', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              Expanded(
                child: communities.isEmpty
                    ? const Center(child: Text('اوسمهال ټولنه نشته.'))
                    : ListView.builder(
                        itemCount: communities.length,
                        itemBuilder: (context, index) {
                          final item = obj(communities[index]);
                          return ListTile(
                            leading: const Icon(Icons.groups_outlined),
                            title: Text(txt(item['name'], 'ټولنه')),
                            subtitle: Text(txt(item['description']),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () => Navigator.pop(sheetContext, item),
                          );
                        },
                      ),
              ),
            ]),
          ),
        ),
      );
      if (selected != null && mounted) {
        setState(() {
          audience = 'community';
          communityId = txt(selected['id']);
          communityName = txt(selected['name']);
          error = null;
        });
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'ټولنې نه لوستل کېږي: $e');
    }
  }

  void _onTextChanged(String value) {
    if (value != trackedText) {
      undoStack.add(trackedText);
      if (undoStack.length > 40) undoStack.removeAt(0);
      redoStack.clear();
      trackedText = value;
    }
    setState(() {});
    _scheduleComposerLinkPreview(value);
    suggestionTimer?.cancel();
    final cursor = text.selection.isValid ? text.selection.baseOffset : value.length;
    final before = value.substring(0, cursor.clamp(0, value.length).toInt());
    final match = RegExp(r'(^|\s)([@#][A-Za-z0-9_.\-\u0600-\u06FF]*)$').firstMatch(before);
    if (match == null) {
      if (suggestions.isNotEmpty) setState(() => suggestions.clear());
      return;
    }
    final token = match.group(2) ?? '';
    final kind = token.startsWith('@') ? 'people' : 'hashtags';
    final query = token.substring(1);
    suggestionKind = kind;
    suggestionTimer = Timer(const Duration(milliseconds: 180), () async {
      try {
        final List<dynamic> found;
        if (query.isEmpty && kind == 'people') {
          found = await widget.api.suggestions();
        } else if (query.isEmpty) {
          found = await widget.api.trends();
        } else {
          final response = await widget.api.search(query, kind);
          found = RasanayApi.list(response['items']);
        }
        if (!mounted || suggestionKind != kind) return;
        setState(() {
          suggestions
            ..clear()
            ..addAll(found.map((value) {
              final m = obj(value);
              if (kind == 'people' && m['user'] is Map) {
                return obj(m['user']);
              }
              return m;
            }).where((m) => kind != 'people' || txt(m['h'], txt(m['handle'])).isNotEmpty).take(6));
        });
      } catch (_) {
        if (mounted) setState(() => suggestions.clear());
      }
    });
  }

  void _applySuggestion(Map<String, dynamic> item) {
    final replacement = suggestionKind == 'people'
        ? '@' + txt(item['h'], txt(item['handle']))
        : '#' + txt(item['tag']);
    final cursor = text.selection.isValid ? text.selection.baseOffset : text.text.length;
    final safeCursor = cursor.clamp(0, text.text.length).toInt();
    final before = text.text.substring(0, safeCursor);
    final match = RegExp(r'[@#][A-Za-z0-9_.\-\u0600-\u06FF]*$').firstMatch(before);
    final start = match?.start ?? before.length;
    final updated = before.substring(0, start) + replacement + ' ' + text.text.substring(safeCursor);
    text.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
    );
    trackedText = updated;
    setState(() => suggestions.clear());
  }

  void _removeThreadPart(int index) {
    if (index < 0 || index >= threadParts.length || busy) return;
    threadParts.removeAt(index).dispose();
    setState(() {});
  }

  void _undo() {
    if (undoStack.isEmpty || busy) return;
    redoStack.add(text.text);
    final value = undoStack.removeLast();
    text.value = TextEditingValue(text: value, selection: TextSelection.collapsed(offset: value.length));
    trackedText = value;
    setState(() {});
  }

  void _redo() {
    if (redoStack.isEmpty || busy) return;
    undoStack.add(text.text);
    final value = redoStack.removeLast();
    text.value = TextEditingValue(text: value, selection: TextSelection.collapsed(offset: value.length));
    trackedText = value;
    setState(() {});
  }

  Future<void> _addImages() async {
    if (videoFile != null || audience == 'community' || quote != null) return;
    try {
      final source = await chooseImageSource(context, title: 'انځورونه وټاکئ');
      if (source == null) return;
      if (source == ImageSource.camera) {
        final file = await picker.pickImage(source: source, imageQuality: 78, maxWidth: 1280, maxHeight: 1280);
        if (file != null && images.length < 4) {
          images.add(await compressImage(file));
          imageAltTexts.add('');
        }
      } else {
        final files = await picker.pickMultiImage(imageQuality: 78, maxWidth: 1280, maxHeight: 1280);
        for (final file in files.take(4 - images.length)) {
          images.add(await compressImage(file));
          imageAltTexts.add('');
        }
      }
      if (mounted) setState(() => error = null);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> _pickVideo({ImageSource source = ImageSource.gallery}) async {
    if (_videoCompressionInFlight) {
      showAppSnackBar(context, 'د پخوانۍ ویډیو چمتو کېدل لا روان دي؛ تر بشپړېدو وروسته نوې ویډیو وټاکئ.');
      return;
    }
    if (images.isNotEmpty || threadParts.isNotEmpty || quote != null || audience == 'community') {
      showAppSnackBar(context, 'د ویډیو لپاره نورې رسنۍ، ټولنه، نقل قول او لړۍ لرې کړئ.');
      return;
    }
    StreamSubscription<double>? progSub;
    try {
      const maxTrimMs = 140000; // 2:20
      const maxVideoBytes = 50 * 1024 * 1024; // 50 MB direct original quality
      final picked = await picker.pickVideo(source: source);
      if (picked == null) return;
      final lower = picked.path.toLowerCase();
      if (!lower.endsWith('.mp4') && !lower.endsWith('.mov')) {
        throw ApiException('یوازې MP4 او MOV ویډیوګانې منل کېږي.');
      }
      final file = File(picked.path);
      final length = await file.length();
      if (length < 1) throw ApiException('ویډیو فایل خالي دی.');

      final probe = VideoPlayerController.file(file);
      await probe.initialize();
      final duration = probe.value.duration;
      await probe.dispose();
      if (duration <= Duration.zero) {
        throw ApiException('د ویډیو موده ونه لوستل شوه.');
      }

      final needsTrim = duration.inMilliseconds > maxTrimMs;
      final needsCompress = length > maxVideoBytes;
      final preparationGeneration = ++_videoPreparationGeneration;
      if (mounted) {
        setState(() {
          videoFile = picked;
          videoDuration = needsTrim ? const Duration(milliseconds: maxTrimMs) : duration;
          _videoPreparing = needsTrim || needsCompress;
          _videoPrepProgress = 0;
          error = null;
        });
      }
      if (!needsTrim && !needsCompress) {
        _videoPrepFuture = null;
        return;
      }

      final compressor = LightCompressor();
      if (mounted) setState(() => _videoCompressionInFlight = true);
      progSub = compressor.onProgressUpdated.listen((p) {
        if (mounted && preparationGeneration == _videoPreparationGeneration &&
            videoFile?.path == picked.path) {
          setState(() => _videoPrepProgress = (p / 100.0).clamp(0.0, 1.0));
        }
      });

      final quality = length > 85 * 1024 * 1024 ? VideoQuality.medium : VideoQuality.high;
      final prepFuture = () async {
        try {
          final Result res = await compressor.compressVideo(
            path: picked.path,
            videoQuality: quality,
            isMinBitrateCheckEnabled: false,
            video: Video(
              videoName: 'nawa_${DateTime.now().millisecondsSinceEpoch}.mp4',
              targetSizeMb: needsCompress ? 46 : null,
              twoPass: false,
              faststart: true,
            ),
            edit: needsTrim
                ? const VideoEdit(trimStartMs: 0, trimEndMs: maxTrimMs)
                : null,
            android: AndroidConfig(isSharedStorage: false),
            ios: IOSConfig(saveInGallery: false),
          );
          await progSub?.cancel();
          progSub = null;
          if (res is OnSuccess) {
            final stillSelected = preparationGeneration == _videoPreparationGeneration &&
                videoFile?.path == picked.path;
            if (stillSelected && mounted) {
              setState(() {
                _videoPreparing = false;
                videoFile = XFile(res.destinationPath);
                _videoPrepProgress = 1;
                error = null;
              });
            } else if (!stillSelected && res.destinationPath != picked.path) {
              try {
                final staleOutput = File(res.destinationPath);
                if (await staleOutput.exists()) await staleOutput.delete();
              } catch (_) {}
            }
            return res.destinationPath;
          } else if (res is OnFailure) {
            throw ApiException('د ویډیو کمپرس/کټ کولو تېروتنه: ${res.message}');
          }
          return picked.path;
        } catch (e) {
          await progSub?.cancel();
          progSub = null;
          if (mounted && preparationGeneration == _videoPreparationGeneration) {
            setState(() => _videoPreparing = false);
          }
          rethrow;
        } finally {
          await progSub?.cancel();
          progSub = null;
          if (mounted) setState(() => _videoCompressionInFlight = false);
        }
      }();
      _videoPrepFuture = prepFuture;
    } catch (e) {
      await progSub?.cancel();
      if (mounted) setState(() { _videoPreparing = false; error = '$e'; });
    }
  }

  Future<void> _cameraMenu() async {
    final mode = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: Text('کمره')),
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('انځور اخیستل'),
            onTap: () => Navigator.pop(ctx, 'photo')),
          ListTile(leading: const Icon(Icons.videocam_outlined), title: const Text('ویډیو اخیستل'),
            onTap: () => Navigator.pop(ctx, 'video')),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('له ګالرۍ ټاکل'),
            onTap: () => Navigator.pop(ctx, 'gallery')),
        ]),
      ),
    );
    if (mode == 'photo') {
      if (images.length >= 4 || videoFile != null || audience == 'community') return;
      try {
        if (!await AppPermissionService.request(context, Permission.camera)) {
          return;
        }
        final file = await picker.pickImage(source: ImageSource.camera, imageQuality: 78, maxWidth: 1280, maxHeight: 1280);
        if (file != null) {
          images.add(await compressImage(file));
          imageAltTexts.add('');
          if (mounted) setState(() {});
        }
      } catch (e) {
        if (mounted) showAppSnackBar(context, 'کمره ونه خلاصه شوه: $e');
      }
    } else if (mode == 'video') {
      try {
        if (!await AppPermissionService.request(context, Permission.camera)) {
          return;
        }
        if (!await AppPermissionService.request(context, Permission.microphone)) {
          return;
        }
        await _pickVideo(source: ImageSource.camera);
      } catch (e) {
        if (mounted) showAppSnackBar(context, 'کمره ونه خلاصه شوه: $e');
      }
    } else if (mode == 'gallery') {
      await _addImages();
    }
  }

  Future<void> _editImage(int index) async {
    if (index < 0 || index >= images.length) return;
    final sourceBytes = cachedPreviewBytes(images[index]);
    final source = img.decodeImage(sourceBytes);
    if (source == null) {
      showAppSnackBar(context, 'انځور لوستل کېدای نه شي.');
      return;
    }

    final alt = TextEditingController(
      text: index < imageAltTexts.length ? imageAltTexts[index] : '',
    );
    final overlayText = TextEditingController();
    var rotation = 0;
    var squareCrop = false;
    var filter = 'none';
    var brightness = 1.0;
    var contrast = 1.0;
    var drawMode = false;
    final paths = <List<Offset>>[];

    Uint8List makePreviewBytes() {
      var output = img.decodeImage(sourceBytes);
      if (output == null) return sourceBytes;
      if (squareCrop) {
        final side = output.width < output.height ? output.width : output.height;
        output = img.copyCrop(
          output,
          x: (output.width - side) ~/ 2,
          y: (output.height - side) ~/ 2,
          width: side,
          height: side,
        );
      }
      if (rotation != 0) {
        output = img.copyRotate(output, angle: rotation);
      }
      if (filter == 'gray') output = img.grayscale(output);
      if (filter == 'sepia') output = img.sepia(output);
      if (brightness != 1.0 || contrast != 1.0) {
        output = img.adjustColor(
          output,
          brightness: brightness,
          contrast: contrast,
        );
      }
      return Uint8List.fromList(img.encodeJpg(output, quality: 82));
    }

    var previewBytes = makePreviewBytes();
    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          final preview = img.decodeImage(previewBytes) ?? source;
          final maxWidth = MediaQuery.sizeOf(ctx).width - 36;
          const maxHeight = 240.0;
          final widthScale = maxWidth / preview.width;
          final heightScale = maxHeight / preview.height;
          final scale = widthScale < heightScale ? widthScale : heightScale;
          final previewSize = Size(
            preview.width * scale,
            preview.height * scale,
          );

          void updatePreview(VoidCallback change) {
            refresh(() {
              change();
              paths.clear();
              previewBytes = makePreviewBytes();
            });
          }

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * .88,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16, 8, 16, MediaQuery.viewInsetsOf(ctx).bottom + 12,
                ),
                child: Column(
                  children: [
                    const Text(
                      'د انځور سمون',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                    ),
                    const SizedBox(height: 9),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: SizedBox(
                                width: previewSize.width,
                                height: previewSize.height,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onPanStart: drawMode
                                      ? (details) => refresh(
                                            () => paths.add([details.localPosition]),
                                          )
                                      : null,
                                  onPanUpdate: drawMode
                                      ? (details) => refresh(() {
                                            if (paths.isNotEmpty) {
                                              paths.last.add(details.localPosition);
                                            }
                                          })
                                      : null,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.memory(previewBytes, fit: BoxFit.fill),
                                      CustomPaint(
                                        painter: _ImageEditorDrawingPainter(paths),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                ActionChip(
                                  avatar: const Icon(Icons.crop_square_rounded, size: 17),
                                  label: Text(squareCrop ? 'اصلي انځور' : 'مربع پرې کول'),
                                  onPressed: () => updatePreview(
                                    () => squareCrop = !squareCrop,
                                  ),
                                ),
                                ActionChip(
                                  avatar: const Icon(Icons.rotate_right_rounded, size: 17),
                                  label: const Text('څرخېدل'),
                                  onPressed: () => updatePreview(
                                    () => rotation = (rotation + 90) % 360,
                                  ),
                                ),
                                ActionChip(
                                  avatar: const Icon(Icons.undo_rounded, size: 17),
                                  label: const Text('رسم بېرته'),
                                  onPressed: paths.isEmpty
                                      ? null
                                      : () => refresh(() => paths.removeLast()),
                                ),
                                ActionChip(
                                  avatar: Icon(
                                    drawMode ? Icons.check_rounded : Icons.draw_outlined,
                                    size: 17,
                                  ),
                                  label: Text(drawMode ? 'رسم پای ته ورسوه' : 'رسم'),
                                  onPressed: () => refresh(() => drawMode = !drawMode),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            const Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text('فلټرونه',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            Wrap(
                              spacing: 7,
                              children: [
                                ChoiceChip(
                                  label: const Text('اصلي'),
                                  selected: filter == 'none',
                                  onSelected: (_) => updatePreview(() => filter = 'none'),
                                ),
                                ChoiceChip(
                                  label: const Text('تور او سپین'),
                                  selected: filter == 'gray',
                                  onSelected: (_) => updatePreview(() => filter = 'gray'),
                                ),
                                ChoiceChip(
                                  label: const Text('سېپیا'),
                                  selected: filter == 'sepia',
                                  onSelected: (_) => updatePreview(() => filter = 'sepia'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Row(children: [
                              const SizedBox(
                                width: 78,
                                child: Text('روښانتیا', style: TextStyle(fontSize: 12)),
                              ),
                              Expanded(
                                child: Slider(
                                  min: .5,
                                  max: 1.5,
                                  divisions: 20,
                                  value: brightness,
                                  onChanged: (value) => updatePreview(
                                    () => brightness = value,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 34,
                                child: Text(brightness.toStringAsFixed(1),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(fontSize: 11)),
                              ),
                            ]),
                            Row(children: [
                              const SizedBox(
                                width: 78,
                                child: Text('تضاد', style: TextStyle(fontSize: 12)),
                              ),
                              Expanded(
                                child: Slider(
                                  min: .5,
                                  max: 1.5,
                                  divisions: 20,
                                  value: contrast,
                                  onChanged: (value) => updatePreview(
                                    () => contrast = value,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 34,
                                child: Text(contrast.toStringAsFixed(1),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(fontSize: 11)),
                              ),
                            ]),
                            TextField(
                              controller: overlayText,
                              maxLength: 120,
                              decoration: InputDecoration(
                                labelText: tr('پر انځور متن ولیکئ'),
                                prefixIcon: Icon(Icons.text_fields_rounded),
                                isDense: true,
                              ),
                            ),
                            TextField(
                              controller: alt,
                              maxLength: 500,
                              decoration: InputDecoration(
                                labelText: tr('بدیل متن — د لاسرسي لپاره د انځور تشریح'),
                                prefixIcon: Icon(Icons.accessibility_new_rounded),
                                isDense: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('لغوه'),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.pop(ctx, true),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('بدلونونه وساتئ'),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (save == true && mounted) {
      try {
        var updated = img.decodeImage(previewBytes);
        if (updated == null) {
          throw const ApiException('سم شوی انځور لوستل کېدای نه شي.');
        }

        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        final imageWidth = updated.width.toDouble();
        final imageHeight = updated.height.toDouble();

        // Draw strokes recorded on the preview over the final full-resolution image.
        final strokePaint = ui.Paint()
          ..color = const ui.Color(0xFFFF3B50)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = (imageWidth * .009).clamp(2.0, 18.0).toDouble()
          ..strokeCap = ui.StrokeCap.round
          ..strokeJoin = ui.StrokeJoin.round;
        final maxWidth = MediaQuery.sizeOf(context).width - 36;
        const maxHeight = 240.0;
        final widthScale = maxWidth / updated.width;
        final heightScale = maxHeight / updated.height;
        final scale = widthScale < heightScale ? widthScale : heightScale;
        final previewWidth = imageWidth * scale;
        final previewHeight = imageHeight * scale;

        for (final path in paths) {
          if (path.length < 2) continue;
          for (var i = 1; i < path.length; i++) {
            final first = path[i - 1];
            final second = path[i];
            canvas.drawLine(
              ui.Offset(
                first.dx * imageWidth / previewWidth,
                first.dy * imageHeight / previewHeight,
              ),
              ui.Offset(
                second.dx * imageWidth / previewWidth,
                second.dy * imageHeight / previewHeight,
              ),
              strokePaint,
            );
          }
        }

        final words = overlayText.text.trim();
        if (words.isNotEmpty) {
          final painter = TextPainter(
            text: TextSpan(
              text: words,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w800,
                shadows: [
                  Shadow(color: Colors.black, blurRadius: 5, offset: Offset(1, 2)),
                ],
              ),
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            maxLines: 3,
          );
          painter.layout(maxWidth: imageWidth - 36);
          painter.paint(
            canvas,
            ui.Offset(
              imageWidth - painter.width - 18,
              imageHeight - painter.height - 22,
            ),
          );
        }

        final overlayPicture = recorder.endRecording();
        final overlayImage = await overlayPicture.toImage(updated.width, updated.height);
        final overlayData = await overlayImage.toByteData(format: ui.ImageByteFormat.png);
        if (overlayData != null) {
          final overlay = img.decodeImage(overlayData.buffer.asUint8List());
          if (overlay != null) updated = img.compositeImage(updated, overlay);
        }
        overlayImage.dispose();

        images[index] = 'data:image/jpeg;base64,'
            + base64Encode(img.encodeJpg(updated, quality: 86));
        while (imageAltTexts.length <= index) {
          imageAltTexts.add('');
        }
        imageAltTexts[index] = alt.text.trim();
        setState(() {});
        showAppSnackBar(context, 'د انځور سمون او بدیل متن تشریح خوندي شول.');
      } catch (e) {
        showAppSnackBar(context, 'انځور سم نه شو: $e');
      }
    }

    alt.dispose();
    overlayText.dispose();
  }

  Future<void> _tagPeople() async {
    final searchCtrl = TextEditingController();
    final selected = List<Map<String, dynamic>>.from(taggedPeople);
    List<dynamic> found = [];
    bool searching = false;
    Timer? tagDebounce;

    Future<void> doSearch(String raw, StateSetter setSheet) async {
      final q = raw.trim().replaceFirst(RegExp(r'^@+'), '');
      if (q.isEmpty) {
        setSheet(() {
          found = [];
          searching = false;
        });
        return;
      }
      setSheet(() => searching = true);
      try {
        final data = await widget.api.search(q, 'people');
        setSheet(() {
          found = RasanayApi.list(data['items']);
          searching = false;
        });
      } catch (_) {
        setSheet(() => searching = false);
      }
    }

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.85,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(tr('لغوه')),
                      ),
                      Text(tr('خلک ټګ کړئ'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          minimumSize: const Size(0, 34),
                        ),
                        child: Text(tr('بشپړ شو')),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: _xTimelineDivider(ctx)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('${tr('ټګ')}:', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      ...selected.map((p) => InputChip(
                        avatar: _Avatar(api: widget.api, user: p, size: 22),
                        label: Directionality(textDirection: TextDirection.ltr, child: Text(txt(p['n'], '@${txt(p['h'])}'), style: const TextStyle(fontSize: 12.5))),
                        onDeleted: () => setSheet(() => selected.removeWhere((x) => txt(x['id']) == txt(p['id']))),
                      )),
                      SizedBox(
                        width: 170,
                        child: TextField(
                          controller: searchCtrl,
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: '@${tr('نوم یا کارن نوم')}',
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onChanged: (v) {
                            tagDebounce?.cancel();
                            tagDebounce = Timer(const Duration(milliseconds: 280), () => doSearch(v, setSheet));
                          },
                          onSubmitted: (v) => doSearch(v, setSheet),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: _xTimelineDivider(ctx)),
                if (searching) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: found.isEmpty
                      ? Center(
                          child: Text(
                            searchCtrl.text.trim().isEmpty
                                ? tr('د ټګ کولو لپاره @ او نوم ولیکئ')
                                : tr('پايلې ونه موندل شوې.'),
                            style: const TextStyle(color: Colors.grey, fontSize: 13.5),
                          ),
                        )
                      : ListView.builder(
                          itemCount: found.length,
                          itemBuilder: (_, idx) {
                            final u = obj(found[idx]);
                            final uid = txt(u['id']);
                            final isSel = selected.any((x) => txt(x['id']) == uid);
                            return ListTile(
                              leading: _Avatar(api: widget.api, user: u, size: 42),
                              title: VerifiedName(
                                name: txt(u['n'], txt(u['h'])),
                                verified: yes(u['v']),
                                verifiedTier: txt(u['verified_tier'], 'blue'),
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@${txt(u['h'])}')),
                              trailing: Icon(
                                isSel ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                                color: isSel ? brand : Colors.grey,
                              ),
                              onTap: () {
                                setSheet(() {
                                  if (isSel) {
                                    selected.removeWhere((x) => txt(x['id']) == uid);
                                  } else if (selected.length < 10) {
                                    selected.add(u);
                                    searchCtrl.clear();
                                  }
                                });
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    tagDebounce?.cancel();
    searchCtrl.dispose();
    if (confirmed == true && mounted) {
      setState(() {
        taggedPeople
          ..clear()
          ..addAll(selected);
      });
    }
  }

  Widget _composerImageTile(int index) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(cachedPreviewBytes(images[index]), fit: BoxFit.cover),
          PositionedDirectional(
            top: 7,
            start: 7,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(.72),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  fa((index + 1).toString()),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: 4,
            end: 4,
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withOpacity(.68),
                foregroundColor: Colors.white,
                minimumSize: const Size(32, 32),
                padding: EdgeInsets.zero,
              ),
              onPressed: busy ? null : () => setState(() {
                images.removeAt(index);
                if (index < imageAltTexts.length) imageAltTexts.removeAt(index);
              }),
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ),
          PositionedDirectional(
            bottom: 6,
            end: 6,
            child: FilledButton.tonalIcon(
              onPressed: busy ? null : () => _editImage(index),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.black.withOpacity(.72),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                minimumSize: const Size(0, 30),
              ),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: Text(
                index < imageAltTexts.length && imageAltTexts[index].isNotEmpty
                    ? 'ALT ✓' : 'ALT +',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _composerImageGrid() {
    if (images.isEmpty) return const SizedBox.shrink();
    const gap = SizedBox(width: 8);
    if (images.length == 1) {
      return SizedBox(height: 220, child: _composerImageTile(0));
    }
    if (images.length == 2) {
      return SizedBox(
        height: 190,
        child: Row(children: [
          Expanded(child: _composerImageTile(0)),
          gap,
          Expanded(child: _composerImageTile(1)),
        ]),
      );
    }
    if (images.length == 3) {
      return SizedBox(
        height: 220,
        child: Row(children: [
          Expanded(child: _composerImageTile(0)),
          gap,
          Expanded(
            child: Column(children: [
              Expanded(child: _composerImageTile(1)),
              const SizedBox(height: 8),
              Expanded(child: _composerImageTile(2)),
            ]),
          ),
        ]),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: images.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1.15,
      ),
      itemBuilder: (_, index) => _composerImageTile(index),
    );
  }

  Future<void> _quotePicker() async {
    if (videoFile != null || audience == 'community') {
      showAppSnackBar(context, 'نقل قول یوازې د عادي متن پوسټ لپاره شونی دی.');
      return;
    }
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => _QuotePickerSheet(api: widget.api, user: widget.user),
    );
    if (selected != null && mounted) {
      setState(() => quote = selected);
    }
  }

  Future<void> _liveOptions() async {
    final mode = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.graphic_eq, color: brand),
            title: const Text('د خبرو خونه'), onTap: () => Navigator.pop(ctx, 'audio')),
          ListTile(leading: const Icon(Icons.videocam_outlined, color: Colors.red),
            title: const Text('ژوندۍ خپرونه'), onTap: () => Navigator.pop(ctx, 'video')),
        ]),
      ),
    );
    if (mode == null || !mounted) return;
    try {
      if (mode == 'audio') {
        final created = await Navigator.push<Map<String, dynamic>>(context,
          MaterialPageRoute(builder: (_) => CreateSpacePage(api: widget.api, user: widget.user)));
        if (created == null || !mounted) return;
        await Navigator.push(context, _spacePageRoute<void>(LiveSessionPage(
          api: widget.api, sessionId: txt(created['id']), me: widget.user, isHost: true)));
      } else {
        final title = text.text.trim();
        final created = await widget.api.startLiveSession(type: 'video',
          title: title.isEmpty ? 'ژوندۍ خپرونه' : title.substring(0, title.length.clamp(0, 120).toInt()));
        if (!mounted) return;
        await Navigator.push(context, _spacePageRoute<void>(LiveSessionPage(
          api: widget.api, sessionId: txt(created['id']), me: widget.user, isHost: true)));
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> _submit() async {
    if (busy) return;
    if (BackgroundPostUploader.isActive) {
      showAppSnackBar(context, 'بل پوسټ لا هم لېږل کېږي؛ د هغه تر بشپړېدو وروسته بیا هڅه وکړئ.');
      return;
    }
    final rootText = text.text.trim();
    final parts = threadParts.map((part) => part.text.trim()).where((value) => value.isNotEmpty).toList();
    if (!hasContent) return;
    final pollOptions = pollOptionControllers.map((controller) => controller.text.trim())
        .where((value) => value.isNotEmpty).toList();
    if (pollEnabled && (pollOptions.length < 2 || pollOptions.length > 4)) {
      setState(() => error = 'نظرپوښتنه باید له ۲ تر ۴ بشپړو انتخابونو ولري.');
      return;
    }
    if (pollEnabled && (images.isNotEmpty || videoFile != null || parts.isNotEmpty ||
        quote != null || audience == 'community' || scheduledAt != null)) {
      setState(() => error = 'نظرپوښتنه د عادي متن پوسټ سره وکاروئ؛ رسنۍ، لړۍ، مهال‌وېش او ټولنه جلا خپرې کړئ.');
      return;
    }
    if (rootText.length > characterLimit || parts.any((value) => value.length > characterLimit)) {
      setState(() => error = tr('د پوسټ متن له ټاکلي حد څخه اوږد دی.'));
      return;
    }
    if (audience == 'community') {
      if (communityId == null || communityId!.isEmpty) {
        setState(() => error = 'د ټولنې نوم وټاکئ.');
        return;
      }
      if (rootText.isEmpty || images.isNotEmpty || videoFile != null || parts.isNotEmpty || quote != null) {
        setState(() => error = 'د ټولنې اوسنی مسیر یوازې متن مني؛ انځور، ویډیو، نقل قول او لړۍ نه مني.');
        return;
      }
    }
    if (quote != null && (images.isNotEmpty || videoFile != null || parts.isNotEmpty || audience != 'everyone')) {
      setState(() => error = 'نقل قول د متن له یوه عادي پوسټ سره وکاروئ.');
      return;
    }
    if (videoFile != null && parts.isNotEmpty) {
      setState(() => error = 'ویډیو له څو-برخیزې لړۍ سره نه خپرېږي.');
      return;
    }
    if (scheduledAt != null && (audience != 'everyone' || quote != null || videoFile != null || parts.isNotEmpty)) {
      setState(() => error = 'مهال‌وېش اوس د عادي متن او انځور پوسټ لپاره دی؛ ټولنه، نقل قول، ویډیو او لړۍ جلا خپرې کړئ.');
      return;
    }

    final snapApi = widget.api;
    final snapScheduledAt = scheduledAt;
    final snapImages = List<String>.from(images);
    final snapReplyPolicy = replyPolicy;
    final snapLocation = locationName.isEmpty ? null : locationName;
    final snapTaggedIds = taggedPeople.map((person) => txt(person['id'])).where((id) => id.isNotEmpty).toList();
    final snapDisclosure = <String, dynamic>{
      if (paidPartnership) 'paid_partnership': true,
      if (aiGenerated) 'ai_generated': true,
    };
    final snapAlt = List<String>.from(imageAltTexts);
    final snapAudience = audience;
    final snapCommunityId = communityId;
    final snapQuoteId = quote != null ? txt(quote!['id']) : null;
    final snapVideoPath = videoFile?.path;
    final snapPrepFuture = _videoPrepFuture;
    final snapVideoDur = videoDuration?.inSeconds;
    final snapPollOptions = pollEnabled ? List<String>.from(pollOptions) : null;
    final snapPollDur = pollDurationSeconds;
    final snapParts = List<String>.from(parts);
    String? publishedPostId;

    setState(() { busy = true; error = null; });
    Future<String?> saveDraftSafely() async {
      try {
        return await _saveDraftRecord();
      } catch (_) {
        return null;
      }
    }
    final savedDraftFuture = saveDraftSafely();
    BackgroundPostUploader.startUpload((cancelToken, onProgress) async {
      if (snapScheduledAt != null) {
        onProgress(null, 'مهال‌وېش پوسټ خوندي کېږي...');
        await snapApi.schedulePost(
          text: rootText,
          images: snapImages,
          scheduledAt: snapScheduledAt,
          replyPolicy: snapReplyPolicy,
          locationName: snapLocation,
          taggedUserIds: snapTaggedIds,
          contentDisclosure: snapDisclosure,
          altText: snapAlt,
        );
      } else if (snapAudience == 'community') {
        onProgress(null, 'ټولنې ته پوسټ لېږل کېږي...');
        await snapApi.communityPost(snapCommunityId!, rootText);
      } else if (snapQuoteId != null) {
        onProgress(null, 'نقل قول لېږل کېږي...');
        final createdQuote = await snapApi.quotePost(snapQuoteId, rootText);
        publishedPostId = txt(createdQuote['id']);
      } else if (snapVideoPath != null) {
        var uploadPath = snapVideoPath;
        if (snapPrepFuture != null) {
          onProgress(null, 'ویډیو چمتو کېږي...');
          uploadPath = await snapPrepFuture;
        }
        onProgress(0.02, 'ویډیو اپلوډېږي...');
        final uploaded = await snapApi.uploadVideo(
          uploadPath,
          rootText,
          replyPolicy: snapReplyPolicy,
          durationSeconds: snapVideoDur,
          taggedUserIds: snapTaggedIds,
          cancelToken: cancelToken,
          onProgress: (sent, total) {
            if (total > 0) {
              final frac = (sent / total).clamp(0.0, 1.0);
              final pct = (frac * 100).round();
              onProgress(frac, 'ویډیو اپلوډېږي... $pct%');
            }
          },
        );
        publishedPostId = txt(uploaded['id']);
      } else {
        onProgress(null, snapImages.isNotEmpty ? 'انځورونه او پوسټ لېږل کېږي...' : 'پوسټ لېږل کېږي...');
        final created = await snapApi.createPost(
          rootText,
          snapImages,
          replyPolicy: snapReplyPolicy,
          locationName: snapLocation,
          contentDisclosure: snapDisclosure,
          altText: snapAlt,
          taggedUserIds: snapTaggedIds,
          pollOptions: snapPollOptions,
          pollDurationSeconds: snapPollDur,
        );
        final postId = txt(created['id']);
        publishedPostId = postId;
        if (postId.isNotEmpty && snapParts.isNotEmpty) {
          String? parentId;
          for (final part in snapParts) {
            final response = await snapApi.comment(postId, part, parentId: parentId);
            parentId = txt(response['id']);
          }
        }
      }
    }, onSuccess: () async {
      final savedDraftId = await savedDraftFuture;
      if (savedDraftId != null) await _removeDraftRecord(savedDraftId);

      final toastContext = RasanayNavigator.navigatorKey.currentContext;
      if (toastContext != null) {
        final postId = publishedPostId;
        void openPublishedPost() {
          if (postId == null || postId.isEmpty) return;
          final navigator = RasanayNavigator.navigatorKey.currentState;
          if (navigator == null) return;
          navigator.push(MaterialPageRoute(
            builder: (_) => PostDetailPage(
              api: snapApi,
              postId: postId,
              me: widget.user,
              onLogin: ({bool? signup}) async {},
              onProfile: (handle) {
                final clean = handle.trim().replaceFirst(RegExp(r'^@+'), '');
                if (clean.isEmpty) return;
                navigator.push(MaterialPageRoute(
                  builder: (_) => ProfilePage(
                    api: snapApi,
                    handle: clean,
                    me: widget.user,
                    onLogin: ({bool? signup}) async {},
                    onProfile: (_) {},
                  ),
                ));
              },
            ),
          ));
        }

        showAppSnackBar(
          toastContext,
          snapScheduledAt != null
              ? (AppLanguage.current == 'en' ? 'Post scheduled' : 'پوسټ مهال‌وېش شو')
              : (AppLanguage.current == 'en' ? 'Your post was sent' : 'ستا پوسټ خپور شو'),
          actionLabel: snapScheduledAt == null && publishedPostId?.isNotEmpty == true
              ? (AppLanguage.current == 'en' ? 'View post' : 'پوسټ وګورئ')
              : null,
          onAction: snapScheduledAt == null && publishedPostId?.isNotEmpty == true
              ? openPublishedPost
              : null,
        );
      }
    });
    if (mounted) Navigator.pop(context, false);
  }

  Widget _counterRing() {
    final remaining = characterLimit - text.text.runes.length;
    final color = remaining < 0 ? Colors.red
        : remaining <= 20 ? const Color(0xFFFFB020) : brand;
    final value = (text.text.runes.length / characterLimit).clamp(0.0, 1.0).toDouble();
    return SizedBox(
      width: 34, height: 34,
      child: Stack(alignment: Alignment.center, children: [
        CircularProgressIndicator(value: value, strokeWidth: 3,
          backgroundColor: Theme.of(context).dividerColor,
          valueColor: AlwaysStoppedAnimation<Color>(color)),
        if (remaining < 0)
          Text('-' + localizeDigits((-remaining).toString()),
            style: const TextStyle(color: Colors.red, fontSize: 8, fontWeight: FontWeight.w800))
        else
          Icon(Icons.circle, size: 6, color: color),
      ]),
    );
  }

  Widget _suggestionList() {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 5),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(14)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: suggestions.map((item) {
          if (suggestionKind == 'hashtags') {
            final tag = txt(item['tag']);
            return ListTile(dense: true, leading: const Icon(Icons.tag, color: verifiedBlue),
              title: Text('#' + tag, textDirection: TextDirection.ltr),
              subtitle: Text(shortCount(item['uses']) + ' کارونې'),
              onTap: () => _applySuggestion(item));
          }
          return ListTile(dense: true,
            leading: _Avatar(api: widget.api, user: item, size: 34),
            title: VerifiedName.fromUser(item, overflow: TextOverflow.ellipsis),
            subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(item['h']))),
            onTap: () => _applySuggestion(item));
        }).toList()),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      bottom: busy ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2)) : null,
      leading: IconButton(
        tooltip: tr('بېرته'),
        onPressed: busy ? null : _closeComposer,
        icon: const Icon(Icons.close_rounded),
      ),
      actions: [
        TextButton(
          onPressed: draftsBusy || busy ? null : _openDrafts,
          child: draftsBusy
              ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('پېش‌لیکونه', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: FilledButton(
            onPressed: busy || !hasContent ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: brand,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: const StadiumBorder(),
            ),
            child: Text(
              busy ? 'خپرېږي...' : threadParts.isEmpty ? 'پوسټ کول' : 'ټول پوسټ کول',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        children: [
          if (_videoPreparing) Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: brand.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: brand.withOpacity(0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${tr('ویډیو د ۲:۲۰ او ۵۰ MB معیار ته چمتو کېږي... ')}${(_videoPrepProgress * 100).round()}٪',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: _videoPrepProgress > 0 ? _videoPrepProgress : null),
                ],
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _Avatar(api: widget.api, user: widget.user, size: 40),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        InkWell(
                          onTap: busy ? null : _pickAudience,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              border: Border.all(color: brand.withOpacity(.55)),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  audience == 'community' ? txt(communityName, 'زما ټولنې') : 'هر څوک',
                                  style: const TextStyle(color: brand, fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(width: 2),
                                const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: brand),
                              ],
                            ),
                          ),
                        ),

                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: text,
                      autofocus: true,
                      maxLength: characterLimit,
                      minLines: 4,
                      maxLines: 14,
                      enabled: !busy,
                      onChanged: _onTextChanged,
                      style: const TextStyle(fontSize: 17, height: 1.45),
                      decoration: InputDecoration(
                        hintText: tr('څه پېښېږي؟'),
                        border: InputBorder.none,
                        counterText: '',
                        isCollapsed: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          _suggestionList(),
          _composerLinkPreviewCard(),
          if (pollEnabled)
            Card(
              margin: const EdgeInsets.only(top: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('نظرپوښتنه', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ...List.generate(pollOptionControllers.length, (index) => Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: TextField(
                      controller: pollOptionControllers[index],
                      maxLength: 80,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: '${tr('انتخاب')} ${index + 1}',
                        counterText: '',
                        border: const OutlineInputBorder(),
                        suffixIcon: pollOptionControllers.length > 2
                          ? IconButton(
                              tooltip: tr('انتخاب لرې کول'),
                              onPressed: busy ? null : () => setState(() {
                                pollOptionControllers.removeAt(index).dispose();
                              }),
                              icon: const Icon(Icons.close_rounded),
                            ) : null,
                      ),
                    ),
                  )),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: busy || pollOptionControllers.length >= 4 ? null : () => setState(() {
                        pollOptionControllers.add(TextEditingController());
                      }),
                      icon: const Icon(Icons.add),
                      label: const Text('بل انتخاب'),
                    ),
                  ),
                  DropdownButtonFormField<int>(
                    value: pollDurationSeconds,
                    decoration: InputDecoration(
                      labelText: tr('د نظرپوښتنې موده'),
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 3600, child: Text('۱ ساعت')),
                      DropdownMenuItem(value: 86400, child: Text('۱ ورځ')),
                      DropdownMenuItem(value: 259200, child: Text('۳ ورځې')),
                      DropdownMenuItem(value: 604800, child: Text('۷ ورځې')),
                    ],
                    onChanged: busy ? null : (value) {
                      if (value != null) setState(() => pollDurationSeconds = value);
                    },
                  ),
                ]),
              ),
            ),

          if (scheduledAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                const Icon(Icons.schedule_outlined, size: 15, color: verifiedBlue),
                const SizedBox(width: 5),
                Expanded(child: Text(_scheduledDateLabel(scheduledAt!), style: const TextStyle(fontSize: 13))),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: busy ? null : () => setState(() => scheduledAt = null),
                  icon: const Icon(Icons.close, size: 16),
                ),
              ]),
            ),
          if (locationName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                const Icon(Icons.location_on_outlined, size: 15, color: verifiedBlue),
                const SizedBox(width: 4),
                Expanded(child: Text(locationName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: tr('ځای لرې کول'),
                  onPressed: busy ? null : () => setState(() => locationName = ''),
                  icon: const Icon(Icons.close, size: 16),
                ),
              ]),
            ),
          if (quote != null)
            Stack(children: [
              _QuoteCard(
                api: widget.api,
                quote: quote!,
                onProfile: (handle) {
                  if (handle.isEmpty) return;
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => ProfilePage(
                      api: widget.api,
                      handle: handle,
                      me: widget.user,
                      onLogin: ({bool? signup}) async {},
                      onProfile: (_) {},
                    ),
                  ));
                },
                autoPlayOnWifi: false,
              ),
              PositionedDirectional(
                top: 12,
                end: 3,
                child: Material(
                  color: Theme.of(context).colorScheme.surface.withOpacity(.92),
                  shape: const CircleBorder(),
                  child: IconButton(
                    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: busy ? null : () => setState(() => quote = null),
                  ),
                ),
              ),
            ]),
          ...List.generate(threadParts.length, (index) => Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, top: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 40, child: Column(children: [
                _Avatar(api: widget.api, user: widget.user, size: 32),
                Container(width: 2, height: 60, margin: const EdgeInsets.only(top: 3), color: brand.withOpacity(.35)),
              ])),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextField(controller: threadParts[index], minLines: 2, maxLines: 7,
                  maxLength: characterLimit, enabled: !busy,
                  decoration: InputDecoration(hintText: tr('بل پوسټ اضافه کړئ...'), border: InputBorder.none, counterText: '')),
                Align(alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(onPressed: busy ? null : () => _removeThreadPart(index),
                    icon: const Icon(Icons.close, size: 16), label: const Text('لرې کول'))),
              ])),
            ]),
          )),
          if (images.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _composerImageGrid(),
            ),
          if (taggedPeople.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: taggedPeople.map((person) => InputChip(
                  avatar: _Avatar(api: widget.api, user: person, size: 22),
                  label: Directionality(textDirection: TextDirection.ltr, child: Text('@${txt(person['h'], txt(person['handle']))}')),
                  onDeleted: busy ? null : () => setState(() {
                    taggedPeople.removeWhere(
                      (item) => txt(item['id']) == txt(person['id']),
                    );
                  }),
                )).toList(),
              ),
            ),
          if (videoFile != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: VideoPostPlayer(filePath: videoFile!.path),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withOpacity(0.68),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(32, 32),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: busy ? null : () => setState(() {
                        _videoPreparationGeneration++;
                        _videoPrepFuture = null;
                        _videoPreparing = false;
                        _videoPrepProgress = 0;
                        videoFile = null;
                        videoDuration = null;
                        error = null;
                      }),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ),
                  if (videoDuration != null)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(.78),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          '${videoDuration!.inMinutes}:${(videoDuration!.inSeconds % 60).toString().padLeft(2, '0')}',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: busy ? null : _tagPeople,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, size: 18, color: verifiedBlue),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        taggedPeople.isEmpty
                            ? tr('خلک ټګ کړئ')
                            : taggedPeople.length == 1
                                ? txt(taggedPeople.first['n'], '@${txt(taggedPeople.first['h'])}')
                                : '${txt(taggedPeople.first['n'], '@${txt(taggedPeople.first['h'])}')} ${tr('او')} ${taggedPeople.length - 1} ${tr('نور')}',
                        style: const TextStyle(color: verifiedBlue, fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (error != null)
            Padding(padding: const EdgeInsets.only(top: 10),
              child: Text(error!, softWrap: true, style: const TextStyle(color: Colors.red))),
        ],
      ),
    ),
    bottomNavigationBar: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: _xTimelineBackground(context),
            border: Border(top: BorderSide(color: _xTimelineDivider(context), width: .6)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: busy ? null : _pickReplyPolicy,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.public_outlined, size: 16, color: verifiedBlue),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  replyPolicy == 'everyone'
                                      ? 'هر څوک ځواب ورکولی شي'
                                      : replyPolicy == 'following'
                                          ? 'تعقیب شوي حسابونه'
                                          : replyPolicy == 'verified'
                                              ? 'تایید شوي حسابونه'
                                              : 'یاد شوي حسابونه',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: verifiedBlue, fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('بېرته ګرځول'),
                      onPressed: undoStack.isEmpty || busy ? null : _undo,
                      icon: Icon(Icons.undo_rounded, size: 20, color: undoStack.isEmpty ? Colors.grey.withOpacity(0.45) : verifiedBlue),
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      tooltip: tr('بیا راوستل'),
                      onPressed: redoStack.isEmpty || busy ? null : _redo,
                      icon: Icon(Icons.redo_rounded, size: 20, color: redoStack.isEmpty ? Colors.grey.withOpacity(0.45) : verifiedBlue),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: _xTimelineDivider(context)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: tr('انځورونه زیاتول'),
                              onPressed: busy || images.length >= 4 || videoFile != null ||
                                  audience == 'community' || quote != null ? null : _addImages,
                              icon: const Icon(Icons.image_outlined, color: verifiedBlue, size: 22),
                            ),
                            IconButton(
                              tooltip: tr('GIF'),
                              onPressed: busy || images.length >= 4 || videoFile != null ||
                                  audience == 'community' || quote != null ? null : _addImages,
                              icon: const Icon(Icons.gif_box_outlined, color: verifiedBlue, size: 22),
                            ),
                            IconButton(
                              tooltip: tr('نظرپوښتنه'),
                              onPressed: busy || images.isNotEmpty || videoFile != null ||
                                  threadParts.isNotEmpty || quote != null || audience == 'community'
                                  ? null : () => setState(() => pollEnabled = !pollEnabled),
                              icon: Icon(Icons.poll_outlined, color: pollEnabled ? brand : verifiedBlue, size: 22),
                            ),
                            IconButton(
                              tooltip: tr('ویډیو'),
                              onPressed: busy || images.isNotEmpty || videoFile != null ||
                                  threadParts.isNotEmpty || quote != null || audience == 'community'
                                  ? null : () => _pickVideo(source: ImageSource.gallery),
                              icon: const Icon(Icons.video_library_outlined, color: verifiedBlue, size: 22),
                            ),
                            IconButton(
                              tooltip: tr('کمره'),
                              onPressed: busy || images.length >= 4 || audience == 'community' || quote != null
                                  ? null : _cameraMenu,
                              icon: const Icon(Icons.camera_alt_outlined, color: verifiedBlue, size: 22),
                            ),
                            IconButton(
                              tooltip: tr('Live'),
                              onPressed: busy ? null : () async {
                                final pick = await showModalBottomSheet<String>(
                                  context: context,
                                  showDragHandle: true,
                                  backgroundColor: _xTimelineBackground(context),
                                  builder: (ctx) => SafeArea(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const ListTile(
                                          title: Text('Live', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                                        ),
                                        ListTile(
                                          leading: const Icon(Icons.spatial_audio_off_outlined),
                                          title: const Text('د خبرو خونه پیلول (Space)'),
                                          onTap: () => Navigator.pop(ctx, 'space'),
                                        ),
                                        ListTile(
                                          leading: const Icon(Icons.videocam_outlined),
                                          title: const Text('ژوندۍ خپرونه پیلول'),
                                          onTap: () => Navigator.pop(ctx, 'live'),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                                if (!mounted || pick == null) return;
                                if (pick == 'space') {
                                  await Navigator.push(context, MaterialPageRoute(
                                    builder: (_) => CreateSpacePage(api: widget.api, user: widget.user),
                                  ));
                                } else if (pick == 'live') {
                                  await Navigator.push(context, MaterialPageRoute(
                                    builder: (_) => LiveSessionsPage(api: widget.api, me: widget.user),
                                  ));
                                }
                              },
                              icon: const Icon(Icons.live_tv_outlined, color: verifiedBlue, size: 22),
                            ),
                            IconButton(
                              tooltip: tr('مهال‌وېش'),
                              onPressed: busy ? null : _pickScheduledTime,
                              icon: const Icon(Icons.calendar_today_outlined, color: verifiedBlue, size: 20),
                            ),
                            IconButton(
                              tooltip: tr('ځای'),
                              onPressed: busy ? null : _setLocation,
                              icon: const Icon(Icons.location_on_outlined, color: verifiedBlue, size: 21),
                            ),
                            IconButton(
                              tooltip: tr('نقل قول'),
                              onPressed: busy ? null : _quotePicker,
                              icon: const Icon(Icons.format_quote_rounded, color: verifiedBlue, size: 21),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _counterRing(),
                    IconButton(
                      tooltip: tr('د لړۍ بله برخه زیاتول'),
                      onPressed: busy || audience == 'community' || quote != null || videoFile != null
                          ? null : () => setState(() => threadParts.add(TextEditingController())),
                      icon: const Icon(Icons.add_circle_outline_rounded, color: verifiedBlue, size: 22),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    suggestionTimer?.cancel();
    _composerPreviewTimer?.cancel();
    text.dispose();
    for (final controller in pollOptionControllers) { controller.dispose(); }
    for (final part in threadParts) {
      part.dispose();
    }
    super.dispose();
  }
}

class _QuotePickerSheet extends StatefulWidget {
  const _QuotePickerSheet({required this.api, required this.user});
  final RasanayApi api;
  final Map<String, dynamic> user;

  @override
  State<_QuotePickerSheet> createState() => _QuotePickerSheetState();
}

class _QuotePickerSheetState extends State<_QuotePickerSheet> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final Map<String, List<dynamic>> _cache = {};
  final Set<String> _loading = {};
  final Map<String, String> _errors = {};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) _loadTab(_tabKey(_tabs.index));
    });
    _loadTab('bookmarks');
  }

  String _tabKey(int idx) => idx == 0 ? 'bookmarks' : (idx == 1 ? 'likes' : 'posts');

  Future<void> _loadTab(String key) async {
    if (_cache.containsKey(key) || _loading.contains(key)) return;
    setState(() {
      _loading.add(key);
      _errors.remove(key);
    });
    try {
      final list = key == 'bookmarks'
          ? await widget.api.bookmarks()
          : RasanayApi.list((await widget.api.profileTab(txt(widget.user['h']), key))['items']);
      if (mounted) {
        setState(() {
          _cache[key] = list;
          _loading.remove(key);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading.remove(key);
          _errors[key] = '$e';
        });
      }
    }
  }

  Widget _buildList(String key) {
    if (_loading.contains(key) && !_cache.containsKey(key)) {
      return const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2));
    }
    if (_errors.containsKey(key) && !_cache.containsKey(key)) {
      return Center(
        child: TextButton(
          onPressed: () => _loadTab(key),
          child: Text(tr('بیا هڅه')),
        ),
      );
    }
    final items = _cache[key] ?? const [];
    if (items.isEmpty) {
      return Center(child: Text(tr('پوسټونه ونه موندل شول.')));
    }
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => Divider(height: 1, color: _xTimelineDivider(context)),
      itemBuilder: (ctx, i) {
        final post = obj(items[i]);
        final author = obj(post['user']);
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: _Avatar(api: widget.api, user: author, size: 42),
          title: Row(
            children: [
              Flexible(
                child: VerifiedName(
                  name: txt(author['n'], txt(author['h'])),
                  verified: yes(author['v']),
                  verifiedTier: txt(author['verified_tier'], 'blue'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '@${txt(author['h'])}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              txt(post['text'], txt(post['video']).isNotEmpty ? tr('ویډیو پوسټ') : tr('انځوریز پوسټ')),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          onTap: () => Navigator.pop(context, post),
        );
      },
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      tr('د نقل قول لپاره یو پوسټ وټاکئ'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabs,
              indicatorColor: brand,
              tabs: [
                Tab(icon: const Icon(Icons.bookmark_outline, size: 20), text: tr('خوندي شوي')),
                Tab(icon: const Icon(Icons.favorite_border, size: 20), text: tr('خوښ شوي')),
                Tab(icon: const Icon(Icons.person_outline, size: 20), text: tr('ستاسو پوسټونه')),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _buildList('bookmarks'),
                  _buildList('likes'),
                  _buildList('posts'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PostDetailPage extends StatefulWidget {
  const PostDetailPage({
    super.key, required this.api, required this.postId, required this.me,
    required this.onLogin, required this.onProfile,
  });
  final RasanayApi api;
  final String postId;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;
  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  int _epoch = 0;
  final reply = TextEditingController();
  final FocusNode _replyFocus = FocusNode();
  bool _replyFocused = false;
  String? _replyImageDataUrl;
  Map<String, dynamic>? post;
  List<Map<String, dynamic>> comments = [];
  bool loading = true, sending = false, loadingMore = false, more = false;
  String? error;
  String? cursor;
  String? replyParentId;
  String? replyParentHandle;
  String commentSort = 'relevant';
  List<Map<String, dynamic>> discoverPosts = [];
  String sponsorFollowLabel = 'تعقیب کړئ';
  bool sponsorFollowBusy = false;
  bool sponsorFollowAvailable = false;

  @override
  void initState() {
    super.initState();
    _replyFocus.addListener(() {
      if (mounted && _replyFocused != _replyFocus.hasFocus) {
        setState(() => _replyFocused = _replyFocus.hasFocus);
      }
    });
    _epoch = widget.api.swrEpoch;
    final c = widget.api.swr['post:${widget.postId}'];
    final seed = widget.api.swr['seed:${widget.postId}'];
    if (c != null) {
      post = c[0]; comments = c[1]; cursor = c[2]; more = c[3]; loading = false;
    } else if (seed != null) {
      post = Map<String, dynamic>.from(seed); loading = false;
    }

    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.api.postDetail(widget.postId);
      if (!mounted) return;
      final loadedPost = obj(data['post']);
      final rawReplies = data['replies'];
      final Map<String, dynamic> page = rawReplies is List
          ? <String, dynamic>{
              'items': rawReplies,
              'next_cursor': data['comments_next_cursor'],
              'has_more': data['comments_has_more'],
            }
          : await widget.api.comments(widget.postId);
      if (!mounted) return;
      setState(() {
        post = loadedPost;
        comments = RasanayApi.list(page['items']).map(obj).toList();
        cursor = page['next_cursor']?.toString();
        more = yes(page['has_more']);
        loading = false;
        error = null;
      });
      if (txt(loadedPost['id']).startsWith('ad-')) {
        final sponsorHandle = txt(obj(loadedPost['user'])['h']);
        if (sponsorHandle.isNotEmpty) {
          unawaited(() async {
            try {
              final sponsorProfile = await widget.api.profile(sponsorHandle);
              if (!mounted) return;
              setState(() {
                sponsorFollowLabel = yes(sponsorProfile['following'])
                    ? 'تعقیب شوی'
                    : yes(sponsorProfile['requested']) ? 'غوښتنه لېږل شوې' : 'تعقیب کړئ';
                sponsorFollowAvailable = true;
              });
            } catch (_) {}
          }());
        }
      }
      unawaited(() async {
        try {
          final fy = await widget.api.feed(tab: 'fy');
          final rel = RasanayApi.list(fy['items'])
              .map(obj)
              .where((p) => txt(p['id']) != widget.postId && !txt(p['id']).startsWith('ad-'))
              .take(4)
              .toList();
          if (mounted) setState(() => discoverPosts = rel);
        } catch (_) {}
      }());
    } catch (e) {
      if (mounted) setState(() { loading = false; error = '$e'; });
    }
  }

  DateTime? _commentDate(Map<String, dynamic> value) {
    final raw = value['t'];
    if (raw is int || raw is double) {
      final stamp = numOf(raw);
      if (stamp <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(stamp > 9999999999 ? stamp : stamp * 1000);
    }
    return DateTime.tryParse(txt(raw));
  }

  String _postTimestampLine(Map<String, dynamic> value) {
    final raw = value['t'] ?? value['created_at'];
    DateTime? date;
    if (raw is int || raw is double) {
      final stamp = numOf(raw);
      if (stamp > 0) {
        date = DateTime.fromMillisecondsSinceEpoch(stamp > 9999999999 ? stamp : stamp * 1000).toLocal();
      }
    } else {
      date = DateTime.tryParse(txt(raw))?.toLocal();
    }
    final views = '${shortCount(value['views'])} ${tr('بازدید')}';
    if (date == null) return '${relativeTime(raw)} · $views';
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final clock = fa('$hour:${date.minute.toString().padLeft(2, '0')}');
    final period = date.hour >= 12 ? 'ب.ظ.' : 'ق.ظ.';
    return '$clock $period · ${formatCalendarDate(date)} · $views';
  }

  Future<void> loadMoreComments() async {
    if (!more || loadingMore || cursor == null) return;
    setState(() => loadingMore = true);
    try {
      final page = await widget.api.comments(widget.postId, cursor: cursor);
      if (mounted) setState(() {
        comments.addAll(RasanayApi.list(page['items']).map(obj));
        cursor = page['next_cursor']?.toString();
        more = yes(page['has_more']);
        loadingMore = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => loadingMore = false);
        showAppSnackBar(context, '$e');
      }
    }
  }

  Future<void> _pickReplyImage({ImageSource source = ImageSource.gallery}) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 78,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final dataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      if (mounted) {
        setState(() => _replyImageDataUrl = dataUrl);
        _replyFocus.requestFocus();
      }
    } catch (_) {}
  }

  Future<void> _openExpandedReplyComposer() async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    final targetHandle = replyParentHandle ?? txt(obj(post?['user'])['h']);
    final targetText = replyParentId != null
        ? txt(comments.firstWhere((c) => txt(c['id']) == replyParentId, orElse: () => {})['text'])
        : txt(post?['text']);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                      FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          unawaited(sendReply());
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1D9BF0),
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        ),
                        child: Text(tr('ځواب'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      if (targetHandle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${tr('د @')}$targetHandle${tr(' تبصرې ته ځواب')}',
                                style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 13),
                              ),
                              if (targetText.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  targetText,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(ctx).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Avatar(api: widget.api, user: widget.me!, size: 36),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: reply,
                              autofocus: true,
                              maxLines: null,
                              minLines: 3,
                              maxLength: 280,
                              onChanged: (_) => setSheet(() {}),
                              decoration: InputDecoration(
                                hintText: tr('خپل ځواب ولیکئ'),
                                border: InputBorder.none,
                                counterText: '',
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_replyImageDataUrl != null) ...[
                        const SizedBox(height: 10),
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.memory(
                                base64Decode(_replyImageDataUrl!.split(',').last),
                                height: 180,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            PositionedDirectional(
                              top: 6,
                              end: 6,
                              child: InkWell(
                                onTap: () {
                                  setState(() => _replyImageDataUrl = null);
                                  setSheet(() {});
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, size: 16, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: tr('انځور'),
                        onPressed: () async {
                          await _pickReplyImage();
                          if (ctx.mounted) setSheet(() {});
                        },
                        icon: const Icon(Icons.image_outlined, color: Color(0xFF1D9BF0)),
                      ),
                      IconButton(
                        tooltip: tr('کمره'),
                        onPressed: () async {
                          await _pickReplyImage(source: ImageSource.camera);
                          if (ctx.mounted) setSheet(() {});
                        },
                        icon: const Icon(Icons.camera_alt_outlined, color: Color(0xFF1D9BF0)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> sendReply() async {
    if (widget.me == null) { await widget.onLogin(); return; }
    if (sending) return;
    final textBody = reply.text.trim();
    final imgData = _replyImageDataUrl;
    if (textBody.isEmpty && imgData == null) return;
    final parentId = replyParentId;
    final parentHandle = replyParentHandle;
    final tempId = 'tmp-${DateTime.now().millisecondsSinceEpoch}';
    final optimistic = <String, dynamic>{
      'id': tempId,
      'parent_id': parentId,
      'text': textBody,
      if (imgData != null) 'img': imgData,
      't': DateTime.now().millisecondsSinceEpoch,
      'edited': false,
      'mine': true,
      'likes': 0,
      'liked': false,
      'rts': 0,
      'rted': false,
      'replies_count': 0,
      'views': 1,
      'user': Map<String, dynamic>.from(widget.me!),
    };
    reply.clear();
    _replyFocus.unfocus();
    setState(() {
      sending = true;
      replyParentId = null;
      replyParentHandle = null;
      _replyImageDataUrl = null;
      comments.insert(0, optimistic);
      if (post != null) post!['cm'] = numOf(post!['cm']) + 1;
    });
    try {
      final res = await widget.api.comment(
        widget.postId,
        textBody,
        parentId: parentId,
        img: imgData,
      );
      if (!mounted) return;
      final realId = txt(res['id']);
      final realImg = txt(res['img']);
      if (realId.isNotEmpty) {
        setState(() {
          final idx = comments.indexWhere((c) => txt(c['id']) == tempId);
          if (idx != -1) {
            comments[idx] = {
              ...comments[idx],
              'id': realId,
              if (realImg.isNotEmpty) 'img': realImg,
            };
          }
        });
      }
      showAppSnackBar(
        context,
        AppLanguage.current == 'en' ? 'Your reply was sent' : 'ځواب مو ولېږه',
        actionLabel: AppLanguage.current == 'en' ? 'View post' : 'پوسټ وګورئ',
        onAction: () => unawaited(load()),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        comments.removeWhere((c) => txt(c['id']) == tempId);
        if (post != null) post!['cm'] = (numOf(post!['cm']) - 1).clamp(0, 999999999);
        reply.text = textBody;
        replyParentId = parentId;
        replyParentHandle = parentHandle;
        _replyImageDataUrl = imgData;
      });
      showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _followSponsoredAccount() async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    if (!sponsorFollowAvailable || sponsorFollowBusy || sponsorFollowLabel != 'تعقیب کړئ') return;
    final targetId = txt(obj(post?['user'])['id']);
    if (targetId.isEmpty) return;
    unawaited(HapticFeedback.selectionClick());
    final prevLabel = sponsorFollowLabel;
    setState(() {
      sponsorFollowBusy = true;
      sponsorFollowLabel = 'تعقیب شوی';
    });
    try {
      final response = obj(await widget.api.follow(targetId));
      if (!mounted) return;
      final requested = txt(response['status']) == 'requested';
      if (requested) {
        setState(() => sponsorFollowLabel = 'غوښتنه لېږل شوې');
        showAppSnackBar(context, 'د تعقیب غوښتنه واستول شوه.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => sponsorFollowLabel = prevLabel);
        showAppSnackBar(context, '$e');
      }
    } finally {
      if (mounted) setState(() => sponsorFollowBusy = false);
    }
  }
  void startReply(String id, String handle) {
    setState(() {
      replyParentId = id;
      replyParentHandle = handle;
    });
    _replyFocus.requestFocus();
  }

  Future<void> _reactComment(String id, String kind) async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    final idx = comments.indexWhere((c) => txt(c['id']) == id);
    if (idx == -1) return;
    unawaited(HapticFeedback.selectionClick());
    final before = Map<String, dynamic>.from(comments[idx]);
    final next = Map<String, dynamic>.from(before);
    if (kind == 'rt') {
      final was = yes(next['rted']);
      next['rted'] = !was;
      next['rts'] = (numOf(next['rts']) + (was ? -1 : 1)).clamp(0, 999999999);
    } else {
      final was = yes(next['liked']);
      next['liked'] = !was;
      next['likes'] = (numOf(next['likes']) + (was ? -1 : 1)).clamp(0, 999999999);
    }
    setState(() => comments[idx] = next);
    try {
      final res = await widget.api.reactComment(id, kind);
      if (!mounted) return;
      final curIdx = comments.indexWhere((c) => txt(c['id']) == id);
      if (curIdx != -1) {
        final merged = Map<String, dynamic>.from(comments[curIdx]);
        merged['likes'] = res['likes'] ?? merged['likes'];
        merged['liked'] = res['liked'] ?? merged['liked'];
        merged['rts'] = res['rts'] ?? merged['rts'];
        merged['rted'] = res['rted'] ?? merged['rted'];
        setState(() => comments[curIdx] = merged);
      }
    } catch (e) {
      if (!mounted) return;
      final curIdx = comments.indexWhere((c) => txt(c['id']) == id);
      if (curIdx != -1) setState(() => comments[curIdx] = before);
      showAppSnackBar(context, '$e');
    }
  }

  Future<void> _reportComment(String id) async {
    const reasons = {
      'spam': 'سپم',
      'harassment': 'ځورونه',
      'hate': 'کرکه',
      'violence': 'تاوتریخوالی',
      'profanity': 'بدې کلمې',
    'nsfw': 'فحشا / نامناسب انځور',
    'child_safety': 'د ماشومانو خوندیتوب',
      'other': 'نور',
    };
    var reason = 'other';
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: const Text('د تبصرې راپور'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: reason,
            items: reasons.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (v) => update(() => reason = v ?? 'other'),
          ),
          TextField(controller: note, maxLength: 500, maxLines: 3,
            decoration: InputDecoration(labelText: tr('یادونه (اختیاري)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('راپور ولېږئ')),
        ],
      )),
    );
    if (ok == true) {
      try {
        await widget.api.report('comment', id, reason, note.text.trim());
        if (mounted) showAppSnackBar(context, 'راپور ثبت شو.');
      } catch (e) {
        if (mounted) showAppSnackBar(context, '$e');
      }
    }
    note.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: _xTimelineBackground(context),
        body: const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)),
      );
    }
    if (error != null) {
      return Scaffold(
        backgroundColor: _xTimelineBackground(context),
        appBar: AppBar(
          backgroundColor: _xTimelineBackground(context),
          surfaceTintColor: Colors.transparent,
        ),
        body: _ErrorPanel(message: error!, retry: load),
      );
    }
    final displayedComments = List<Map<String, dynamic>>.from(comments);
    if (commentSort == 'newest') {
      displayedComments.sort((a, b) =>
        (_commentDate(b)?.millisecondsSinceEpoch ?? 0).compareTo(_commentDate(a)?.millisecondsSinceEpoch ?? 0));
    } else if (commentSort == 'oldest') {
      displayedComments.sort((a, b) =>
        (_commentDate(a)?.millisecondsSinceEpoch ?? 0).compareTo(_commentDate(b)?.millisecondsSinceEpoch ?? 0));
    }

    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      appBar: AppBar(
        backgroundColor: _xTimelineBackground(context),
        surfaceTintColor: Colors.transparent,
        title: const Text('پوسټ'),
        actions: [
          if (post != null)
            IconButton(
              tooltip: tr('د پوسټ لینک شریکول'),
              onPressed: () => Share.share(nawaPostShareUrl(post!['id'])),
              icon: const Icon(Icons.share_outlined),
            ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(children: [
            if (post != null) ...[
              if (txt(post!['id']).startsWith('ad-'))
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 5),
                  child: Row(children: [
                    const Expanded(child: Text('سپانسر شوی پوسټ',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                    FilledButton(
                      onPressed: !sponsorFollowAvailable || sponsorFollowBusy || sponsorFollowLabel != 'تعقیب کړئ'
                          ? null : _followSponsoredAccount,
                      style: FilledButton.styleFrom(
                        backgroundColor: brand, foregroundColor: Colors.white,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                        shape: const StadiumBorder(),
                      ),
                      child: sponsorFollowBusy
                          ? const SizedBox(width: 15, height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(sponsorFollowLabel),
                    ),
                  ]),
                ),
              if (txt(post!['id']).startsWith('ad-') &&
                  txt(post!['reply_policy'], 'everyone').toLowerCase() != 'everyone')
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 14, 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF171717) : const Color(0xFFF2F4F5),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text('یوازې ټاکل شوي حسابونه ځواب ورکولی شي',
                      softWrap: true,
                      style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
                  ),
                ),
              PostCard(
                api: widget.api,
                post: post!,
                me: widget.me,
                onLogin: widget.onLogin,
                onProfile: widget.onProfile,
                onOpen: () {},
                onUpdated: (v) => setState(() => post = v),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(15, 3, 15, 12),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      _postTimestampLine(post!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                    ),
                  ),
                ]),
              ),
              Divider(height: 1, color: _xTimelineDivider(context)),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 12, 7),
              child: Row(children: [
                const Expanded(child: Text('تبصرې او ځوابونه',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17))),
                PopupMenuButton<String>(
                  tooltip: tr('د ځوابونو ترتیب'),
                  initialValue: commentSort,
                  onSelected: (value) => setState(() => commentSort = value),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'relevant', child: Text('اړوند')),
                    PopupMenuItem(value: 'newest', child: Text('نوي لومړی')),
                    PopupMenuItem(value: 'oldest', child: Text('زاړه لومړی')),
                  ],
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(commentSort == 'newest' ? 'نوي' : commentSort == 'oldest' ? 'زاړه' : 'اړوند',
                      style: Theme.of(context).textTheme.bodySmall),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                  ]),
                ),
              ]),
            ),
            ...displayedComments.map((c) => _CommentTile(
              api: widget.api,
              postId: widget.postId,
              comment: c,
              me: widget.me,
              onProfile: widget.onProfile,
              onReply: startReply,
              onLike: (id) => _reactComment(id, 'like'),
              onRepost: (id) => _reactComment(id, 'rt'),
              onReport: (id) => _reportComment(id),
              onDelete: (id) async {
                final idx = comments.indexWhere((c) => txt(c['id']) == id);
                final backup = idx != -1 ? Map<String, dynamic>.from(comments[idx]) : null;
                setState(() {
                  comments.removeWhere((c) => txt(c['id']) == id);
                  if (post != null) post!['cm'] = (numOf(post!['cm']) - 1).clamp(0, 999999999);
                });
                try {
                  await widget.api.deleteComment(id);
                } catch (e) {
                  if (mounted && backup != null) {
                    setState(() {
                      comments.insert(idx.clamp(0, comments.length), backup);
                      if (post != null) post!['cm'] = numOf(post!['cm']) + 1;
                    });
                    showAppSnackBar(context, '$e');
                  }
                }
              },
            )),
            if (more)
              Center(
                child: TextButton(
                  onPressed: loadingMore ? null : loadMoreComments,
                  child: loadingMore
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('نورې تبصرې'),
                ),
              ),
            if (discoverPosts.isNotEmpty) ...[
              Divider(height: 24, color: _xTimelineDivider(context)),
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 4, 15, 8),
                child: Text(
                  tr('نور وپلټئ'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
              ),
              ...discoverPosts.map((dp) => PostCard(
                api: widget.api,
                post: dp,
                me: widget.me,
                onLogin: widget.onLogin,
                onProfile: widget.onProfile,
                onOpen: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => PostDetailPage(
                    api: widget.api,
                    postId: txt(dp['id']),
                    me: widget.me,
                    onLogin: widget.onLogin,
                    onProfile: widget.onProfile,
                  ),
                )),
                onUpdated: (v) => setState(() {
                  final idx = discoverPosts.indexWhere((x) => txt(x['id']) == txt(v['id']));
                  if (idx != -1) discoverPosts[idx] = v;
                }),
              )),
            ],
          ]),
        ),
        if (widget.me == null)
          SafeArea(child: TextButton(
            onPressed: () => widget.onLogin(),
            child: const Text('د تبصرې لپاره ننوځئ'),
          ))
        else
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: _xTimelineBackground(context),
                border: Border(top: BorderSide(color: _xTimelineDivider(context), width: 0.6)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (replyParentId != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(children: [
                        Expanded(
                          child: Text(
                            tr('د @') + (replyParentHandle ?? '') + tr(' تبصرې ته ځواب'),
                            style: const TextStyle(color: Color(0xFF1D9BF0), fontSize: 12.5),
                          ),
                        ),
                        InkWell(
                          onTap: () => setState(() {
                            replyParentId = null;
                            replyParentHandle = null;
                          }),
                          child: const Icon(Icons.close, size: 16),
                        ),
                      ]),
                    ),
                  if (_replyImageDataUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              base64Decode(_replyImageDataUrl!.split(',').last),
                              height: 92,
                              width: 140,
                              fit: BoxFit.cover,
                            ),
                          ),
                          PositionedDirectional(
                            top: 4,
                            end: 4,
                            child: InkWell(
                              onTap: () => setState(() => _replyImageDataUrl = null),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                child: const Icon(Icons.close, size: 14, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF16181C)
                          : const Color(0xFFEFF3F4),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _xTimelineDivider(context), width: 0.6),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _Avatar(api: widget.api, user: widget.me!, size: 28),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: reply,
                                focusNode: _replyFocus,
                                maxLines: 4,
                                minLines: 1,
                                maxLength: 280,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: tr('خپل ځواب ولیکئ'),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                  counterText: '',
                                ),
                              ),
                            ),
                            if (!_replyFocused && reply.text.trim().isEmpty && _replyImageDataUrl == null) ...[
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                onPressed: _pickReplyImage,
                                icon: Icon(Icons.image_outlined, size: 20, color: Theme.of(context).hintColor),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                onPressed: _openExpandedReplyComposer,
                                icon: Icon(Icons.open_in_full_rounded, size: 18, color: Theme.of(context).hintColor),
                              ),
                            ],
                          ],
                        ),
                        if (_replyFocused || reply.text.trim().isNotEmpty || _replyImageDataUrl != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 2),
                            child: Row(
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                  onPressed: _pickReplyImage,
                                  icon: const Icon(Icons.image_outlined, size: 20, color: Color(0xFF1D9BF0)),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                  onPressed: _openExpandedReplyComposer,
                                  icon: const Icon(Icons.open_in_full_rounded, size: 18, color: Color(0xFF1D9BF0)),
                                ),
                                const Spacer(),
                                FilledButton(
                                  onPressed: (reply.text.trim().isEmpty && _replyImageDataUrl == null) ? null : sendReply,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF1D9BF0),
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Text(tr('ځواب'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ]),
    );
  }

  @override
  void dispose() {
    if (_epoch == widget.api.swrEpoch) { if (post != null && !loading && error == null) widget.api.swr['post:${widget.postId}'] = [post, comments, cursor, more]; }
 reply.dispose(); _replyFocus.dispose(); super.dispose(); }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.api,
    required this.postId,
    required this.comment,
    required this.me,
    required this.onProfile,
    required this.onReply,
    required this.onLike,
    required this.onRepost,
    required this.onReport,
    required this.onDelete,
  });
  final RasanayApi api;
  final String postId;
  final Map<String, dynamic> comment;
  final Map<String, dynamic>? me;
  final ValueChanged<String> onProfile;
  final void Function(String id, String handle) onReply;
  final ValueChanged<String> onLike;
  final ValueChanged<String> onRepost;
  final ValueChanged<String> onReport;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context) {
    final user = obj(comment['user']);
    final mine = yes(comment['mine']);
    final isChild = txt(comment['parent_id']).isNotEmpty;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(isChild ? 34 : 13, 8, 13, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: isChild ? 30 : 36,
          height: isChild ? 38 : 36,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (isChild)
                PositionedDirectional(
                  start: 14,
                  top: -12,
                  bottom: -18,
                  child: Container(
                    width: 2,
                    decoration: BoxDecoration(
                      color: brand.withOpacity(.34),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => onProfile(txt(user['h'])),
                  child: _Avatar(api: api, user: user, size: isChild ? 30 : 36),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: GestureDetector(
                    onTap: () => onProfile(txt(user['h'])),
                    child: VerifiedName(
                      name: txt(user['n']),
                      verified: yes(user['v']),
                      verifiedTier: txt(user['verified_tier'], 'blue'),
                      miniBadge: txt(user['mini_badge']),
                      miniBadgeLogo: txt(user['organization_logo']),
                      isSpokesperson: yes(user['is_spokesperson']),
                      organizationName: txt(user['organization_name']),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Text(relativeTime(comment['t']),
                  style: Theme.of(context).textTheme.bodySmall),
                if (yes(comment['edited'])) const Text(' · سم شوی'),
              ]),
              if (txt(user['h']).isNotEmpty)
                Directionality(textDirection: TextDirection.ltr, child: Text('@${txt(user['h'])}',
                  style: Theme.of(context).textTheme.bodySmall)),
            ],
          ),
          if (txt(comment['text']).isNotEmpty)
            GestureDetector(
              onTap: () => onReply(txt(comment['id']), txt(user['h'])),
              child: Text(txt(comment['text']), style: const TextStyle(height: 1.7)),
            ),
          if (txt(comment['img']).isNotEmpty) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: txt(comment['img']).startsWith('data:image/')
                  ? Image.memory(
                      base64Decode(txt(comment['img']).split(',').last),
                      width: double.infinity,
                      fit: BoxFit.cover,
                    )
                  : DiskCachedImage(
                      api.imageUrl(txt(comment['img'])),
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: () => onReply(txt(comment['id']), txt(user['h'])),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.chat_bubble_outline_rounded, size: 16, color: Theme.of(context).hintColor),
                    if (numOf(comment['replies_count']) > 0) ...[
                      const SizedBox(width: 4),
                      Text(shortCount(comment['replies_count']), style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                    ],
                  ]),
                ),
              ),
              InkWell(
                onTap: () => onRepost(txt(comment['id'])),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(
                      Icons.repeat_rounded,
                      size: 17,
                      color: yes(comment['rted']) ? const Color(0xFF00BA7C) : Theme.of(context).hintColor,
                    ),
                    if (numOf(comment['rts']) > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        shortCount(comment['rts']),
                        style: TextStyle(
                          fontSize: 12,
                          color: yes(comment['rted']) ? const Color(0xFF00BA7C) : Theme.of(context).hintColor,
                          fontWeight: yes(comment['rted']) ? FontWeight.w700 : null,
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
              InkWell(
                onTap: () => onLike(txt(comment['id'])),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(
                      yes(comment['liked']) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      size: 16,
                      color: yes(comment['liked']) ? const Color(0xFFF91880) : Theme.of(context).hintColor,
                    ),
                    if (numOf(comment['likes']) > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        shortCount(comment['likes']),
                        style: TextStyle(
                          fontSize: 12,
                          color: yes(comment['liked']) ? const Color(0xFFF91880) : Theme.of(context).hintColor,
                          fontWeight: yes(comment['liked']) ? FontWeight.w700 : null,
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.bar_chart_rounded, size: 16, color: Theme.of(context).hintColor),
                const SizedBox(width: 3),
                Text(
                  shortCount(numOf(comment['views']) > 0 ? comment['views'] : 1),
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                ),
              ]),
              InkWell(
                onTap: () {
                  final u = txt(user['h']);
                  final body = txt(comment['text']);
                  Share.share('${u.isNotEmpty ? "@$u: " : ""}$body\n${nawaPostShareUrl(postId)}');
                },
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Icon(Icons.share_outlined, size: 16, color: Theme.of(context).hintColor),
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_horiz_rounded, size: 17, color: Theme.of(context).hintColor),
                onSelected: (v) {
                  if (v == 'report') onReport(txt(comment['id']));
                  if (v == 'delete') onDelete(txt(comment['id']));
                },
                itemBuilder: (_) => [
                  if (!mine) const PopupMenuItem(value: 'report', child: Text('راپور')),
                  if (mine && me != null) const PopupMenuItem(value: 'delete', child: Text('تبصره حذفول')),
                ],
              ),
            ],
          ),
        ])),
      ]),
    );
  }
}

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    required this.api,
    required this.me,
    required this.onLogin,
    required this.onProfile,
    required this.onOpenPost,
    this.initialQuery = '',
    this.onOpenDrawer,
  });
  final RasanayApi api;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;
  final ValueChanged<String> onOpenPost;
  final String initialQuery;
  final VoidCallback? onOpenDrawer;
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  int _epoch = 0;
  final search = TextEditingController();
  final List<Map<String, dynamic>> recentProfiles = [];
  final Map<String, bool> relevanceVotes = <String, bool>{};
  Timer? debounce;
  String category = 'explore'; // explore, trending, news, sports
  String type = 'posts'; // posts, people, hashtags
  bool loading = false;
  bool refreshing = false;
  List<dynamic> results = [];
  List<dynamic> trends = [];
  List<dynamic> suggestions = [];
  Map<String, dynamic>? exploreAd;
  bool adDismissed = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _epoch = widget.api.swrEpoch;
    final c = widget.api.swr['explore'];
    if (c != null) {
      trends = c[0];
      suggestions = c[1];
      if (c is List && c.length > 2 && c[2] is Map) {
        exploreAd = Map<String, dynamic>.from(c[2] as Map);
      }
    }

    unawaited(_loadRecentProfiles());
    loadTrends();
    loadSuggestions();
    loadExploreAd();
    final query = widget.initialQuery.trim();
    if (query.isNotEmpty) {
      search.text = query;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) runSearch();
      });
    }
  }

  Future<void> _loadRecentProfiles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('nawa_recent_profiles');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (!mounted || decoded is! List) return;
      setState(() {
        recentProfiles
          ..clear()
          ..addAll(decoded.whereType<Map>().map((value) => Map<String, dynamic>.from(value)).take(8));
      });
    } catch (_) {}
  }

  Future<void> _rememberRecentProfile(Map<String, dynamic> user) async {
    final handle = txt(user['h']);
    if (handle.isEmpty) return;
    final safe = <String, dynamic>{
      'id': user['id'],
      'h': handle,
      'n': user['n'],
      'avatar': user['avatar'],
      'v': user['v'],
      'verified_tier': user['verified_tier'],
    };
    if (mounted) {
      setState(() {
        recentProfiles.removeWhere((item) => txt(item['h']) == handle);
        recentProfiles.insert(0, safe);
        if (recentProfiles.length > 8) recentProfiles.removeRange(8, recentProfiles.length);
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('nawa_recent_profiles', jsonEncode(recentProfiles));
    } catch (_) {}
  }

  Future<void> loadTrends() async {
    try {
      final v = await widget.api.trends();
      if (mounted) setState(() => trends = v);
    } catch (_) {}
  }

  Future<void> loadSuggestions() async {
    if (widget.me == null) return;
    try {
      final v = await widget.api.suggestions();
      if (mounted) setState(() => suggestions = v);
    } catch (_) {}
  }

  Future<void> loadExploreAd() async {
    try {
      final ad = await widget.api.exploreAd();
      if (mounted) setState(() => exploreAd = ad);
    } catch (_) {}
  }

  Future<void> followSuggestion(Map<String, dynamic> item) async {
    final user = obj(item['user']);
    final uid = txt(user['id']);
    if (uid.isEmpty) return;
    unawaited(HapticFeedback.selectionClick());
    final idx = suggestions.indexOf(item);
    setState(() => suggestions.remove(item));
    try {
      final res = obj(await widget.api.follow(uid));
      if (mounted && txt(res['status']) == 'requested') {
        showAppSnackBar(context, 'د تعقیب غوښتنه ولېږل شوه.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (idx >= 0 && idx <= suggestions.length) {
            suggestions.insert(idx, item);
          } else {
            suggestions.add(item);
          }
        });
        showAppSnackBar(context, '$e');
      }
    }
  }

  void changed(String _) {
    setState(() {});
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 400), runSearch);
  }

  Future<void> runSearch() async {
    final value = search.text.trim();
    if (value.isEmpty) {
      setState(() {
        results = [];
        loading = false;
        refreshing = false;
        error = null;
      });
      return;
    }
    setState(() {
      loading = results.isEmpty;
      refreshing = results.isNotEmpty;
      error = null;
    });
    try {
      final data = await widget.api.search(value, type);
      if (mounted) setState(() {
        results = RasanayApi.list(data['items']);
        loading = false;
        refreshing = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        loading = false;
        refreshing = false;
        error = '$e';
      });
    }
  }

  Widget _buildTopSearchBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canPop = Navigator.of(context).canPop();
    final fillColor = isDark ? const Color(0xFF202327) : const Color(0xFFEFF3F4);
    final hintColor = isDark ? const Color(0xFF71767B) : const Color(0xFF536471);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        child: Row(
          children: [
            if (widget.onOpenDrawer != null)
              GestureDetector(
                onTap: widget.onOpenDrawer,
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: brand.withOpacity(.16),
                  backgroundImage: txt(widget.me?['avatar']).isNotEmpty
                      ? diskCachedImageProvider(widget.api.imageUrl(txt(widget.me?['avatar'])))
                      : null,
                  child: txt(widget.me?['avatar']).isEmpty
                      ? const Icon(Icons.person_outline, color: brand, size: 19)
                      : null,
                ),
              )
            else if (canPop)
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: search,
                  onChanged: changed,
                  onSubmitted: (_) => runSearch(),
                  textAlignVertical: TextAlignVertical.center,
                  style: const TextStyle(fontSize: 15),
                  decoration: InputDecoration(
                    hintText: tr('لټون'),
                    hintStyle: TextStyle(color: hintColor, fontSize: 15),
                    prefixIcon: Icon(Icons.search_rounded, size: 20, color: hintColor),
                    suffixIcon: search.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.close_rounded, size: 18, color: hintColor),
                            onPressed: () {
                              search.clear();
                              setState(() {
                                results = [];
                                error = null;
                                loading = false;
                                refreshing = false;
                              });
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    isDense: true,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: tr('تنظیمات'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ExploreSettingsPage()),
              ),
              icon: const Icon(Icons.settings_outlined, size: 23),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTabs(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF71767B) : const Color(0xFF536471);
    final tabs = <MapEntry<String, String>>[
      MapEntry('explore', tr('سپړنه')),
      MapEntry('trending', tr('ګرم موضوعات')),
      MapEntry('news', tr('خبرونه')),
      MapEntry('sports', tr('سپورت')),
    ];
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: _xTimelineDivider(context), width: 0.7)),
      ),
      child: Row(
        children: tabs.map((item) {
          final active = category == item.key;
          return Expanded(
            child: InkWell(
              onTap: () {
                setState(() => category = item.key);
                if (item.key == 'news') {
                  search.text = tr('خبرونه');
                  type = 'posts';
                  runSearch();
                } else if (item.key == 'sports') {
                  search.text = tr('سپورت');
                  type = 'posts';
                  runSearch();
                } else {
                  if (search.text == tr('خبرونه') || search.text == tr('سپورت')) {
                    search.clear();
                    results = [];
                  }
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Text(
                      item.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                        color: active ? (isDark ? Colors.white : Colors.black) : muted,
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 3,
                    width: active ? 48 : 0,
                    decoration: BoxDecoration(
                      color: brand,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHeroExploreAd(BuildContext context) {
    final ad = exploreAd;
    if (ad == null || adDismissed) return const SizedBox.shrink();
    final title = txt(ad['title']);
    final subtitle = txt(ad['subtitle']);
    final advertiser = txt(ad['advertiser']);
    final img = txt(ad['img']);
    final vid = txt(ad['video']);
    final linkUrl = txt(ad['link_url']);
    final hasVid = vid.isNotEmpty;
    final hasImg = img.isNotEmpty;

    return GestureDetector(
      onTap: () async {
        if (linkUrl.isEmpty) return;
        final uri = Uri.tryParse(linkUrl);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0B0E14),
          border: Border(bottom: BorderSide(color: _xTimelineDivider(context), width: 0.7)),
        ),
        child: Stack(
          children: [
            if (hasVid)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: VideoPostPlayer(
                  url: widget.api.imageUrl(vid),
                  postId: 'explore-ad-${txt(ad['id'])}',
                ),
              )
            else if (hasImg)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image(
                  image: diskCachedImageProvider(widget.api.imageUrl(img)),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 190),
                ),
              )
            else
              Container(
                height: 190,
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.18),
                      Colors.black.withOpacity(0.82),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              left: 8,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tr('سپانسر'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    onPressed: () => setState(() => adDismissed = true),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 14,
              right: 16,
              left: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title.isNotEmpty)
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                    ),
                  ],
                  if (advertiser.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.open_in_new_rounded, color: Colors.white70, size: 14),
                        const SizedBox(width: 5),
                        Text(
                          '${tr('سپانسر شوی له خوا د')} $advertiser',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExploreQuickCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF16181C) : const Color(0xFFF7F9F9);
    final rows = <Map<String, dynamic>>[
      {'label': tr('ګرم موضوعات'), 'icon': Icons.local_fire_department_outlined, 'query': ''},
      {'label': tr('افغانستان خبرونه'), 'icon': Icons.newspaper_rounded, 'query': tr('خبرونه')},
      {'label': tr('کرکټ او سپورت'), 'icon': Icons.sports_cricket_outlined, 'query': tr('سپورت')},
      {'label': tr('تخنیک او ساینس'), 'icon': Icons.memory_rounded, 'query': tr('تخنیک')},
    ];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _xTimelineDivider(context), width: 0.7),
      ),
      child: Column(
        children: List.generate(rows.length, (i) {
          final r = rows[i];
          return Column(
            children: [
              ListTile(
                dense: true,
                leading: Icon(r['icon'] as IconData, color: brand, size: 22),
                title: Text(
                  r['label'] as String,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                onTap: () {
                  final q = r['query'] as String;
                  if (q.isEmpty) {
                    setState(() => category = 'trending');
                  } else {
                    search.text = q;
                    type = 'posts';
                    runSearch();
                  }
                },
              ),
              if (i < rows.length - 1)
                Divider(height: 1, color: _xTimelineDivider(context)),
            ],
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = search.text.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      body: Column(
        children: [
          _buildTopSearchBar(context),
          _buildCategoryTabs(context),
          if (search.text.trim().startsWith('@'))
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ActionChip(
                  avatar: const Icon(Icons.person_search_outlined, size: 18),
                  label: Directionality(textDirection: TextDirection.ltr, child: Text('${tr('Go to @handle')}  ${search.text.trim()}')),
                  onPressed: () {
                    final handle = search.text.trim().replaceFirst(RegExp(r'^@+'), '');
                    if (handle.isNotEmpty) widget.onProfile(handle);
                  },
                ),
              ),
            ),
          if (hasQuery)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'posts', label: Text(tr('پوسټونه'))),
                  ButtonSegment(value: 'people', label: Text(tr('خلک'))),
                  ButtonSegment(value: 'hashtags', label: Text(tr('هشتګونه'))),
                ],
                selected: {type},
                onSelectionChanged: (v) {
                  setState(() => type = v.first);
                  runSearch();
                },
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await Future.wait([loadTrends(), loadSuggestions(), loadExploreAd()]);
                if (hasQuery) await runSearch();
              },
              child: ListView(
                padding: const EdgeInsets.only(bottom: 28),
                children: [
                  if (!hasQuery) ...[
                    if (category == 'explore') _buildHeroExploreAd(context),
                    if (category == 'explore') _buildExploreQuickCard(context),
                    if (recentProfiles.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Text(
                          tr('ستاسو وروستي حسابونه'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      SizedBox(
                        height: 82,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          scrollDirection: Axis.horizontal,
                          itemCount: recentProfiles.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 13),
                          itemBuilder: (context, index) {
                            final user = recentProfiles[index];
                            return InkWell(
                              onTap: () {
                                unawaited(_rememberRecentProfile(user));
                                widget.onProfile(txt(user['h']));
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 62,
                                child: Column(
                                  children: [
                                    _Avatar(api: widget.api, user: user, size: 46),
                                    const SizedBox(height: 4),
                                    Text(
                                      '@${txt(user['h'])}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                      child: Text(
                        tr(category == 'trending' ? 'موضوع داغ / ټرېنډ' : 'د تېرو ۲۴ ساعتونو مشهور هشتګونه'),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    ...trends.map((v) {
                      final tag = obj(v);
                      final tagName = txt(tag['tag']);
                      return InkWell(
                        onTap: () {
                          search.text = '#$tagName';
                          setState(() => type = 'posts');
                          runSearch();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr('په افغانستان کې ګرم موضوع'),
                                      style: const TextStyle(fontSize: 12, color: Color(0xFF71767B)),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '#$tagName',
                                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${shortCount(tag['uses'])} ${tr('پوسټونه')}',
                                      style: const TextStyle(fontSize: 12, color: Color(0xFF71767B)),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.more_vert_rounded, size: 18, color: Color(0xFF71767B)),
                                onPressed: () {
                                  search.text = '#$tagName';
                                  setState(() => type = 'posts');
                                  runSearch();
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    if (suggestions.isNotEmpty) ...[
                      Divider(height: 20, color: _xTimelineDivider(context)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Text(tr('څوک تعقیب کړئ'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      ),
                      ...suggestions.map((v) {
                        final item = obj(v);
                        final user = obj(item['user']);
                        final bio = txt(user['bio']);
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        return InkWell(
                          onTap: () => widget.onProfile(txt(user['h'])),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Avatar(api: widget.api, user: user, size: 42),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      VerifiedName(
                                        name: txt(user['n']),
                                        verified: yes(user['v']),
                                        verifiedTier: txt(user['verified_tier'], 'blue'),
                                        miniBadge: txt(user['mini_badge']),
                                        miniBadgeLogo: txt(user['organization_logo']),
                                        isSpokesperson: yes(user['is_spokesperson']),
                                        organizationName: txt(user['organization_name']),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Align(
                                          alignment: AlignmentDirectional.centerStart,
                                          child: Text(
                                            '@${txt(user['h'])}',
                                            style: const TextStyle(fontSize: 12.5, color: Color(0xFF71767B)),
                                          ),
                                        ),
                                      ),
                                      if (bio.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          bio,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13.5),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: () => followSuggestion(item),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: isDark ? Colors.white : Colors.black,
                                    foregroundColor: isDark ? Colors.black : Colors.white,
                                    shape: const StadiumBorder(),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                    minimumSize: const Size(0, 32),
                                  ),
                                  child: Text(tr('تعقیب'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: loadSuggestions,
                            child: Text(tr('نور وښایه'), style: const TextStyle(color: brand, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                    ],
                  ] else ...[
                    if (refreshing) const LinearProgressIndicator(minHeight: 2),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      ),
                    if (results.isEmpty && loading)
                      const Padding(padding: EdgeInsets.all(25), child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)))
                    else if (results.isEmpty && error == null)
                      _EmptyPanel(tr('پايلې ونه موندل شوې.'))
                    else
                      ...results.map((v) {
                        final item = obj(v);
                        if (type == 'people') {
                          return ListTile(
                            leading: _Avatar(api: widget.api, user: item),
                            title: VerifiedName(
                              name: txt(item['n']),
                              verified: yes(item['v']),
                              verifiedTier: txt(item['verified_tier'], 'blue'),
                              miniBadge: txt(item['mini_badge']),
                              miniBadgeLogo: txt(item['organization_logo']),
                              isSpokesperson: yes(item['is_spokesperson']),
                              organizationName: txt(item['organization_name']),
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: yes(item['_restricted'])
                                ? Text(tr('دا حساب محدود شوی دی.'))
                                : Directionality(textDirection: TextDirection.ltr, child: Text('@${txt(item['h'])}')),
                            onTap: () {
                              unawaited(_rememberRecentProfile(item));
                              widget.onProfile(txt(item['h']));
                            },
                          );
                        }
                        if (type == 'hashtags') {
                          return ListTile(
                            leading: const Icon(Icons.tag),
                            title: Text('#${txt(item['tag'])}'),
                            subtitle: Text('${shortCount(item['uses'])} ${tr('پوسټونه')}'),
                            onTap: () {
                              search.text = '#${txt(item['tag'])}';
                              setState(() => type = 'posts');
                              runSearch();
                            },
                          );
                        }
                        final postId = txt(item['id']);
                        final vote = relevanceVotes[postId];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PostCard(
                              api: widget.api,
                              post: item,
                              me: widget.me,
                              onLogin: widget.onLogin,
                              onProfile: widget.onProfile,
                              onOpen: () => widget.onOpenPost(postId),
                              onUpdated: (_) => runSearch(),
                            ),
                            if (postId.isNotEmpty && !postId.startsWith('ad-'))
                              Card(
                                margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          vote == null ? tr('Is this post relevant?') : tr('مننه، نظر مو ثبت شو.'),
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      if (vote == null) ...[
                                        TextButton(
                                          onPressed: () async {
                                            if (widget.me == null) { await widget.onLogin(); return; }
                                            try {
                                              await widget.api.relevanceFeedback(postId, true);
                                              if (mounted) setState(() => relevanceVotes[postId] = true);
                                            } catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
                                          },
                                          child: Text(tr('Yes')),
                                        ),
                                        TextButton(
                                          onPressed: () async {
                                            if (widget.me == null) { await widget.onLogin(); return; }
                                            try {
                                              await widget.api.relevanceFeedback(postId, false);
                                              if (mounted) setState(() => relevanceVotes[postId] = false);
                                            } catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
                                          },
                                          child: Text(tr('No')),
                                        ),
                                      ] else
                                        Icon(
                                          vote ? Icons.thumb_up_alt_rounded : Icons.thumb_down_alt_rounded,
                                          size: 18,
                                          color: Theme.of(context).colorScheme.primary,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      }),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    if (_epoch == widget.api.swrEpoch) {
      widget.api.swr['explore'] = [trends, suggestions, exploreAd];
    }
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }
}

class ExploreSettingsPage extends StatefulWidget {
  const ExploreSettingsPage({super.key});

  @override
  State<ExploreSettingsPage> createState() => _ExploreSettingsPageState();
}

class _ExploreSettingsPageState extends State<ExploreSettingsPage> {
  bool showHighlights = false;
  bool localContent = true;
  bool newsWidget = false;
  String selectedLocation = 'افغانستان';
  String selectedSport = 'کرکټ';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      showHighlights = prefs.getBool('explore_show_highlights') ?? false;
      localContent = prefs.getBool('explore_local_content') ?? true;
      newsWidget = prefs.getBool('explore_news_widget') ?? false;
      selectedLocation = prefs.getString('explore_location') ?? 'افغانستان';
      selectedSport = prefs.getString('explore_sport') ?? 'کرکټ';
    });
  }

  Future<void> _saveBool(String key, bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, val);
  }

  Future<void> _pickLocation() async {
    final options = ['افغانستان', 'کابل', 'کندهار', 'هرات', 'مزار شریف', 'ننګرهار', 'ټوله نړۍ'];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(tr('ځای وټاکئ'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            ...options.map((loc) => ListTile(
              title: Text(tr(loc)),
              trailing: loc == selectedLocation ? const Icon(Icons.check_rounded, color: brand) : null,
              onTap: () => Navigator.pop(ctx, loc),
            )),
          ],
        ),
      ),
    );
    if (chosen != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('explore_location', chosen);
      if (mounted) setState(() => selectedLocation = chosen);
    }
  }

  Future<void> _pickSports() async {
    final options = ['کرکټ', 'فوټبال', 'والیبال', 'وزلوبه', 'ټول سپورتونه'];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(tr('سپورت'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            ...options.map((sp) => ListTile(
              title: Text(tr(sp)),
              trailing: sp == selectedSport ? const Icon(Icons.check_rounded, color: brand) : null,
              onTap: () => Navigator.pop(ctx, sp),
            )),
          ],
        ),
      ),
    );
    if (chosen != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('explore_sport', chosen);
      if (mounted) setState(() => selectedSport = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      appBar: AppBar(
        backgroundColor: _xTimelineBackground(context),
        surfaceTintColor: Colors.transparent,
        title: Text(tr('سپړنه'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            SwitchListTile(
              title: Text(tr('په زړه پورې کیسې او لنډیزونه وښایه')),
              value: showHighlights,
              onChanged: (v) {
                setState(() => showHighlights = v);
                unawaited(_saveBool('explore_show_highlights', v));
              },
            ),
            SwitchListTile(
              title: Text(tr('ځايي منځپانګه وښایه')),
              subtitle: Text(tr('کله چې فعال وي، تاسو کولای شئ وګورئ چې ستاسو په شاوخوا کې اوس څه روان دي.')),
              value: localContent,
              onChanged: (v) {
                setState(() => localContent = v);
                unawaited(_saveBool('explore_local_content', v));
              },
            ),
            ListTile(
              title: Text(tr('ځایونه وپلټئ')),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(tr(selectedLocation), style: const TextStyle(color: Colors.grey, fontSize: 13)),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              onTap: _pickLocation,
            ),
            ListTile(
              title: Text(tr('سپورت')),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(tr(selectedSport), style: const TextStyle(color: Colors.grey, fontSize: 13)),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              onTap: _pickSports,
            ),
            SwitchListTile(
              title: Text(tr('د غوره خبرونو ویجټ زیات کړئ')),
              subtitle: Text(tr('د سپړنې غوره خبرونه په خپله کور پاڼه کې وګورئ.')),
              value: newsWidget,
              onChanged: (v) {
                setState(() => newsWidget = v);
                unawaited(_saveBool('explore_news_widget', v));
              },
            ),
          ],
        ),
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key, required this.api, required this.handle, required this.me,
    required this.onLogin, required this.onProfile,
  });
  final RasanayApi api;
  final String handle;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ScrollController _profileScroll = ScrollController();
  bool _profileCollapsed = false;
  Map<String, dynamic>? data;
  List<dynamic> posts = [];
  String tab = 'posts';
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _profileScroll.addListener(_profileScrollChanged);
    load();
  }

  void _profileScrollChanged() {
    if (!_profileScroll.hasClients) return;
    final collapsed = _profileScroll.offset >= 130;
    if (collapsed != _profileCollapsed && mounted) {
      setState(() => _profileCollapsed = collapsed);
    }
  }

  Future<void> load({bool refresh = false}) async {
    final cleanHandle = widget.handle.trim().replaceFirst(RegExp(r'^@+'), '');
    if (cleanHandle.isEmpty) {
      if (mounted) setState(() { error = 'پروفایل ونه موندل شو'; loading = false; });
      return;
    }
    final key = 'profile:$cleanHandle:$tab';
    final cached = widget.api.swr[key];
    if (cached is List && cached.length >= 2 && txt(obj(obj(cached[0])['user'])['h']).isNotEmpty) {
      data = obj(cached[0]);
      posts = RasanayApi.list(cached[1]);
      loading = false;
    } else {
      final postsCached = widget.api.swr['profile:$cleanHandle:posts'];
      if (postsCached is List && postsCached.isNotEmpty && txt(obj(obj(postsCached[0])['user'])['h']).isNotEmpty) {
        data = obj(postsCached[0]);
        loading = false;
      }
    }
    if (data == null) {
      try {
        final saved = await OfflineCacheStore.loadProfile(cleanHandle, tab);
        final cachedProfile = saved?['profile'];
        if (cachedProfile is Map &&
            txt(obj(cachedProfile['user'])['h']).isNotEmpty &&
            mounted) {
          setState(() {
            data = Map<String, dynamic>.from(cachedProfile);
            posts = RasanayApi.list(saved?['items']);
            loading = false;
          });
        }
      } catch (_) {}
    }
    try {
      // Disk snapshots render immediately while this request refreshes them.
      final profile = await widget.api.profile(cleanHandle);
      if (txt(obj(profile['user'])['h']).isEmpty) {
        throw ApiException('پروفایل ونه موندل شو');
      }
      var values = RasanayApi.list(profile['posts']);
      if (!yes(profile['locked'])) {
        try {
          final result = await widget.api.profileTab(cleanHandle, tab);
          values = RasanayApi.list(result['items']);
        } catch (_) {}
      }
      widget.api.swr[key] = [profile, values];
      unawaited(OfflineCacheStore.saveProfile(cleanHandle, tab, profile, values).catchError((_) {}));
      if (mounted) setState(() {
        data = profile;
        posts = values;
        loading = false;
        error = null;
        final freshUser = obj(profile['user']);
        if (widget.me != null &&
            txt(widget.me!['id'], txt(widget.me!['uid'])) == txt(freshUser['id'])) {
          widget.me!.addAll(freshUser);
          unawaited(AccountStore.saveAccount(freshUser, cookieKey: widget.api.accountKey));
        }
      });
    } catch (e) {
      if (mounted) {
        final hasUsableProfile = txt(obj(data?['user'])['h']).isNotEmpty;
        setState(() {
          if (!hasUsableProfile) error = '$e';
          loading = false;
        });
        if (refresh && hasUsableProfile) {
          showAppSnackBar(context, 'پروفایل تازه کول ونه شول. اړیکه وګورئ او بیا هڅه وکړئ.');
        }
      }
    }
  }

  Future<void> _editOwnProfile(Map<String, dynamic> user) async {
    final updated = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfilePage(
          api: widget.api,
          user: user,
          currentUser: widget.me,
        ),
      ),
    );
    if (!mounted) return;
    if (updated != null) {
      setState(() {
        if (data?['user'] is Map) data!['user'] = updated;
      });
    }
    await load(refresh: true);
  }

  Widget _profileCameraButton({
    required String tooltip,
    required VoidCallback onPressed,
    double size = 34,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withOpacity(.72),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white70, width: 1),
            ),
            child: Icon(Icons.camera_alt_outlined, color: Colors.white, size: size * .52),
          ),
        ),
      ),
    );
  }

  Future<void> follow() async {
    if (widget.me == null) { await widget.onLogin(); return; }
    final profile = data;
    final u = profile?['user'];
    if (profile == null || u is! Map) return;
    final uid = txt(u['id']);
    if (uid.isEmpty) return;
    unawaited(HapticFeedback.selectionClick());
    final wasFollowing = yes(profile['following']) || yes(u['following']) || yes(u['followed_by_me']);
    final wasRequested = yes(profile['requested']);
    final countsMap = profile['counts'] is Map
        ? Map<String, dynamic>.from(profile['counts'] as Map)
        : <String, dynamic>{};
    final prevFollowers = numOf(countsMap['followers'] ?? u['followers']);
    final nextFollowing = !wasFollowing;
    setState(() {
      profile['following'] = nextFollowing;
      profile['requested'] = false;
      u['following'] = nextFollowing;
      u['followed_by_me'] = nextFollowing;
      countsMap['followers'] = nextFollowing
          ? prevFollowers + 1
          : (prevFollowers > 0 ? prevFollowers - 1 : 0);
      profile['counts'] = countsMap;
    });
    try {
      final result = await widget.api.follow(uid);
      final status = txt(obj(result)['status']);
      if (mounted && status == 'requested') {
        setState(() {
          profile['following'] = false;
          profile['requested'] = true;
          u['following'] = false;
          u['followed_by_me'] = false;
          u['follow_requested'] = true;
          countsMap['followers'] = prevFollowers;
          profile['counts'] = countsMap;
        });
        showAppSnackBar(context, 'د تعقیب غوښتنه واستول شوه.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          profile['following'] = wasFollowing;
          profile['requested'] = wasRequested;
          u['following'] = wasFollowing;
          u['followed_by_me'] = wasFollowing;
          countsMap['followers'] = prevFollowers;
          profile['counts'] = countsMap;
        });
        showAppSnackBar(context, '$e');
      }
    }
  }

  Future<void> profileMenu(String action, Map<String, dynamic> user, bool own) async {
    final id = txt(user['id']);
    final link = nawaProfileShareUrl(user['h']);
    try {
      if (action == 'creator-support') {
        if (widget.me == null) { await widget.onLogin(); return; }
        await Navigator.push(context, MaterialPageRoute(
          builder: (_) => CreatorDashboardPage(
            api: widget.api, currentUser: widget.me!, creator: user,
          ),
        ));
      } else if (action == 'copy') {
        await Clipboard.setData(ClipboardData(text: link));
        if (mounted) showAppSnackBar(context, 'د پروفایل لینک کاپي شو.');
      } else if (action == 'share') {
        await _showProfileShareSheet(user);
      } else if (action == 'about') {
        await _showProfileAboutSheet(user);
      } else if (action == 'edit') {
        await _editOwnProfile(user);
      } else {
        if (widget.me == null) { await widget.onLogin(); return; }
        if (action == 'follow') {
          await follow();
          if (mounted) showAppSnackBar(context, 'د تعقیب غوښتنه ولېږل شوه.');
        } else if (action == 'mute') {
          if (mounted) showAppSnackBar(context, 'حساب خاموش شو.');
          await widget.api.relation('muteUser', id);
        } else if (action == 'block') {
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('حساب بلاک کول'),
              content: const Text('له بلاک وروسته به د دواړو حسابونو تعامل محدود شي.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('بلاک کول')),
              ],
            ),
          );
          if (ok == true) {
            await widget.api.relation('blockUser', id);
            if (mounted) showAppSnackBar(context, 'حساب بلاک شو.');
            if (mounted) Navigator.pop(context);
            return;
          }
        } else if (action == 'report') {
          await _reportAccount(id);
        }
      }

    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _reportAccount(String userId) async {
    const reasons = {
      'spam': 'سپم',
      'harassment': 'ځورونه',
      'hate': 'کرکه',
      'violence': 'تاوتریخوالی',
      'fake_account': 'جعلي حساب',
      'profanity': 'بدې کلمې',
    'nsfw': 'فحشا / نامناسب انځور',
    'child_safety': 'د ماشومانو خوندیتوب',
      'other': 'نور',
    };
    var reason = 'spam';
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: const Text('د حساب راپور'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: reason,
            items: reasons.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (v) => update(() => reason = v ?? 'spam'),
          ),
          TextField(controller: note, maxLength: 500, maxLines: 3,
            decoration: InputDecoration(labelText: tr('یادونه (اختیاري)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('راپور ولېږئ')),
        ],
      )),
    );
    if (ok == true) await widget.api.report('account', userId, reason, note.text.trim());
    note.dispose();
  }


  DateTime? _profileDate(dynamic value) {
    if (value is DateTime) return value.toLocal();
    if (value is int || value is double) {
      final raw = numOf(value);
      if (raw <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(raw > 9999999999 ? raw : raw * 1000).toLocal();
    }
    final raw = txt(value).trim();
    if (raw.isEmpty) return null;
    final epoch = int.tryParse(raw);
    if (epoch != null) {
      return DateTime.fromMillisecondsSinceEpoch(epoch > 9999999999 ? epoch : epoch * 1000).toLocal();
    }
    return DateTime.tryParse(raw)?.toLocal();
  }

  String _joinedMonthYear(dynamic value) {
    final date = _profileDate(value);
    if (date == null) return tr('د یوځای کېدو نېټه نشته');
    const psMonths = ['جنوري', 'فبروري', 'مارچ', 'اپرېل', 'مې', 'جون', 'جولای', 'اګست', 'سپټمبر', 'اکتوبر', 'نومبر', 'دسمبر'];
    const faMonths = ['ژانویه', 'فوریه', 'مارچ', 'آوریل', 'مه', 'ژوئن', 'ژوئیه', 'اوت', 'سپتامبر', 'اکتبر', 'نوامبر', 'دسامبر'];
    const enMonths = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final months = AppLanguage.current == 'en' ? enMonths : AppLanguage.current == 'fa' ? faMonths : psMonths;
    if (AppLanguage.current == 'en') return '${months[date.month - 1]} ${date.year}';
    if (AppLanguage.current == 'fa') return 'در ${localizeDigits('${date.year}')} در ${months[date.month - 1]}';
    return 'د ${localizeDigits('${date.year}')} په ${months[date.month - 1]} کې';
  }

  Future<void> _openProfileMessage(Map<String, dynamic> user) async {
    if (widget.me == null) {
      await widget.onLogin();
      return;
    }
    final targetId = txt(user['id']);
    final currentId = txt(widget.me?['id'], txt(widget.me?['uid']));
    if (targetId.isEmpty || targetId == currentId) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => ThreadPage(api: widget.api, user: user)),
    );
  }

  Widget _profileActionIcon({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 38,
      height: 38,
      child: Material(
        color: Colors.black.withOpacity(.48),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _profileBellButton({
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 38,
      height: 38,
      child: Material(
        color: Colors.black.withOpacity(.48),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Tooltip(
                message: tooltip,
                child: const Icon(Icons.notifications_none_rounded, size: 19, color: Colors.white),
              ),
              PositionedDirectional(
                end: 5,
                top: 4,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(color: brand, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: const Icon(Icons.add, size: 9, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAccountNotificationSheet(Map<String, dynamic> user) async {
    final accountId = txt(user['id']);
    if (accountId.isEmpty) return;
    var selected = 'off';
    try {
      selected = txt((await widget.api.accountNotificationPreference(accountId))['preference'], 'off');
    } catch (_) {}
    if (!const ['all_posts','posts_and_replies','live_only','off'].contains(selected)) selected = 'off';
    const options = <Map<String, String>>[
      {'value':'all_posts','title':'ټولې خپرونې','subtitle':'هر پوسټ، ځواب او ژوندۍ خپرونه'},
      {'value':'posts_and_replies','title':'خپرونې او ځوابونه','subtitle':'نوي پوسټونه او ځوابونه'},
      {'value':'live_only','title':'یوازې ژوندۍ خپرونې','subtitle':'یوازې د ژوندۍ خپرونې خبرتیا'},
      {'value':'off','title':'بندول','subtitle':'د دې حساب خبرتیاوې مه لېږئ'},
    ];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refreshSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsetsDirectional.only(start: 8, bottom: 8),
                  child: Text('هیڅ شی مه له لاسه ورکوئ',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                ...options.map((option) => RadioListTile<String>(
                  value: option['value']!,
                  groupValue: selected,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(option['title']!, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(option['subtitle']!),
                  onChanged: (value) async {
                    if (value == null) return;
                    try {
                      await widget.api.setAccountNotificationPreference(accountId, value);
                      selected = value;
                      refreshSheet(() {});
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                      if (mounted) showAppSnackBar(context, 'د خبرتیا انتخاب خوندي شو.');
                    } catch (error) {
                      if (mounted) showAppSnackBar(context, '$error');
                    }
                  },
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showProfileAboutSheet(Map<String, dynamic> user) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _xTimelineBackground(context),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('د دې حساب په اړه', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            Row(children: [
              _Avatar(api: widget.api, user: user, size: 58),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                VerifiedName.fromUser(user, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '@${txt(user['h'])}',
                    style: TextStyle(color: Theme.of(sheetContext).hintColor),
                  ),
                ),
              ])),
            ]),
            const SizedBox(height: 18),
            ListTile(
              dense: true, contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_outlined),
              title: const Text('د یوځای کېدو نېټه'),
              subtitle: Text(_joinedMonthYear(user['created'] ?? user['created_at'])),
            ),
            ListTile(
              dense: true, contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.public_outlined),
              title: const Text('د حساب موقعیت / هېواد'),
              subtitle: Text(txt(user['country'], txt(user['location'], 'افغانستان'))),
            ),
            Builder(builder: (context) {
              final tier = txt(user['verified_tier'], 'none').toLowerCase();
              final verified = yes(user['v']) && const ['blue', 'gold', 'gray'].contains(tier);
              final badgeLabel = switch (tier) {
                'blue' => 'آبي نښه — وړیا تایید',
                'gold' => 'طلایي نښه — رسنۍ او سازمانونه',
                'gray' => 'خړه نښه — دولتي چارواکي',
                _ => 'عادي حساب',
              };
              return Column(children: [
                ListTile(
                  dense: true, contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    verified ? Icons.verified_rounded : Icons.verified_outlined,
                    color: verified ? (tier == 'gold' ? const Color(0xFFD4AF37) : tier == 'gray' ? const Color(0xFF536471) : verifiedBlue) : Theme.of(sheetContext).hintColor,
                  ),
                  title: Text(verified ? 'تایید شوی حساب' : 'عادي حساب'),
                  subtitle: Text(badgeLabel),
                ),
                if (txt(user['badge_expires_at']).isNotEmpty)
                  ListTile(
                    dense: true, contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_available_outlined),
                    title: const Text('د نښې د پای نېټه'),
                    subtitle: Text(formatCalendarDate(user['badge_expires_at'])),
                  ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: const Text('تایید ترلاسه کړئ'),
                  subtitle: const Text('آبي، طلایي یا خړه نښه وغواړئ'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(this.context, MaterialPageRoute(
                      builder: (_) => VerificationHubPage(api: widget.api, user: user),
                    ));
                  },
                ),
              ]);
            }),
          ]),
        ),
      ),
    );
  }

  Future<void> _showProfileShareSheet(Map<String, dynamic> user) async {
    final link = nawaProfileShareUrl(user['h']);
    final searchController = TextEditingController();
    List<Map<String, dynamic>> quickPeople = [];
    final userId = txt(user['id']);
    if (userId.isNotEmpty) {
      try {
        quickPeople = (await widget.api.followList(userId, 'followers'))
            .map(obj).take(12).toList();
      } catch (_) {}
    }
    if (!mounted) {
      searchController.dispose();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF16181C)
          : Colors.white,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) {
          final query = searchController.text.trim().toLowerCase();
          final visiblePeople = quickPeople.where((person) =>
            txt(person['n'], txt(person['name'])).toLowerCase().contains(query) ||
            txt(person['h'], txt(person['handle'])).toLowerCase().contains(query)
          ).toList();
          Widget actionCircle(IconData icon, String label, VoidCallback onTap) => SizedBox(
            width: 76,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext).colorScheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 22),
                ),
                const SizedBox(height: 6),
                Text(label, textAlign: TextAlign.center, maxLines: 2,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ]),
            ),
          );
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 18 + MediaQuery.viewInsetsOf(sheetContext).bottom),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Center(child: Text('پروفایل شریکول', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                const SizedBox(height: 13),
                TextField(
                  controller: searchController,
                  onChanged: (_) => updateSheet(() {}),
                  decoration: InputDecoration(
                    hintText: tr('خلک ولټوئ'),
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                ),
                if (visiblePeople.isNotEmpty) ...[
                  const SizedBox(height: 15),
                  SizedBox(
                    height: 88,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: visiblePeople.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 13),
                      itemBuilder: (_, index) {
                        final person = visiblePeople[index];
                        return InkWell(
                          onTap: () async {
                            if (widget.me == null) {
                              Navigator.pop(sheetContext);
                              await widget.onLogin();
                              return;
                            }
                            try {
                              await widget.api.sendMessage(txt(person['id']), link);
                              if (sheetContext.mounted) Navigator.pop(sheetContext);
                              if (mounted) showAppSnackBar(context, 'پروفایل په پیغام کې شریک شو.');
                            } catch (e) {
                              if (mounted) showAppSnackBar(context, '$e');
                            }
                          },
                          child: SizedBox(
                            width: 62,
                            child: Column(children: [
                              _Avatar(api: widget.api, user: person, size: 48),
                              const SizedBox(height: 4),
                              Text(txt(person['n'], txt(person['h'])), maxLines: 1,
                                overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)),
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    actionCircle(Icons.post_add_outlined, 'په پوسټ کې شریکول', () async {
                      if (widget.me == null) {
                        Navigator.pop(sheetContext);
                        await widget.onLogin();
                        return;
                      }
                      Navigator.pop(sheetContext);
                      if (!mounted) return;
                      await Navigator.push(context, MaterialPageRoute(
                        builder: (_) => ComposePage(
                          api: widget.api,
                          user: widget.me!,
                          initialText: link,
                        ),
                      ));
                    }),
                    actionCircle(Icons.link_outlined, 'لینک کاپي کول', () async {
                      await Clipboard.setData(ClipboardData(text: link));
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                      if (mounted) showAppSnackBar(context, 'د پروفایل لینک کاپي شو.');
                    }),
                    actionCircle(Icons.chat_bubble_outline, 'WhatsApp', () async {
                      final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(link)}');
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }),
                    actionCircle(Icons.send_rounded, 'Telegram', () async {
                      final uri = Uri.parse('https://t.me/share/url?url=${Uri.encodeComponent(link)}');
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }),
                    actionCircle(Icons.more_horiz, 'نور', () => Share.share(link, subject: 'نوا — پروفایل')),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    );
    searchController.dispose();
  }

  void _openFollowList(String type, String userId) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => FollowListPage(
        api: widget.api, userId: userId, type: type,
        onProfile: widget.onProfile, me: widget.me, onLogin: widget.onLogin,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: _xTimelineBackground(context),
        body: const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)),
      );
    }
    final user = obj(data?['user']);
    if (error != null || data == null || txt(user['h']).isEmpty) {
      return Scaffold(
        backgroundColor: _xTimelineBackground(context),
        appBar: AppBar(backgroundColor: _xTimelineBackground(context)),
        body: _ErrorPanel(message: error ?? 'پروفایل ونه موندل شو', retry: load),
      );
    }
    final counts = obj(data!['counts']);
    final own = yes(data!['isMe']);
    final locked = yes(data!['locked']);
    final restricted = yes(user['_restricted']) && !own;
    final following = yes(data!['following']);
    final requested = yes(data!['requested']);
    final birthDate = txt(user['dob'], txt(user['date_of_birth']));
    final profileLocation = txt(user['location']).trim();
    final tabs = <String, String>{
      'posts': 'پوسټونه',
      'replies': 'ځوابونه',
      'reposts': 'بیاپوسټونه',
      'media': 'رسنۍ / ویډیوګانې',
      if (own) 'likes': 'خوښ شوي',
    };

    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      body: RefreshIndicator(
        onRefresh: () => load(refresh: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          controller: _profileScroll,
          slivers: [
          SliverAppBar(
            pinned: true,
            floating: false,
            snap: false,
            expandedHeight: 216,
            collapsedHeight: 64,
            toolbarHeight: 64,
            automaticallyImplyLeading: false,
            backgroundColor: _xTimelineBackground(context),
            foregroundColor: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : Colors.black,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(7),
              child: Material(
                color: Colors.black.withOpacity(.48),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: tr('بېرته'),
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                ),
              ),
            ),
            title: AnimatedOpacity(
              opacity: _profileCollapsed ? 1 : 0,
              duration: const Duration(milliseconds: 160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                VerifiedName.fromUser(
                  user,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${localizeDigits(numOf(counts['posts']).toString())} ${tr('پوسټونه')}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white70
                        : Theme.of(context).hintColor,
                  ),
                ),
              ],
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Material(
                  color: Colors.black.withOpacity(.48),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: tr('لټون'),
                    color: Colors.white,
                    onPressed: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => ExplorePage(
                        api: widget.api,
                        me: widget.me,
                        onLogin: widget.onLogin,
                        onProfile: widget.onProfile,
                        onOpenPost: (postId) => Navigator.push(context, MaterialPageRoute(
                          builder: (_) => PostDetailPage(
                            api: widget.api,
                            postId: postId,
                            me: widget.me,
                            onLogin: widget.onLogin,
                            onProfile: widget.onProfile,
                          ),
                        )),
                      ),
                    )),
                    icon: const Icon(Icons.search_rounded, size: 20),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(0, 8, 8, 8),
                child: Material(
                  color: Colors.black.withOpacity(.48),
                  shape: const CircleBorder(),
                  child: PopupMenuButton<String>(
                    tooltip: tr('د پروفایل نور انتخابونه'),
                    icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
                    onSelected: (action) => profileMenu(action, user, own),
                    itemBuilder: (_) => own
                        ? const [
                            PopupMenuItem(value: 'edit', child: Text('پروفایل سمول')),
                            PopupMenuItem(value: 'copy', child: Text('د پروفایل لینک کاپي')),
                            PopupMenuItem(value: 'share', child: Text('شریکول')),
                            PopupMenuItem(value: 'about', child: Text('د حساب په اړه')),
                          ]
                        : const [
                            PopupMenuItem(value: 'creator-support', child: Text('له جوړوونکي ملاتړ کول')),
                            PopupMenuItem(value: 'follow', child: Text('تعقیبول / لغوه کول')),
                            PopupMenuItem(value: 'mute', child: Text('خاموشول')),
                            PopupMenuItem(value: 'block', child: Text('بلاک کول')),
                            PopupMenuItem(value: 'report', child: Text('د حساب راپور')),
                            PopupMenuItem(value: 'copy', child: Text('د پروفایل لینک کاپي')),
                            PopupMenuItem(value: 'share', child: Text('شریکول')),
                            PopupMenuItem(value: 'about', child: Text('د حساب په اړه')),
                          ],
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    end: 0,
                    height: 174,
                    child: Stack(fit: StackFit.expand, children: [
                      if (txt(user['cover']).isEmpty)
                        Container(color: Theme.of(context).colorScheme.primaryContainer)
                      else
                        DiskCachedImage(
                          widget.api.imageUrl(txt(user['cover'])),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: Theme.of(context).colorScheme.primaryContainer,
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(.42),
                              Colors.transparent,
                              Colors.black.withOpacity(.18),
                            ],
                          ),
                        ),
                      ),
                    ]),
                  ),
                  if (own)
                    PositionedDirectional(
                      end: 14,
                      bottom: 50,
                      child: _profileCameraButton(
                        tooltip: tr('د سرپوښ انځور بدلول'),
                        onPressed: () => unawaited(_editOwnProfile(user)),
                      ),
                    ),
                  PositionedDirectional(
                    start: 14,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: _xTimelineBackground(context),
                        shape: BoxShape.circle,
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _Avatar(api: widget.api, user: user, size: 82),
                          if (own)
                            PositionedDirectional(
                              end: -2,
                              bottom: -2,
                              child: _profileCameraButton(
                                tooltip: tr('د پروفایل انځور بدلول'),
                                size: 29,
                                onPressed: () => unawaited(_editOwnProfile(user)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (!own && !restricted)
                    PositionedDirectional(
                      end: 12,
                      bottom: 20,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _profileActionIcon(
                            icon: Icons.link_outlined,
                            tooltip: tr('شېر'),
                            onPressed: () => profileMenu('share', user, false),
                          ),
                          const SizedBox(width: 8),
                          _profileBellButton(
                            tooltip: tr('د حساب خبرتیاوې'),
                            onPressed: () => unawaited(_showAccountNotificationSheet(user)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Flexible(
                        child: VerifiedName.fromUser(
                          user,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 21),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (own && !yes(user['v']) && txt(user['verified_tier'], 'none') == 'none') ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => VerificationPage(api: widget.api),
                          )),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              border: Border.all(color: Theme.of(context).dividerColor),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_rounded, size: 15, color: verifiedBlue),
                                SizedBox(width: 4),
                                Text('تایید شئ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 1),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '@${txt(user['h'])}',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: Theme.of(context).hintColor),
                    ),
                  ),
                  if (txt(user['bio']).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _InlineTranslatableBio(bio: txt(user['bio'])),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Wrap(spacing: 14, runSpacing: 5, children: [
                      if (profileLocation.isNotEmpty)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.location_on_outlined, size: 16),
                          const SizedBox(width: 3),
                          Text(profileLocation),
                        ]),
                      if (txt(user['website']).isNotEmpty)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.link_outlined, size: 16),
                          const SizedBox(width: 3),
                          InkWell(
                            onTap: () {
                              final raw = txt(user['website']);
                              final uri = Uri.tryParse(
                                raw.startsWith('http') ? raw : 'https://$raw');
                              if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
                                unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
                              }
                            },
                            child: Text(
                              txt(user['website']),
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(color: verifiedBlue,
                                decoration: TextDecoration.underline),
                            ),
                          ),
                        ]),
                    ]),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 15,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (birthDate.isNotEmpty)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.cake_outlined, size: 16, color: Theme.of(context).hintColor),
                          const SizedBox(width: 5),
                          Text(
                            '${formatCalendarDate(birthDate)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ]),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _showProfileAboutSheet(user),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.calendar_month_outlined,
                              size: 16, color: Theme.of(context).hintColor),
                            const SizedBox(width: 5),
                            Text(
                              AppLanguage.current == 'en'
                                  ? 'Joined ${_joinedMonthYear(user['created'] ?? user['created_at'])}'
                                  : '${_joinedMonthYear(user['created'] ?? user['created_at'])} ${tr('یوځای شوی')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(width: 2),
                            Icon(Icons.chevron_right_rounded,
                              size: 17, color: Theme.of(context).hintColor),
                          ]),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(spacing: 17, runSpacing: 6, children: [
                    InkWell(
                      onTap: restricted ? null : () => _openFollowList('following', txt(user['id'])),
                      child: Text('${shortCount(restricted ? 0 : counts['following'])} ${tr('تعقیب')}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    InkWell(
                      onTap: restricted ? null : () => _openFollowList('followers', txt(user['id'])),
                      child: Text('${shortCount(restricted ? 0 : counts['followers'])} ${tr('تعقیبوونکي')}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  if (own)
                    Row(
                      children: [
                        Expanded(child: OutlinedButton(
                          onPressed: () => unawaited(_editOwnProfile(user)),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide(color: Theme.of(context).dividerColor),
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                            minimumSize: const Size(0, 36),
                          ),
                          child: const Text('پروفایل سمول', style: TextStyle(fontWeight: FontWeight.w700)),
                        )),
                        const SizedBox(width: 9),
                        Expanded(child: OutlinedButton(
                          onPressed: () => profileMenu('share', user, true),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide(color: Theme.of(context).dividerColor),
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                            minimumSize: const Size(0, 36),
                          ),
                          child: const Text('شېر کول', style: TextStyle(fontWeight: FontWeight.w700)),
                        )),
                      ],
                    )
                  else if (!restricted)
                    Row(
                      children: [
                        Expanded(child: FilledButton(
                          onPressed: follow,
                          style: FilledButton.styleFrom(
                            backgroundColor: following ? Colors.transparent : brand,
                            foregroundColor: following ? Theme.of(context).colorScheme.onSurface : Colors.white,
                            side: BorderSide(color: following ? Theme.of(context).dividerColor : brand),
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          child: Text(following ? 'تعقیب شوی' : requested ? 'غوښتنه لېږل شوې' : 'تعقیب کړئ'),
                        )),
                        const SizedBox(width: 9),
                        Expanded(child: OutlinedButton.icon(
                          onPressed: () => unawaited(_openProfileMessage(user)),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide(color: Theme.of(context).dividerColor),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(Icons.mail_outline_rounded, size: 18),
                          label: const Text('پیغام'),
                        )),
                      ],
                    ),
                  const SizedBox(height: 7),
                ],
              ),
            ),
          ),
          if (restricted)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.45),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(.6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'حساب بند شوی دی',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      () {
                        final r = txt(user['_moderation_reason']).trim();
                        if (r.isEmpty || r == 'بند شو') {
                          return 'دا حساب د نوا د اصولو او قوانینو د سرغړونې له امله بند شوی دی.';
                        }
                        return r;
                      }(),
                      style: TextStyle(
                        height: 1.55,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (locked)
            const SliverToBoxAdapter(
              child: _EmptyPanel('دا شخصي حساب دی. د پوسټونو لیدلو لپاره د تعقیب غوښتنه واستوئ.'),
            )
          else ...[
            SliverPersistentHeader(
              pinned: true,
              delegate: _FeedTabsDelegate(
                child: Container(
                  decoration: BoxDecoration(
                    color: _xTimelineBackground(context),
                    border: Border(
                      bottom: BorderSide(color: _xTimelineDivider(context), width: .6),
                    ),
                  ),
                  child: Row(
                    children: tabs.entries.map((entry) {
                      final iconData = entry.key == 'posts'
                          ? Icons.article_outlined
                          : entry.key == 'replies'
                              ? Icons.chat_bubble_outline_rounded
                              : entry.key == 'reposts'
                                  ? Icons.repeat_rounded
                                  : entry.key == 'media'
                                      ? Icons.play_circle_outline_rounded
                                      : Icons.favorite_border_rounded;
                      final isActiveTab = tab == entry.key;
                      return Expanded(
                        flex: isActiveTab ? 2 : 1,
                        child: InkWell(
                          onTap: () async {
                            if (isActiveTab) return;
                            setState(() { tab = entry.key; loading = true; });
                            await load();
                          },
                          child: SizedBox(
                            height: 50,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          iconData,
                                          size: 21,
                                          color: isActiveTab
                                              ? verifiedBlue
                                              : Theme.of(context).hintColor,
                                        ),
                                        if (isActiveTab) ...[
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              entry.value,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              softWrap: false,
                                              style: TextStyle(
                                                color: Theme.of(context).colorScheme.onSurface,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                Container(
                                  height: 3, width: isActiveTab ? 54 : 0,
                                  decoration: BoxDecoration(
                                    color: isActiveTab ? brand : Colors.transparent,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            if (posts.isEmpty)
              const SliverToBoxAdapter(child: _EmptyPanel('لا پوسټ نشته.'))
            else if (tab == 'media')
              SliverPadding(
                padding: const EdgeInsets.all(2),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final mediaPost = obj(posts[index]);
                      final images = RasanayApi.list(mediaPost['images'])
                          .map((value) => txt(value))
                          .where((value) => value.isNotEmpty)
                          .toList();
                      if (images.isEmpty && txt(mediaPost['img']).isNotEmpty) {
                        images.add(txt(mediaPost['img']));
                      }
                      final videoPath = txt(mediaPost['video'], txt(mediaPost['video_path']));
                      final isVideo = videoPath.isNotEmpty;
                      final thumbnail = images.isNotEmpty
                          ? images.first
                          : txt(mediaPost['thumbnail'], txt(mediaPost['video_thumbnail']));
                      final duration = numOf(mediaPost['video_duration'] ?? mediaPost['duration']);
                      final durationLabel = duration > 0
                          ? '${duration ~/ 60}:${(duration % 60).toString().padLeft(2, '0')}'
                          : 'ویډیو';
                      return InkWell(
                        onTap: () {
                          if (isVideo) {
                            final videos = posts.map(obj).where((item) =>
                              txt(item['video'], txt(item['video_path'])).isNotEmpty).toList();
                            final start = videos.indexWhere((item) =>
                              txt(item['id']) == txt(mediaPost['id']));
                            if (start >= 0) {
                              Navigator.push(context, MaterialPageRoute(
                                builder: (_) => VideoSwipePlayerPage(
                                  api: widget.api,
                                  posts: videos,
                                  startIndex: start,
                                  me: widget.me,
                                  onLogin: widget.onLogin,
                                  onProfile: widget.onProfile,
                                ),
                              ));
                            }
                          } else if (images.isNotEmpty) {
                            Navigator.push(context, MaterialPageRoute(
                              builder: (_) => PhotoViewerPage(api: widget.api, paths: images, postId: txt(mediaPost['id'])),
                            ));
                          } else {
                            Navigator.push(context, MaterialPageRoute(
                              builder: (_) => PostDetailPage(
                                api: widget.api,
                                postId: txt(mediaPost['id']),
                                me: widget.me,
                                onLogin: widget.onLogin,
                                onProfile: widget.onProfile,
                              ),
                            ));
                          }
                        },
                        child: Stack(fit: StackFit.expand, children: [
                          Container(
                            color: const Color(0xFF202327),
                            child: thumbnail.isNotEmpty
                                ? DiskCachedImage(
                                    widget.api.imageUrl(thumbnail),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Center(
                                      child: Icon(Icons.broken_image_outlined, color: Colors.white54),
                                    ),
                                  )
                                : Center(
                                    child: Icon(
                                      isVideo ? Icons.play_circle_outline_rounded : Icons.image_outlined,
                                      size: 38,
                                      color: Colors.white70,
                                    ),
                                  ),
                          ),
                          if (isVideo)
                            PositionedDirectional(
                              start: 5,
                              bottom: 5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(.72),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  const Icon(Icons.play_arrow_rounded, size: 13, color: Colors.white),
                                  Text(durationLabel, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                                ]),
                              ),
                            ),
                          if (isVideo || numOf(mediaPost['views']) > 0)
                            PositionedDirectional(
                              end: 5,
                              bottom: 5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(.72),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  const Icon(Icons.visibility_outlined, size: 12, color: Colors.white),
                                  const SizedBox(width: 3),
                                  Text(shortCount(mediaPost['views']), style: const TextStyle(color: Colors.white, fontSize: 10)),
                                ]),
                              ),
                            ),
                        ]),
                      );
                    },
                    childCount: posts.length,
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final post = obj(posts[index]);
                    if (tab == 'replies') {
                      final replyUser = obj(post['user']);
                      final replyTo = obj(post['reply_to']);
                      final parentPost = obj(post['parent_post']);
                      final parentUser = obj(parentPost['user']);
                      final parentPics = RasanayApi.list(parentPost['images']).map((e) => txt(e)).where((e) => e.isNotEmpty).toList();
                      if (parentPics.isEmpty && txt(parentPost['img']).isNotEmpty) parentPics.add(txt(parentPost['img']));
                      return InkWell(
                        onTap: () => Navigator.push(context, MaterialPageRoute(
                          builder: (_) => PostDetailPage(
                            api: widget.api,
                            postId: txt(post['post_id']),
                            me: widget.me,
                            onLogin: widget.onLogin,
                            onProfile: widget.onProfile,
                          ),
                        )),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 14),
                          decoration: BoxDecoration(
                            color: _xTimelineBackground(context),
                            border: Border(bottom: BorderSide(
                              color: _xTimelineDivider(context),
                              width: .5,
                            )),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Column(
                                    children: [
                                      _Avatar(api: widget.api, user: parentUser.isNotEmpty ? parentUser : replyTo, size: 40),
                                      Container(
                                        width: 2,
                                        height: 36,
                                        margin: const EdgeInsets.only(top: 4),
                                        decoration: BoxDecoration(
                                          color: _xTimelineDivider(context),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                txt(parentUser['n'], txt(replyTo['name'])),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: Text(
                                                '@${txt(parentUser['h'], txt(replyTo['handle']))}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textDirection: TextDirection.ltr,
                                                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12, fontWeight: FontWeight.w600),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          txt(parentPost['text'], txt(post['post_preview'])),
                                          style: const TextStyle(height: 1.45, fontSize: 15),
                                        ),
                                        if (parentPics.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 8),
                                            child: _PhotoGrid(api: widget.api, paths: parentPics.take(4).toList(), postId: txt(parentPost['id'])),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _Avatar(api: widget.api, user: replyUser, size: 40),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        VerifiedName.fromUser(
                                          replyUser,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                        ),
                                        Text(
                                          '@${txt(replyUser['h'])} · ${relativeTime(post['t'])}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textDirection: TextDirection.ltr,
                                          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12, fontWeight: FontWeight.w600),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(txt(post['text']), style: const TextStyle(height: 1.45, fontSize: 15)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return PostCard(
                      key: ValueKey(txt(post['id'])),
                      api: widget.api,
                      post: post,
                      me: widget.me,
                      onLogin: widget.onLogin,
                      onProfile: widget.onProfile,
                      onOpen: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => PostDetailPage(
                          api: widget.api,
                          postId: txt(post['id']),
                          me: widget.me,
                          onLogin: widget.onLogin,
                          onProfile: widget.onProfile,
                        ),
                      )),
                      onOpenVideo: () {
                        final videos = posts.map(obj).where((item) =>
                          txt(item['video'], txt(item['video_path'])).isNotEmpty).toList();
                        final start = videos.indexWhere((item) =>
                          txt(item['id']) == txt(post['id']));
                        if (start >= 0) {
                          Navigator.push(context, MaterialPageRoute(
                            builder: (_) => VideoSwipePlayerPage(
                              api: widget.api,
                              posts: videos,
                              startIndex: start,
                              me: widget.me,
                              onLogin: widget.onLogin,
                              onProfile: widget.onProfile,
                            ),
                          ));
                        }
                      },
                      onUpdated: (_) => load(),
                    );
                  },
                  childCount: posts.length,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _profileScroll.removeListener(_profileScrollChanged);
    _profileScroll.dispose();
    super.dispose();
  }
}

class FollowListPage extends StatefulWidget {
  const FollowListPage({
    super.key, required this.api, required this.userId, required this.type,
    required this.onProfile, required this.me, required this.onLogin,
  });
  final RasanayApi api;
  final String userId;
  final String type;
  final ValueChanged<String> onProfile;
  final Map<String, dynamic>? me;
  final LoginAction onLogin;

  @override
  State<FollowListPage> createState() => _FollowListPageState();
}
class _FollowListPageState extends State<FollowListPage> {
  static const tabs = <String, String>{
    'verified_followers': 'تایید شوي تعقیبوونکي',
    'followers_you_know': 'ګډ تعقیبوونکي',
    'followers': 'تعقیبوونکي',
    'following': 'تعقیب شوي',
  };
  late String selectedTab;
  List<dynamic> users = [];
  bool loading = true, busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    selectedTab = tabs.containsKey(widget.type) ? widget.type : 'followers';
    load();
  }

  Future<void> load({bool refresh = false}) async {
    if (!mounted) return;
    setState(() {
      loading = !refresh || users.isEmpty;
      error = null;
    });
    try {
      final result = await widget.api.followList(widget.userId, selectedTab);
      if (mounted) setState(() { users = result; loading = false; error = null; });
    } catch (e) {
      if (mounted) {
        final keepExisting = refresh && users.isNotEmpty;
        setState(() {
          loading = false;
          if (!keepExisting) error = e.toString();
        });
        if (keepExisting) {
          showAppSnackBar(context, 'د لېست تازه کول ونه شول. اړیکه وګورئ او بیا هڅه وکړئ.');
        }
      }
    }
  }

  Future<void> toggleFollow(Map<String, dynamic> user) async {
    if (busy) return;
    if (widget.me == null) { await widget.onLogin(); return; }
    final uid = txt(user['id']);
    if (txt(widget.me?['id'], txt(widget.me?['uid'])) == uid) return;
    unawaited(HapticFeedback.selectionClick());
    final wasFollowing = yes(user['followed_by_me']);
    setState(() {
      user['followed_by_me'] = !wasFollowing;
    });
    try {
      final result = await widget.api.follow(uid);
      if (!mounted) return;
      if (txt(obj(result)['status']) == 'requested') {
        setState(() => user['followed_by_me'] = false);
        showAppSnackBar(context, 'د تعقیب غوښتنه واستول شوه.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => user['followed_by_me'] = wasFollowing);
        showAppSnackBar(context, '$e');
      }
    }
  }

  Widget _userRow(Map<String, dynamic> user) {
    final followsMe = yes(user['follows_me']);
    final followedByMe = yes(user['followed_by_me']);
    final own = txt(widget.me?['id'], txt(widget.me?['uid'])) == txt(user['id']);
    final label = followedByMe ? 'تعقیبوئ' : followsMe ? 'بېرته تعقیب' : 'تعقیب';
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          onTap: () => widget.onProfile(txt(user['h'])),
          child: _Avatar(api: widget.api, user: user, size: 48),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: InkWell(
            onTap: () => widget.onProfile(txt(user['h'])),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (followsMe)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('تاسو تعقیبوي', style: TextStyle(
                    color: Theme.of(context).hintColor, fontSize: 11,
                  )),
                ),
              VerifiedName(
                name: txt(user['n']),
                verified: yes(user['v']),
                verifiedTier: txt(user['verified_tier'], 'blue'),
                miniBadge: txt(user['mini_badge']),
                miniBadgeLogo: txt(user['organization_logo']),
                isSpokesperson: yes(user['is_spokesperson']),
                organizationName: txt(user['organization_name']),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Directionality(textDirection: TextDirection.ltr, child: Text('@${txt(user['h'])}',
                style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12))),
              if (txt(user['bio']).trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(txt(user['bio']), maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.35)),
                ),
            ]),
          ),
        ),
        if (!own) Padding(
          padding: const EdgeInsetsDirectional.only(start: 6),
          child: OutlinedButton(
            onPressed: busy ? null : () => toggleFollow(user),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
              shape: const StadiumBorder(),
            ),
            child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      surfaceTintColor: Colors.transparent,
      title: const Text('تعقیبوونکي او تعقیب شوي'),
    ),
    body: Column(children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: tabs.entries.map((entry) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(7, 8, 2, 5),
          child: ChoiceChip(
            label: Text(entry.value, style: const TextStyle(fontSize: 12)),
            selected: selectedTab == entry.key,
            onSelected: (selected) {
              if (!selected || selectedTab == entry.key) return;
              setState(() => selectedTab = entry.key);
              load();
            },
          ),
        )).toList()),
      ),
      const Divider(height: 1),
      Expanded(
        child: loading
          ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
          : error != null
            ? _ErrorPanel(message: error!, retry: load)
            : RefreshIndicator(
                onRefresh: () => load(refresh: true),
                child: users.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 120),
                          _EmptyPanel('دا لېست تش دی.'),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: users.length,
                        separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                        itemBuilder: (context, index) => _userRow(obj(users[index])),
                      ),
              ),
      ),
    ]),
  );
}


class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.api,
    required this.user,
    this.currentUser,
  });
  final RasanayApi api;
  final Map<String, dynamic> user;
  final Map<String, dynamic>? currentUser;
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}
class _EditProfilePageState extends State<EditProfilePage> {
  late final name = TextEditingController(text: txt(widget.user['n']));
  late final bio = TextEditingController(text: txt(widget.user['bio']));
  late final website = TextEditingController(text: txt(widget.user['website']));
  late final location = TextEditingController(text: txt(widget.user['location']));
  String? avatar;
  String? cover;
  DateTime? birthDate;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    loadBirthDate();
  }

  Future<void> loadBirthDate() async {
    try {
      final settings = await widget.api.settings();
      final raw = txt(settings['date_of_birth']);
      final parsed = DateTime.tryParse(raw);
      if (mounted && parsed != null) setState(() => birthDate = parsed);
    } catch (_) {}
  }

  String _birthDateIso(DateTime value) =>
      value.year.toString().padLeft(4, '0') + '-' +
      value.month.toString().padLeft(2, '0') + '-' +
      value.day.toString().padLeft(2, '0');

  Future<void> chooseBirthDate() async {
    final now = DateTime.now();
    final chosen = await showDatePicker(
      context: context,
      initialDate: birthDate ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year - 16, now.month, now.day),
      helpText: tr('د زېږون نېټه'),
    );
    if (chosen != null && mounted) setState(() => birthDate = chosen);
  }

  Future<void> pick(bool isCover) async {
    final source = await chooseImageSource(
      context,
      title: isCover ? 'د سر انځور وټاکئ' : 'د پروفایل انځور وټاکئ',
    );
    if (!mounted || source == null) return;
    final file = await ImagePicker().pickImage(
      source: source,
      imageQuality: 90,
      maxWidth: isCover ? 1600 : 900,
      maxHeight: isCover ? 900 : 900,
    );
    if (!mounted || file == null) return;
    final data = await compressImage(file);
    if (mounted) {
      setState(() { if (isCover) cover = data; else avatar = data; });
    }
  }

  Widget _coverPreview() {
    if (cover != null) return Image.memory(cachedPreviewBytes(cover!), fit: BoxFit.cover);
    final path = txt(widget.user['cover']);
    if (path.isEmpty) return Container(color: Theme.of(context).colorScheme.surfaceContainerHighest);
    return DiskCachedImage(widget.api.imageUrl(path), fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(color: Theme.of(context).colorScheme.surfaceContainerHighest));
  }

  Widget _avatarPreview() {
    if (avatar != null) return Image.memory(cachedPreviewBytes(avatar!), fit: BoxFit.cover);
    final path = txt(widget.user['avatar']);
    if (path.isEmpty) return const Center(child: Icon(Icons.person_outline, size: 42));
    return DiskCachedImage(widget.api.imageUrl(path), fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.person_outline, size: 42)));
  }

  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final previousAvatar = txt(widget.user['avatar']);
      final previousCover = txt(widget.user['cover']);
      final response = await widget.api.updateProfile({
        'n': name.text.trim(),
        'bio': bio.text.trim(),
        'website': website.text.trim(),
        'location': location.text.trim(),
        if (birthDate != null) 'dob': _birthDateIso(birthDate!),
        if (avatar != null) 'avatar': avatar,
        if (cover != null) 'cover': cover,
      });

      final serverUser = extractUser(response['user'] ?? response['profile'] ?? response);
      final updated = <String, dynamic>{
        ...widget.user,
        if (serverUser != null) ...serverUser,
        'n': name.text.trim(),
        'bio': bio.text.trim(),
        'website': website.text.trim(),
        'location': location.text.trim(),
        if (birthDate != null) 'dob': _birthDateIso(birthDate!),
      };
      if (serverUser == null) {
        for (final key in const ['avatar', 'cover']) {
          if (response.containsKey(key)) updated[key] = response[key];
        }
      }
      widget.user.addAll(updated);
      final currentId = txt(widget.currentUser?['id'], txt(widget.currentUser?['uid']));
      if (widget.currentUser != null &&
          currentId.isNotEmpty &&
          currentId == txt(updated['id'], txt(updated['uid']))) {
        widget.currentUser!.addAll(updated);
      }

      await widget.api.invalidateProfileImages([
        previousAvatar,
        previousCover,
        txt(updated['avatar']),
        txt(updated['cover']),
      ]);
      widget.api.clearSwr();

      if (mounted) {
        showAppSnackBar(context, 'پروفایل تازه شو.');
        Navigator.pop(context, updated);
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('پروفایل سمول'), actions: [
      TextButton(
        onPressed: busy ? null : save,
        child: busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('خوندي کول'),
      ),
    ]),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const SizedBox(height: 12),
      SizedBox(
        height: 220,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            top: 0, left: 0, right: 0, height: 174,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(fit: StackFit.expand, children: [
                _coverPreview(),
                PositionedDirectional(end: 10, bottom: 10,
                  child: Material(
                    color: Colors.black54, shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: tr('د سر انځور وټاکئ'),
                      onPressed: busy ? null : () => pick(true),
                      icon: const Icon(Icons.camera_alt_outlined, color: Colors.white),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          PositionedDirectional(start: 16, bottom: 0,
            child: Container(
              width: 104, height: 104, padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                shape: BoxShape.circle,
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
              ),
              child: Stack(children: [
                Positioned.fill(child: ClipOval(child: _avatarPreview())),
                PositionedDirectional(end: 0, bottom: 0,
                  child: Material(
                    color: brand, shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: tr('د پروفایل انځور وټاکئ'),
                      onPressed: busy ? null : () => pick(false),
                      icon: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 18),
                      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
      TextField(controller: name, textDirection: AppLanguage.direction, textAlign: TextAlign.start, decoration: InputDecoration(labelText: tr('نوم'))),
      TextField(controller: bio, textDirection: AppLanguage.direction, textAlign: TextAlign.start, maxLength: 160, maxLines: 3, decoration: InputDecoration(labelText: tr('لنډه پېژندنه'))),
      TextField(controller: website, textDirection: AppLanguage.direction, textAlign: TextAlign.start, decoration: InputDecoration(labelText: tr('وېبپاڼه'))),
      TextField(controller: location, textDirection: AppLanguage.direction, textAlign: TextAlign.start, decoration: InputDecoration(labelText: tr('ځای'))),
      Card(
        child: ListTile(
          leading: const Icon(Icons.cake_outlined),
          title: const Text('د زېږون نېټه'),
          subtitle: Text(
            birthDate == null
                ? 'معلومات نه دي ورکړل شوي'
                : formatCalendarDate(birthDate),
          ),
          trailing: const Icon(Icons.edit_calendar_outlined),
          onTap: busy ? null : chooseBirthDate,
        ),
      ),

      if (busy) const LinearProgressIndicator(),
    ]),
  );
  @override
  void dispose() { name.dispose(); bio.dispose(); website.dispose(); location.dispose(); super.dispose(); }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    required this.api,
    required this.onOpenPost,
    required this.onProfile,
    required this.isActive,
    required this.onRead,
  });
  final RasanayApi api;
  final ValueChanged<String> onOpenPost;
  final ValueChanged<String> onProfile;
  final bool isActive;
  final Future<void> Function() onRead;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}
class _NotificationsPageState extends State<NotificationsPage> {
  int _epoch = 0;
  List<dynamic> items = [];
  bool loading = true;
  bool refreshing = false;
  bool more = false;
  String? cursor;
  String? error;
  String tab = 'all';

  @override
  void initState() {
    super.initState();
    _epoch = widget.api.swrEpoch;
    final c = widget.api.swr['notifications'];
    if (c != null) { items = c; loading = false; }

    if (widget.isActive) load(refresh: true);
  }

  @override
  void didUpdateWidget(covariant NotificationsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) load(refresh: true);
  }

  Future<void> load({bool refresh = false}) async {
    if (refresh) cursor = null;
    if (mounted) setState(() {
      loading = items.isEmpty;
      refreshing = refresh && items.isNotEmpty;
      error = null;
    });
    try {
      if (widget.isActive) {
        try {
          await widget.api.markNotificationsRead();
          if (mounted) await widget.onRead();
        } catch (_) {
          // Keep the notification list usable if marking read fails temporarily.
        }
      }
      final data = await widget.api.notifications(
        cursor: refresh ? null : cursor,
        tab: tab == 'mentions' ? 'mentions' : 'all',
      );
      final fetchedValues = RasanayApi.list(data['items']);
      const priorityTypes = <String>{
        'follow', 'follow_accepted', 'mention', 'reply', 'quote',
        'verification', 'moderation',
      };
      final values = tab == 'important'
          ? fetchedValues.where((value) => priorityTypes.contains(txt(obj(value)['type']))).toList()
          : fetchedValues;
      final readValues = values.map((value) {
        final item = Map<String, dynamic>.from(obj(value));
        item['read'] = widget.isActive || yes(item['read']);
        return item;
      }).toList();
      if (!mounted) return;
      setState(() {
        if (refresh || cursor == null) items = readValues;
        else items.addAll(readValues);
        cursor = data['next_cursor']?.toString();
        more = yes(data['has_more']);
        loading = false;
        refreshing = false;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() {
        loading = false;
        refreshing = false;
        error = e.toString();
      });
    }
  }

  Future<void> markAllRead() async {
    try {
      await widget.api.markNotificationsRead();
      if (!mounted) return;
      setState(() {
        items = items.map((v) {
          final n = Map<String, dynamic>.from(obj(v));
          n['read'] = true;
          return n;
        }).toList();
      });
      await widget.onRead();
      showAppSnackBar(context, 'ټولې خبرتیاوې لوستل شوې نښه شوې.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Map<String, dynamic> _notificationActor(Map<String, dynamic> n) {
    final actors = RasanayApi.list(n['actors']);
    return actors.isNotEmpty ? obj(actors.first) : obj(n['user']);
  }

  String _notificationActorLabel(Map<String, dynamic> n) {
    final actor = _notificationActor(n);
    final count = numOf(n['actor_count']);
    final moreText = count > 1
        ? ' ${tr('او')} ${localizeDigits('${count - 1}')} ${tr('نور')}'
        : '';
    return '${txt(actor['n'], tr('یو کارن'))}$moreText';
  }

  String _notificationVerb(Map<String, dynamic> n) {
    const verbs = {
      'like': 'ستاسې پوسټ یې خوښ کړ',
      'repost': 'ستاسې پوسټ یې بیا خپور کړ',
      'quote': 'ستاسې پوسټ یې اقتباس کړ',
      'reply': 'ستاسې پوسټ ته یې ځواب ورکړ',
      'follow': 'تاسې یې تعقیب کړل',
      'follow_accepted': 'ستاسې د تعقیب غوښتنه ومنل شوه',
      'mention': 'تاسې یې یاد کړي یاست',
      'message': 'تاسې ته یې پیغام ولېږه',
      'welcome': 'نوا ته ښه راغلاست',
      'verification': 'د حساب د تایید په اړه پرېکړه وشوه',
      'moderation': 'د حساب په اړه مهمه خبرتیا',
    };
    return tr(verbs[txt(n['type'])] ?? txt(n['detail']));
  }

  @override
  void dispose() {
    if (_epoch == widget.api.swrEpoch) { if (tab != 'important' && items.isNotEmpty) widget.api.swr['notifications'] = items; }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 4),
          child: Row(
            children: [
              Expanded(child: _FeedTab(
                label: 'ټول',
                active: tab == 'all',
                onTap: () {
                  if (tab == 'all') return;
                  setState(() => tab = 'all');
                  load(refresh: true);
                },
              )),
              Expanded(child: _FeedTab(
                label: 'لومړیتوب',
                active: tab == 'important',
                onTap: () {
                  if (tab == 'important') return;
                  setState(() => tab = 'important');
                  load(refresh: true);
                },
              )),
              Expanded(child: _FeedTab(
                label: 'یادونې',
                active: tab == 'mentions',
                onTap: () {
                  if (tab == 'mentions') return;
                  setState(() => tab = 'mentions');
                  load(refresh: true);
                },
              )),
              IconButton(
                tooltip: tr('ټولې لوستل شوې نښه کول'),
                onPressed: markAllRead,
                icon: const Icon(Icons.done_all_rounded),
              ),
            ],
          ),
        ),
        if (refreshing) const LinearProgressIndicator(minHeight: 2),
        if (error != null && items.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 12, 4),
            child: Row(children: [
              Expanded(child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              TextButton(onPressed: () => load(refresh: true), child: Text(tr('بیا هڅه'))),
            ]),
          ),
        Expanded(
          child: items.isEmpty
              ? loading
                  ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
                  : error != null
                      ? _ErrorPanel(message: error!, retry: () => load(refresh: true))
                      : more
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(tr('په دې پاڼه کې لومړیتوب خبرتیا نشته.')),
                                    TextButton(
                                      onPressed: () => load(),
                                      child: const Text('نورې خبرتیاوې ولټوئ'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : const _EmptyPanel('اوس خبرتیا نشته.')
              : RefreshIndicator(
                          onRefresh: () => load(refresh: true),
                          child: ListView.separated(
                            itemCount: items.length + (more ? 1 : 0),
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              if (index >= items.length) {
                                return TextButton(
                                  onPressed: () => load(),
                                  child: Text(tr('نورې خبرتیاوې')),
                                );
                              }
                              final n = obj(items[index]);
                              final u = obj(n['user']);
                              final post = obj(n['post']);
                              if (txt(n['type']) == 'highlight') {
                                final postImg = txt(post['img']);
                                return InkWell(
                                  onTap: () {
                                    if (txt(n['post_id']).isNotEmpty) {
                                      widget.onOpenPost(txt(n['post_id']));
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Padding(
                                          padding: EdgeInsets.only(top: 4),
                                          child: Icon(Icons.auto_awesome_rounded, color: Color(0xFF794BC4), size: 24),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              _Avatar(api: widget.api, user: u, size: 32),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: VerifiedName.fromUser(
                                                      u,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                                                    ),
                                                  ),
                                                  Text(
                                                    ' · ${relativeTime(n['t'])}',
                                                    style: const TextStyle(fontSize: 13, color: Color(0xFF71767B)),
                                                  ),
                                                ],
                                              ),
                                              if (txt(post['text']).isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  txt(post['text']),
                                                  maxLines: 3,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 14, color: Color(0xFF8B98A5)),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (postImg.isNotEmpty) ...[
                                          const SizedBox(width: 10),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(10),
                                            child: Image(
                                              image: diskCachedImageProvider(widget.api.imageUrl(postImg)),
                                              width: 54,
                                              height: 54,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              }
                              final actors = RasanayApi.list(n['actors']).map(obj).toList();
                              final nType = txt(n['type']);
                              final isUnread = !yes(n['read']);
                              final postImg = txt(post['img']);
                              final IconData typeIcon;
                              final Color typeColor;
                              if (nType == 'like') {
                                typeIcon = Icons.favorite_rounded;
                                typeColor = const Color(0xFFF91880);
                              } else if (nType == 'repost' || nType == 'quote') {
                                typeIcon = Icons.repeat_rounded;
                                typeColor = const Color(0xFF00BA7C);
                              } else if (nType == 'follow' || nType == 'follow_accepted') {
                                typeIcon = Icons.person_rounded;
                                typeColor = brand;
                              } else if (nType == 'mention') {
                                typeIcon = Icons.alternate_email_rounded;
                                typeColor = brand;
                              } else {
                                typeIcon = Icons.notifications_rounded;
                                typeColor = brand;
                              }
                              final displayActors = actors.isNotEmpty ? actors : (u.isNotEmpty ? [u] : <Map<String, dynamic>>[]);
                              return InkWell(
                                onTap: () {
                                  if (txt(n['post_id']).isNotEmpty) {
                                    widget.onOpenPost(txt(n['post_id']));
                                  } else if (txt(u['h']).isNotEmpty) {
                                    widget.onProfile(txt(u['h']));
                                  }
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isUnread ? brand.withOpacity(0.10) : null,
                                    border: isUnread
                                        ? const BorderDirectional(start: BorderSide(color: brand, width: 3))
                                        : null,
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Icon(typeIcon, color: typeColor, size: 22),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (displayActors.isNotEmpty) ...[
                                              Wrap(
                                                spacing: 4,
                                                runSpacing: 4,
                                                children: [
                                                  for (final actor in displayActors.take(6))
                                                    _Avatar(api: widget.api, user: actor, size: 32),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                            ],
                                            Wrap(
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              spacing: 4,
                                              children: [
                                                VerifiedName.fromUser(
                                                  {
                                                    ..._notificationActor(n),
                                                    'n': _notificationActorLabel(n),
                                                  },
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontWeight: isUnread ? FontWeight.w800 : FontWeight.w700,
                                                  ),
                                                ),
                                                Text(
                                                  _notificationVerb(n),
                                                  softWrap: true,
                                                  maxLines: 3,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 13.5),
                                                ),
                                                Text(
                                                  '· ${relativeTime(n['t'])}',
                                                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF71767B)),
                                                ),
                                                if (isUnread)
                                                  Container(
                                                    margin: const EdgeInsetsDirectional.only(start: 3),
                                                    width: 7,
                                                    height: 7,
                                                    decoration: const BoxDecoration(
                                                      color: brand,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            if (post.isNotEmpty && txt(post['text']).isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                txt(post['text']),
                                                maxLines: 3,
                                                softWrap: true,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 13.5, color: Color(0xFF8B98A5)),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (postImg.isNotEmpty) ...[
                                        const SizedBox(width: 10),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(10),
                                          child: Image(
                                            image: diskCachedImageProvider(widget.api.imageUrl(postImg)),
                                            width: 50,
                                            height: 50,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }
}

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key, required this.api, required this.userId, required this.onProfile, required this.onRead});
  final RasanayApi api;
  final String userId;
  final ValueChanged<String> onProfile;
  final Future<void> Function() onRead;
  @override
  State<ChatsPage> createState() => _ChatsPageState();
}
class _ChatsPageState extends State<ChatsPage> {
  List<dynamic> chats = [];
  bool loading = true;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    final cached = widget.api.swr['chats'];
    if (cached != null) { chats = cached; loading = false; }
    try {
      final values = await widget.api.chats();
      widget.api.swr['chats'] = values;
      if (mounted) setState(() { chats = values; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }

  void _toast(Object message) {
    if (!mounted) return;
    showAppSnackBar(context, '$message');
  }

  Future<void> _createGroup() async {
    final title = TextEditingController();
    final people = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نوی ګروپي چټ'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, maxLength: 80,
            decoration: InputDecoration(labelText: tr('د ګروپ نوم'))),
          const SizedBox(height: 8),
          TextField(controller: people, maxLines: 3,
            decoration: InputDecoration(
              labelText: tr('د غړو کارن نومونه'),
              hintText: tr('@user1، @user2'),
              helperText: tr('د غړو کارن نومونه په کامه سره جلا کړئ.'),
            )),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('جوړول')),
        ],
      ),
    );
    if (accepted != true) {
      title.dispose();
      people.dispose();
      return;
    }
    final groupTitle = title.text.trim();
    final handles = people.text.split(RegExp(r'[,،\n]'))
        .map((value) => value.trim().replaceFirst(RegExp(r'^@'), ''))
        .where((value) => value.isNotEmpty).toSet().toList();
    title.dispose();
    people.dispose();
    if (groupTitle.isEmpty || handles.isEmpty) {
      _toast('د ګروپ نوم او لږ تر لږه یو غړی ولیکئ.');
      return;
    }
    try {
      final ids = <String>[];
      for (final handle in handles.take(49)) {
        final profile = await widget.api.profile(handle);
        final user = obj(profile['user']);
        final id = txt(user['id'], txt(user['uid']));
        if (id.isEmpty) throw ApiException('د @$handle حساب ونه موندل شو.');
        ids.add(id);
      }
      final created = await widget.api.createGroup(title: groupTitle, memberIds: ids);
      final group = obj(created['group']);
      await load();
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => GroupDmPage(api: widget.api, groupId: txt(group['id']),
          title: txt(group['title'], groupTitle), userId: widget.userId),
      ));
      await load();
    } catch (e) {
      _toast(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userId.isNotEmpty && !DmPinLockScreen.isUnlockedFor(widget.userId)) {
      return DmPinLockScreen(
        api: widget.api, userId: widget.userId,
        onUnlocked: () { if (!mounted) return; setState(() {}); load(); },
      );
    }
    if (loading) return const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2));
    if (error != null) return _ErrorPanel(message: error!, retry: load);
    return Stack(children: [
      RefreshIndicator(
        onRefresh: load,
        child: chats.isEmpty
            ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: const [
                SizedBox(height: 180), _EmptyPanel('تر اوسه پیغامونه نشته.'),
              ])
            : ListView.separated(
                itemCount: chats.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final c = obj(chats[i]);
                  if (txt(c['type']) == 'group') {
                    return ListTile(
                      tileColor: numOf(c['unread']) > 0 ? brand.withOpacity(.08) : null,
                      leading: const CircleAvatar(child: Icon(Icons.groups_outlined)),
                      title: Text(txt(c['title']), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(txt(c['last'], numOf(c['member_count']).toString() + ' غړي'),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: numOf(c['unread']) > 0
                          ? CircleAvatar(radius: 12, backgroundColor: Colors.red,
                              child: Text(fa(numOf(c['unread']).toString()),
                                style: const TextStyle(color: Colors.white, fontSize: 10)))
                          : null,
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => GroupDmPage(api: widget.api, groupId: txt(c['id']),
                          title: txt(c['title']), userId: widget.userId),
                      )).then((_) => load()),
                    );
                  }
                  final u = obj(c['user']);
                  return ListTile(
                    tileColor: numOf(c['unread']) > 0 ? brand.withOpacity(.08) : null,
                    leading: _Avatar(api: widget.api, user: u),
                    title: Row(children: [
                      Expanded(child: VerifiedName(
                        name: txt(u['n']), verified: yes(u['v']),
                        verifiedTier: txt(u['verified_tier'], 'blue'),
                        miniBadge: txt(u['mini_badge']), miniBadgeLogo: txt(u['organization_logo']),
                        isSpokesperson: yes(u['is_spokesperson']),
                        organizationName: txt(u['organization_name']),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      )),
                      if (numOf(c['unread']) > 0)
                        const Padding(padding: EdgeInsetsDirectional.only(start: 6),
                          child: Icon(Icons.circle, color: brand, size: 7)),
                    ]),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (txt(u['h']).isNotEmpty)
                        Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(u['h']),
                          style: Theme.of(context).textTheme.bodySmall)),
                      Text(txt(c['last']), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                    trailing: numOf(c['unread']) > 0
                        ? CircleAvatar(radius: 12, backgroundColor: Colors.red,
                            child: Text(fa(numOf(c['unread']).toString()),
                              style: const TextStyle(color: Colors.white, fontSize: 10)))
                        : null,
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => ThreadPage(api: widget.api, user: u,
                        onRead: widget.onRead, onProfile: widget.onProfile),
                    )).then((_) => load()),
                  );
                },
              ),
      ),
      PositionedDirectional(end: 16, bottom: 16,
        child: FloatingActionButton(
          heroTag: 'create-group-dm', tooltip: tr('ګروپي چټ جوړول'),
          onPressed: _createGroup, child: const Icon(Icons.group_add_outlined),
        )),
    ]);
  }
}

class ThreadPage extends StatefulWidget {
  const ThreadPage({
    super.key,
    required this.api,
    required this.user,
    this.onRead,
    this.onProfile,
  });
  final RasanayApi api;
  final Map<String, dynamic> user;
  final Future<void> Function()? onRead;
  final ValueChanged<String>? onProfile;
  @override
  State<ThreadPage> createState() => _ThreadPageState();
}
class _ThreadPageState extends State<ThreadPage> with WidgetsBindingObserver {
  int _epoch = 0;
  final text = TextEditingController();
  Timer? timer;
  List<dynamic> messages = [];
  Map<String, dynamic>? replyToMsg;
  bool sending = false;
  bool readBadgeSynced = false;
  static final Map<String, String> _pinUserIdCache = <String, String>{};
  bool _pinUnlocked = false;
  String _pinUserId = '';
  bool _loadedOnce = false;
  DmE2eeIdentity? _e2eeIdentity;
  bool _e2eeEnabled = false;
  bool _e2eeBusy = false;
  String _e2eePeerPublicKey = '';
  String _e2eePeerFingerprint = '';
  String? error;

  @override
  void initState() {
    super.initState();
    _epoch = widget.api.swrEpoch;

    WidgetsBinding.instance.addObserver(this);
    unawaited(_resolvePinGate());
  }

  // Global DM PIN: a thread opened directly (push, profile, deep link) must honour the same unlock state as the inbox.
  Future<void> _resolvePinGate() async {
    var id = _pinUserIdCache[widget.api.accountKey] ?? '';
    if (id.isEmpty) {
      try {
        final sessionUser = extractUser(await widget.api.session());
        if (sessionUser != null) id = txt(sessionUser['id'], txt(sessionUser['uid']));
        if (id.isNotEmpty) _pinUserIdCache[widget.api.accountKey] = id;
      } catch (_) {}
    }
    if (!mounted) return;
    final unlocked = id.isEmpty || DmPinLockScreen.isUnlockedFor(id);
    setState(() {
      _pinUserId = id;
      _pinUnlocked = unlocked;
    });
    if (unlocked) {
      load();
      startPolling();
      unawaited(_prepareE2ee());
    }
  }

  Future<void> _prepareE2ee() async {
    final id = _pinUserId.isNotEmpty ? _pinUserId : widget.api.accountKey;
    if (id.isEmpty) return;
    try {
      final identity = await DmE2ee.ensureIdentity(widget.api, id);
      final status = await widget.api.dmE2eeStatus(txt(widget.user['id']));
      if (!mounted) return;
      final peer = obj(status['peer_key']);
      setState(() {
        _e2eeIdentity = identity;
        _e2eeEnabled = status['enabled'] == true;
        _e2eePeerPublicKey = txt(peer['public_key']);
        _e2eePeerFingerprint = txt(peer['fingerprint']);
      });
      await load();
    } catch (_) {
      // Ordinary, unencrypted conversations remain fully usable when E2EE is unavailable.
    }
  }

  Future<void> _toggleE2ee() async {
    if (_e2eeBusy) return;
    setState(() => _e2eeBusy = true);
    try {
      if (_e2eeEnabled) {
        await widget.api.setDmE2ee(txt(widget.user['id']), false);
        if (mounted) showAppSnackBar(context, 'د دې خبرو خوندي کوډول بند شو.');
      } else {
        final id = _pinUserId.isNotEmpty ? _pinUserId : widget.api.accountKey;
        final identity = await DmE2ee.ensureIdentity(widget.api, id);
        final status = await widget.api.dmE2eeStatus(txt(widget.user['id']));
        final peer = obj(status['peer_key']);
        final peerKey = txt(peer['public_key']);
        final peerFingerprint = txt(peer['fingerprint']);
        if (peerKey.isEmpty || peerFingerprint.isEmpty) {
          throw const ApiException('مقابل لوری باید لومړی اپ پرانیزي څو د کوډولو عامه کیلي یې ثبت شي.');
        }
        if (!mounted) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('خوندي خبرې فعالول'),
            content: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('دا د دواړو لورو د کیلي د پېژند نښې دي. د بل لوري سره یې له بلې خوندي لارې پرتله کړئ.'),
                const SizedBox(height: 12),
                const Text('ستاسې د کیلي نښه', style: TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(identity.fingerprint),
                const SizedBox(height: 10),
                const Text('د مقابل لوري د کیلي نښه', style: TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(peerFingerprint),
                const SizedBox(height: 10),
                const Text('تر تایید وروسته به نوي پیغامونه کوډ شي؛ زاړه پیغامونه نه کوډ کېږي.'),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('فعالول')),
            ],
          ),
        );
        if (confirmed != true) return;
        await widget.api.setDmE2ee(txt(widget.user['id']), true);
        if (mounted) showAppSnackBar(context, 'د دې خبرو خوندي کوډول فعال شو.');
      }
      await _prepareE2ee();
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => _e2eeBusy = false);
    }
  }

  void startPolling() {
    if (!_pinUnlocked) return;
    if (messages.isEmpty) {
      final c = widget.api.swr['dm:${widget.user['id']}'];
      if (c != null && mounted) setState(() => messages = List<dynamic>.from(c));
    }
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) load(poll: true);
    });
  }

  Future<void> load({bool poll = false}) async {
    if (!_pinUnlocked) return;
    try {
      // Background polls only ask for the latest 40 messages; the first load (and any gap) fetches the full thread.
      final usePartial = poll && _loadedOnce && messages.isNotEmpty;
      var data = await widget.api.thread(txt(widget.user['id']), limit: usePartial ? 40 : null);
      var fresh = RasanayApi.list(data['msgs']);
      if (usePartial && fresh.isNotEmpty) {
        final firstId = txt(fresh.first['id']);
        final at = messages.indexWhere((m) => txt(m['id']) == firstId);
        if (at >= 0) {
          fresh = [...messages.sublist(0, at), ...fresh];
        } else {
          data = await widget.api.thread(txt(widget.user['id']));
          fresh = RasanayApi.list(data['msgs']);
        }
      }
      if (_e2eeIdentity != null) {
        final decodedMessages = <Map<String, dynamic>>[];
        for (final raw in fresh) {
          final message = Map<String, dynamic>.from(obj(raw));
          final wireText = txt(message['text']);
          if (wireText.startsWith('E2EE1:')) {
            try {
              message['text'] = await DmE2ee.decrypt(
                identity: _e2eeIdentity!,
                envelope: wireText,
              );
            } catch (_) {
              message['text'] = '🔒 دا کوډ شوی پیغام د دې وسیلې په کیلي نه لوستل کېږي.';
            }
          }
          decodedMessages.add(message);
        }
        fresh = decodedMessages;
      }
      if (mounted) setState(() { messages = fresh; error = null; _loadedOnce = true; });
      if (!readBadgeSynced && widget.onRead != null) {
        readBadgeSynced = true;
        await widget.onRead!();
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> sendMessage() async {
    if (text.text.trim().isEmpty || sending) return;
    setState(() => sending = true);
    String? tempId;
    final draft = text.text;
    try {
      var outgoingText = text.text.trim();
      final plain = outgoingText;
      tempId = 'tmp-${DateTime.now().microsecondsSinceEpoch}';
      setState(() => messages = [...messages, <String, dynamic>{'id': tempId, 'mine': true, 'text': plain}]);
      text.clear();
      if (_e2eeEnabled) {
        final identity = _e2eeIdentity;
        if (identity == null || _e2eePeerPublicKey.isEmpty) {
          throw const ApiException('د خوندي پیغام کیلي چمتو نه ده؛ بیا هڅه وکړئ.');
        }
        outgoingText = await DmE2ee.encryptFor(
          identity: identity,
          recipientPublicKey: _e2eePeerPublicKey,
          plainText: outgoingText,
        );
      }
      await widget.api.sendMessage(
        txt(widget.user['id']),
        outgoingText,
        replyToId: replyToMsg == null ? null : txt(replyToMsg!['id']),
      );
      replyToMsg = null;
      await load();
    } catch (e) {
      if (mounted && tempId != null && messages.any((m) => m['id'] == tempId)) {
        setState(() => messages = messages.where((m) => m['id'] != tempId).toList());
        if (text.text.isEmpty) text.text = draft;
      }
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> reportMessage(String id) async {
    const reasons = {
      'spam': 'سپم',
      'harassment': 'ځورونه',
      'hate': 'کرکه',
      'violence': 'تاوتریخوالی',
      'profanity': 'بدې کلمې',
    'nsfw': 'فحشا / نامناسب انځور',
    'child_safety': 'د ماشومانو خوندیتوب',
      'other': 'نور',
    };
    var reason = 'other';
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: const Text('د پیغام راپور'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: reason,
            items: reasons.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (v) => update(() => reason = v ?? 'other'),
          ),
          TextField(controller: note, maxLines: 3, maxLength: 500,
            decoration: InputDecoration(labelText: tr('یادونه (اختیاري)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('راپور ولېږئ')),
        ],
      )),
    );
    if (ok == true) {
      try {
        await widget.api.report('message', id, reason, note.text.trim());
        if (mounted) showAppSnackBar(context, 'راپور ثبت شو.');
      } catch (e) {
        if (mounted) showAppSnackBar(context, '$e');
      }
    }
    note.dispose();
  }

  Future<void> _chatAction(String action) async {
    try {
      if (action == 'block') {
        await widget.api.relation('blockUser', txt(widget.user['id']));
        if (mounted) Navigator.pop(context);
      } else if (action == 'mute') {
        await widget.api.relation('muteUser', txt(widget.user['id']));
      } else if (action == 'report') {
        await widget.api.report('account', txt(widget.user['id']), 'other', 'د خبرو اترو له برخې څخه راپور');
      } else if (action == 'copy') {
        await Clipboard.setData(ClipboardData(
          text: nawaProfileShareUrl(widget.user['h']),
        ));
      }
      if (mounted) showAppSnackBar(context, 'غوښتنه ثبت شوه.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _reactToMessage(Map<String, dynamic> message, String emoji) async {
    try {
      await widget.api.reactMessage(txt(message['id']), emoji);
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _showReactionPicker(Map<String, dynamic> message) async {
    const emojis = ['❤️', '😂', '👍', '😮', '😢', '🙏'];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final e in emojis)
                InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () {
                    Navigator.pop(ctx);
                    _reactToMessage(message, e);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(e, style: const TextStyle(fontSize: 26)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _messageAction(Map<String, dynamic> message, String action) async {
    if (action == 'reply') {
      setState(() => replyToMsg = message);
      return;
    }
    if (action == 'react') {
      await _showReactionPicker(message);
      return;
    }
    if (action == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: const Text('دا پیغام له خبرو اترو څخه حذف کړئ؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
          ],
        ),
      );
      if (!mounted || ok != true) return;
      try {
        await widget.api.deleteMessage(txt(message['id']));
        await load();
      } catch (e) {
        if (mounted) showAppSnackBar(context, '$e');
      }
    } else if (action == 'report') {
      await reportMessage(txt(message['id']));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) timer?.cancel();
    if (state == AppLifecycleState.resumed && _pinUnlocked) { load(); startPolling(); }
  }

  @override
  Widget build(BuildContext context) {
    if (!_pinUnlocked) {
      if (_pinUserId.isEmpty) {
        return const Scaffold(body: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)));
      }
      return DmPinLockScreen(
        api: widget.api,
        userId: _pinUserId,
        onUnlocked: () {
          if (!mounted) return;
          setState(() => _pinUnlocked = true);
          load();
          startPolling();
        },
      );
    }
    return Scaffold(
    appBar: AppBar(
      title: Row(children: [
        _Avatar(api: widget.api, user: widget.user, size: 34),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              VerifiedName(
                name: txt(widget.user['n']),
                verified: yes(widget.user['v']),
                verifiedTier: txt(widget.user['verified_tier'], 'blue'),
                miniBadge: txt(widget.user['mini_badge']),
                miniBadgeLogo: txt(widget.user['organization_logo']),
                isSpokesperson: yes(widget.user['is_spokesperson']),
                organizationName: txt(widget.user['organization_name']),
                overflow: TextOverflow.ellipsis,
              ),
              if (txt(widget.user['h']).isNotEmpty)
                Directionality(textDirection: TextDirection.ltr, child: Text('@${txt(widget.user['h'])}',
                  style: Theme.of(context).textTheme.bodySmall)),
            ],
          ),
        ),
      ]),
      actions: [
        IconButton(
          tooltip: tr(_e2eeEnabled ? 'خوندي کوډول بندول' : 'خوندي کوډول فعالول'),
          onPressed: _e2eeBusy ? null : _toggleE2ee,
          icon: _e2eeBusy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(_e2eeEnabled ? Icons.lock : Icons.lock_open_outlined),
        ),
        ...callActions(context, widget.api, widget.user),
        PopupMenuButton<String>(
          tooltip: tr('د خبرو اترو نور انتخابونه'),
          onSelected: _chatAction,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'mute', child: Text('خاموشول')),
            PopupMenuItem(value: 'block', child: Text('بلاک کول')),
            PopupMenuItem(value: 'report', child: Text('د حساب راپور')),
            PopupMenuItem(value: 'copy', child: Text('د پروفایل لینک کاپي')),
          ],
        ),
      ],
    ),
    body: Column(children: [
      if (_e2eeEnabled)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Text('نوي پیغامونه د پای تر پای کوډولو سره لېږل کېږي.',
            style: Theme.of(context).textTheme.bodySmall),
        ),
      Expanded(
        child: (_loadedOnce && messages.isEmpty && error == null) ? _dmIntro() : ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: messages.length,
          itemBuilder: (_, i) {
            final m = obj(messages[i]);
            final mine = yes(m['mine']);
            return Align(
              alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 310),
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 6, 8),
                decoration: BoxDecoration(
                  color: mine ? brand.withOpacity(.16) : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (m['reply_to'] is Map) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              margin: const EdgeInsets.only(bottom: 5),
                              decoration: BoxDecoration(
                                color: Theme.of(context).dividerColor.withOpacity(.18),
                                borderRadius: BorderRadius.circular(8),
                                border: const Border(right: BorderSide(color: brand, width: 3)),
                              ),
                              child: Text(
                                txt((m['reply_to'] as Map)['text']),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                          if (txt(m['audio_url']).isNotEmpty)
                            DmVoiceMessagePlayer(
                              api: widget.api,
                              url: widget.api.imageUrl(txt(m['audio_url'])),
                              durationSeconds: numOf(m['audio_duration']),
                            ),
                          if (txt(m['text']).isNotEmpty)
                            Text(txt(m['text']), style: const TextStyle(height: 1.45)),
                          if (m['reactions'] is Map && (m['reactions'] as Map).isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 4,
                              children: [
                                for (final entry in (m['reactions'] as Map).entries)
                                  GestureDetector(
                                    onTap: () => _reactToMessage(m, entry.key.toString()),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).dividerColor.withOpacity(.2),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text('${entry.key} ${entry.value}', style: const TextStyle(fontSize: 12)),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (mine)
                            Icon(yes(m['seen']) ? Icons.done_all : Icons.done,
                              size: 14, color: yes(m['seen']) ? verifiedBlue : Colors.grey),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      onSelected: (action) => _messageAction(m, action),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'reply', child: Text('ځواب')),
                        const PopupMenuItem(value: 'react', child: Text('غبرګون ❤️')),
                        if (mine)
                          const PopupMenuItem(value: 'delete', child: Text('زما پیغام حذفول'))
                        else
                          const PopupMenuItem(value: 'report', child: Text('د پیغام راپور')),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      if (error != null)
        Padding(padding: const EdgeInsets.all(4), child: Text(error!, style: const TextStyle(color: Colors.red))),
      if (replyToMsg != null)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: Theme.of(context).cardColor,
          child: Row(
            children: [
              const Icon(Icons.reply, size: 16, color: brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  txt(replyToMsg!['text'], 'غږیز پیغام'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => replyToMsg = null),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(child: TextField(
              controller: text,
              maxLength: 1000,
              decoration: InputDecoration(
                hintText: tr('پیغام ولیکئ'),
                border: OutlineInputBorder(),
                counterText: '',
              ),
            )),
            if (!_e2eeEnabled)
              DmVoiceRecordButton(
                enabled: !sending,
                onSend: (path, durationSeconds) async {
                  await widget.api.sendVoiceMessage(
                    txt(widget.user['id']),
                    path,
                    durationSeconds,
                  );
                  await load();
                },
              ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: tr('پیغام لېږل'),
              onPressed: sending ? null : sendMessage,
              icon: const Icon(Icons.send),
            ),
          ]),
        ),
      ),
    ]),
  );
  }

  Widget _dmIntro() {
    final handle = txt(widget.user['h']);
    final created = widget.user['created'] ?? widget.user['created_at'];
    final createdNum = numOf(created);
    final hasJoined = createdNum > 0 || DateTime.tryParse(txt(created)) != null;
    final joined = hasJoined
        ? '${tr('سره یوځای شوی')} ${formatCalendarDate(createdNum > 0 ? createdNum : created)}'
        : '';
    const quick = ['سلام!', 'څنګه یاست؟', 'مننه!'];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _Avatar(api: widget.api, user: widget.user, size: 72),
          const SizedBox(height: 12),
          Text(txt(widget.user['n']),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          if (handle.isNotEmpty)
            Text('@$handle',
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.bodySmall),
          if (joined.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(joined, style: Theme.of(context).textTheme.bodySmall),
            ),
          if (widget.onProfile != null && handle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: OutlinedButton(
                onPressed: () => widget.onProfile!(handle),
                child: Text(tr('پروفایل وګورئ')),
              ),
            ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final label in quick)
                ActionChip(
                  label: Text(label),
                  onPressed: sending ? null : () {
                    text.text = label;
                    sendMessage();
                  },
                ),
            ],
          ),
        ]),
      ),
    );
  }

  @override
  void dispose() {
    if (_epoch == widget.api.swrEpoch) { widget.api.swr['dm:${widget.user['id']}'] = messages.where((m) => !'${m['id']}'.startsWith('tmp-')).toList(); }

    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    text.dispose();
    super.dispose();
  }
}

class SendPostToChatPage extends StatefulWidget {
  const SendPostToChatPage({super.key, required this.api, required this.postLink});
  final RasanayApi api;
  final String postLink;
  @override
  State<SendPostToChatPage> createState() => _SendPostToChatPageState();
}

class _SendPostToChatPageState extends State<SendPostToChatPage> {
  List<dynamic> chats = [];
  bool loading = true;
  String? error;
  String? sendingTo;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final values = await widget.api.chats();
      if (mounted) setState(() { chats = values; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = e.toString(); });
    }
  }

  Future<void> send(Map<String, dynamic> user) async {
    final id = txt(user['id']);
    Navigator.pop(context, true);
    unawaited(widget.api.sendMessage(id, tr('دا پوسټ درسره شریکوم: ') + widget.postLink).catchError((_) => <String, dynamic>{}));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('په پیغام کې شریکول')),
    body: loading
        ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
        : error != null
            ? _ErrorPanel(message: error!, retry: load)
            : chats.isEmpty
                ? const _EmptyPanel('لومړی له یوه کارن سره خبرې پیل کړئ.')
                : ListView.builder(
                    itemCount: chats.length,
                    itemBuilder: (context, index) {
                      final item = obj(chats[index]);
                      final user = obj(item['user']);
                      return ListTile(
                        leading: _Avatar(api: widget.api, user: user),
                        title: VerifiedName.fromUser(user, overflow: TextOverflow.ellipsis),
                        subtitle: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text('@${txt(user['h'])}'),
                          ),
                        ),
                        trailing: FilledButton.tonal(
                          onPressed: sendingTo == null ? () => send(user) : null,
                          child: sendingTo == txt(user['id'])
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('لېږل'),
                        ),
                      );
                    },
                  ),
  );
}

class BookmarksPage extends StatefulWidget {
  const BookmarksPage({
    super.key, required this.api, required this.me, required this.onLogin,
    required this.onProfile, required this.onOpenPost,
  });
  final RasanayApi api;
  final Map<String, dynamic> me;
  final LoginAction onLogin;
  final ValueChanged<String> onProfile;
  final ValueChanged<String> onOpenPost;
  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}
class _BookmarksPageState extends State<BookmarksPage> {
  int _epoch = 0;
  List<dynamic> items = [];
  bool loading = true;
  String? error;
  List<dynamic> folders = [];
  int folder = 0;
  bool premiumFoldersAllowed = false;

  Future<void> _openFolderPlans() async {
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => VerificationPage(
        api: widget.api,
        initialTier: 'gold',
        initialCategory: 'journalist',
      ),
    ));
    if (mounted) await load();
  }

  Future<void> newFolder() async {
    if (!premiumFoldersAllowed) {
      await _openFolderPlans();
      return;
    }
    final name = await _askText(context, tr('نوی فولډر'));
    if (name == null || name.isEmpty) return;
    try {
      await widget.api.createFolder(name);
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> moveTo(String postId) async {
    if (!premiumFoldersAllowed) {
      await _openFolderPlans();
      return;
    }
    final id = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => ListView(children: [
        ListTile(title: Text(tr('له فولډر څخه لرې کول')), onTap: () => Navigator.pop(ctx, 0)),
        for (final f in folders)
          ListTile(
            title: Text(txt(obj(f)['name'])),
            onTap: () => Navigator.pop(ctx, numOf(obj(f)['id']).toInt()),
          ),
      ]),
    );
    if (id == null) return;
    try {
      await widget.api.setFolder(postId, id);
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  @override
  void initState() {
    super.initState();
    _epoch = widget.api.swrEpoch;
    final cached = widget.api.swr['bookmarks'];
    if (cached != null && cached is List && cached.length >= 2) {
      items = RasanayApi.list(cached[0]);
      folders = RasanayApi.list(cached[1]);
      premiumFoldersAllowed = cached.length > 2 && yes(cached[2]);
      loading = false;
    }
    load();
  }

  Future<void> load() async {
    try {
      final folderInfo = await widget.api.bookmarkFolderInfo();
      final allowed = yes(folderInfo['allowed']);
      final loadedFolders = RasanayApi.list(folderInfo['items']);
      final selectedFolder = allowed ? folder : 0;
      final loadedItems = await widget.api.bookmarks(selectedFolder);
      if (!mounted) return;
      setState(() {
        premiumFoldersAllowed = allowed;
        folders = loadedFolders;
        folder = selectedFolder;
        items = loadedItems;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }

  @override
  void dispose() {
    if (_epoch == widget.api.swrEpoch && !loading && folder == 0) {
      widget.api.swr['bookmarks'] = [items, folders, premiumFoldersAllowed];
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading && items.isEmpty) {
      return Scaffold(
        backgroundColor: _xTimelineBackground(context),
        body: const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)),
      );
    }
    if (error != null && items.isEmpty) {
      return Scaffold(
        backgroundColor: _xTimelineBackground(context),
        appBar: AppBar(
          backgroundColor: _xTimelineBackground(context),
          surfaceTintColor: Colors.transparent,
        ),
        body: _ErrorPanel(message: error!, retry: load),
      );
    }

    final folderBar = premiumFoldersAllowed
        ? SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in [{'id': 0, 'name': tr('ټول')}, ...folders])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(txt(obj(f)['name'])),
                      selected: folder == numOf(obj(f)['id']).toInt(),
                      onSelected: (_) {
                        setState(() => folder = numOf(obj(f)['id']).toInt());
                        load();
                      },
                    ),
                  ),
              ],
            ),
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: brand.withOpacity(.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: brand.withOpacity(.18)),
              ),
              child: Row(children: [
                const Icon(Icons.lock_outline_rounded, color: brand),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('د نښه‌لرونکو ځانګړي فولډرونه', style: TextStyle(fontWeight: FontWeight.w800)),
                      SizedBox(height: 3),
                      Text('د فولډرونو جوړول او کارول د طلایي یا خړې فعالې نښې ګډون ته اړتیا لري.',
                        style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                TextButton(
                  onPressed: _openFolderPlans,
                  child: Text(tr('پلانونه')),
                ),
              ]),
            ),
          );

    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      appBar: AppBar(
        backgroundColor: _xTimelineBackground(context),
        surfaceTintColor: Colors.transparent,
        title: const Text('خوندي شوي پوسټونه'),
        actions: [
          if (premiumFoldersAllowed)
            IconButton(
              tooltip: tr('نوی فولډر'),
              onPressed: newFolder,
              icon: const Icon(Icons.create_new_folder_outlined),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(premiumFoldersAllowed ? 48 : 86),
          child: folderBar,
        ),
      ),
      body: Column(children: [
        if (loading && items.isNotEmpty)
          const LinearProgressIndicator(minHeight: 2),
        if (error != null && items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(error!, style: const TextStyle(color: Colors.red)),
          ),
        Expanded(
          child: items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 96),
                    _EmptyPanel('تر اوسه مو پوسټ نه دی خوندي کړی.'),
                  ],
                )
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView(children: items.map((value) {
                    final post = obj(value);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PostCard(
                          api: widget.api,
                          post: post,
                          me: widget.me,
                          onLogin: widget.onLogin,
                          onProfile: widget.onProfile,
                          onOpen: () => widget.onOpenPost(txt(post['id'])),
                          onUpdated: (_) => load(),
                        ),
                        if (premiumFoldersAllowed)
                          TextButton.icon(
                            onPressed: () => moveTo(txt(post['id'])),
                            icon: const Icon(Icons.folder_outlined, size: 18),
                            label: Text(tr('فولډر ته')),
                          ),
                      ],
                    );
                  }).toList()),
                ),
        ),
      ]),
    );
  }
}
Future<bool> openWebLink(Uri uri) async {
  final prefs = await SharedPreferences.getInstance();
  final inApp = (prefs.getBool('links_in_app') ?? false) && uri.scheme.startsWith('http');
  return launchUrl(uri, mode: inApp ? LaunchMode.inAppBrowserView : LaunchMode.externalApplication);
}


class PermissionManagementCard extends StatefulWidget {
  const PermissionManagementCard({super.key});

  @override
  State<PermissionManagementCard> createState() =>
      _PermissionManagementCardState();
}

class _PermissionManagementCardState extends State<PermissionManagementCard>
    with WidgetsBindingObserver {
  bool? _notificationsAllowed;
  PermissionStatus? _cameraStatus;
  PermissionStatus? _microphoneStatus;
  bool _busy = false;

  static const String _notificationOptInPromptKey =
      'notification_opt_in_prompted_v1';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshStatuses());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refreshStatuses());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refreshStatuses() async {
    try {
      final notificationResult =
          await FirebasePushService.areNotificationsEnabled();
      final notificationStatus = await Permission.notification.status;
      final cameraStatus = await Permission.camera.status;
      final microphoneStatus = await Permission.microphone.status;
      if (!mounted) return;
      setState(() {
        _notificationsAllowed = notificationResult ?? notificationStatus.isGranted;
        _cameraStatus = cameraStatus;
        _microphoneStatus = microphoneStatus;
      });
    } catch (_) {}
  }

  Future<bool> _requestNotifications() async {
    final currentlyAllowed = await FirebasePushService.areNotificationsEnabled();
    if (currentlyAllowed == true) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_notificationOptInPromptKey, true);
      await _refreshStatuses();
      return true;
    }

    final status = await Permission.notification.status;
    if (status.isPermanentlyDenied || status.isRestricted) {
      await AppPermissionService.openSettings(context);
      await _refreshStatuses();
      return false;
    }

    final granted = await FirebasePushService.requestPermission();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_notificationOptInPromptKey, true);
    await _refreshStatuses();
    return granted;
  }

  Future<void> _enableCamera() async {
    await AppPermissionService.request(context, Permission.camera);
    await _refreshStatuses();
  }

  Future<void> _enableMicrophone() async {
    await AppPermissionService.request(context, Permission.microphone);
    await _refreshStatuses();
  }

  Future<void> _enableAll() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _requestNotifications();
      if (!mounted) return;
      await AppPermissionService.request(context, Permission.camera);
      if (!mounted) return;
      await AppPermissionService.request(context, Permission.microphone);
      await _refreshStatuses();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _statusText(bool? enabled) {
    if (enabled == true) return tr('اجازه فعاله ده');
    if (enabled == false) return tr('اجازه نشته');
    return tr('حالت معلوم نه شو');
  }

  Widget _permissionTile({
    required IconData icon,
    required String title,
    required bool? enabled,
    required VoidCallback onEnable,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(tr(title)),
      subtitle: Text(_statusText(enabled)),
      trailing: OutlinedButton(
        onPressed: _busy || enabled == true ? null : onEnable,
        child: Text(tr('فعالول')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('خبرتیاوې او اجازې'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(tr('د خبرتیاوو، کمرې او مایکروفون د اجازو ژوندی حالت.')),
            const SizedBox(height: 6),
            _permissionTile(
              icon: Icons.notifications_active_outlined,
              title: 'خبرتیاوې',
              enabled: _notificationsAllowed,
              onEnable: () async {
                await _requestNotifications();
              },
            ),
            _permissionTile(
              icon: Icons.camera_alt_outlined,
              title: 'کمره',
              enabled: _cameraStatus?.isGranted,
              onEnable: _enableCamera,
            ),
            _permissionTile(
              icon: Icons.mic_none_rounded,
              title: 'مایکروفون',
              enabled: _microphoneStatus?.isGranted,
              onEnable: _enableMicrophone,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _enableAll,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.verified_user_outlined),
              label: Text(tr('ټولې اجازې فعالې کړئ')),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key, required this.api, required this.me, required this.onLogout,
    required this.onSwitchAccount, required this.onAddAccount,
    required this.onMeChanged, required this.onSettingsChanged,
  });
  final RasanayApi api;
  final Map<String, dynamic> me;
  final Future<void> Function() onLogout;
  final Future<void> Function(String handle) onSwitchAccount;
  final LoginAction onAddAccount;
  final ValueChanged<Map<String, dynamic>?> onMeChanged;
  final ValueChanged<Map<String, dynamic>> onSettingsChanged;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Map<String, dynamic> settings = {};
  final search = TextEditingController();
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final value = await widget.api.settings();
      final cellularAutoplay = await VideoAutoplayPreference.read();
      VideoAutoplayPolicy.cellularAllowed.value = cellularAutoplay;
      AppLanguage.set(txt(value['language'], 'ps'));
      AppCalendar.set(txt(value['calendar'], 'gregorian'));
      if (mounted) {
        setState(() {
          settings = value;
          loading = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() {
        error = '$e';
        loading = false;
      });
    }
  }

  void setValue(String key, dynamic value) {
    settings[key] = value;
  }

  bool visible(String words) {
    final query = search.text.trim().toLowerCase();
    return query.isEmpty || words.toLowerCase().contains(query);
  }

  Future<void> save() async {
    try {
      settings['language'] = AppLanguage.current;
      settings['calendar'] = AppCalendar.current;
      await widget.api.saveSettings(settings);
      await VideoAutoplayPreference.write(
        VideoAutoplayPolicy.cellularAllowed.value,
      );
      AppLanguage.selectedBeforeLogin = false;
      widget.onSettingsChanged(settings);
      if (mounted) showAppSnackBar(context, 'امستنې خوندي شوې.');
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, '$e');
      }
    }
  }

  Future<void> open(Widget page) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    if (changed == true && mounted) await load();
  }

  Future<void> openSection(
    String title,
    List<Widget> Function(StateSetter refresh) children, {
    bool saveable = true,
  }) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatefulBuilder(
          builder: (pageContext, refresh) => Scaffold(
            appBar: AppBar(
              title: Text(tr(title)),
              actions: [
                if (saveable)
                  TextButton(
                    onPressed: save,
                    child: Text(tr('خوندي کول')),
                  ),
              ],
            ),
            body: ListView(
              padding: EdgeInsets.fromLTRB(
                12, 8, 12, 20 + MediaQuery.viewInsetsOf(pageContext).bottom,
              ),
              children: children(refresh),
            ),
          ),
        ),
      ),
    );
  }

  Widget _settingsRow(
    String title,
    IconData icon,
    VoidCallback onTap, {
    String? subtitle,
    Color? iconColor,
  }) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: Icon(icon, color: iconColor),
        title: Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle == null
            ? null
            : Directionality(
                textDirection: subtitle.startsWith('@')
                    ? TextDirection.ltr
                    : AppLanguage.direction,
                child: Text(subtitle),
              ),
        trailing: const Icon(Icons.chevron_left),
        onTap: onTap,
      );

  Widget _legalTile(String label, String path) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: const Icon(Icons.open_in_new),
        title: Text(tr(label)),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => launchUrl(
          Uri.parse('https://afghanrasanay.kesug.com/$path'),
          mode: LaunchMode.externalApplication,
        ),
      );

  Future<String?> _confirmedPassword(String title) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        var obscure = true;
        return StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            title: Text(tr(title)),
            content: TextField(
              controller: controller,
              obscureText: obscure,
              autofocus: true,
              decoration: InputDecoration(
                labelText: tr('اوسنی پټنوم'),
                suffixIcon: IconButton(
                  icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setDlgState(() => obscure = !obscure),
                ),
              ),
              onSubmitted: (value) => Navigator.pop(dialogContext, value),
            ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('لغوه'))),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(tr('تایید')),
          ),
        ],
          ),
        );
      },
    );
    controller.dispose();
    return value;
  }

  Future<void> _showConfirmedAccountData() async {
    final password = await _confirmedPassword('د حساب معلوماتو کتلو لپاره پټنوم ولیکئ');
    if (password == null || password.isEmpty) return;
    try {
      final data = await widget.api.accountData(password);
      if (!mounted) return;
      final languages = RasanayApi.list(data['content_languages'])
          .map((value) => value.toString()).join(', ');
      final joinDate = data['join_date'];
      final dob = data['date_of_birth'];
      await open(AccountDataPage(rows: [
        MapEntry(tr('کارن نوم'), '@' + txt(data['username'])),
        MapEntry(tr('نوم'), txt(data['name'])),
        MapEntry(tr('برېښنالیک'), txt(data['email'], '—')),
        MapEntry(tr('تایید شوی ایمیل'), yes(data['email_verified']) ? tr('هو') : tr('نه')),
        MapEntry(tr('ټیلیفون'), txt(data['phone'], '—')),
        MapEntry(tr('تایید شوی ټیلیفون'), yes(data['phone_verified']) ? tr('هو') : tr('نه')),
        MapEntry(tr('د حساب جوړېدو نېټه'), joinDate == null ? '—' : formatCalendarDate(joinDate, calendar: AppCalendar.current)),
        MapEntry(tr('هېواد'), txt(data['country'], '—')),
        MapEntry(tr('ژبه'), txt(data['language'], 'ps')),
        MapEntry(tr('د منځپانګې ژبې'), languages.isEmpty ? '—' : languages),
        MapEntry(tr('د زېږون نېټه'), dob == null || txt(dob).isEmpty ? '—' : formatCalendarDate(dob, calendar: AppCalendar.current)),
      ]));
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _deactivateAccount() async {
    final password = await _confirmedPassword('د حساب غیرفعالول');
    if (password == null || password.isEmpty) return;
    final phraseController = TextEditingController();
    final phrase = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('د غیرفعالولو تایید')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('د غیرفعالولو لپاره DEACTIVATE ولیکئ')),
            const SizedBox(height: 12),
            TextField(
              controller: phraseController,
              decoration: InputDecoration(labelText: tr('د غیرفعالولو د تایید عبارت')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('لغوه'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, phraseController.text.trim()),
            child: Text(tr('تایید')),
          ),
        ],
      ),
    );
    phraseController.dispose();
    if (phrase != 'DEACTIVATE') return;
    try {
      await widget.api.deactivateAccount(password);
      if (!mounted) return;
      showAppSnackBar(context, tr('حساب غیرفعال شو.'));
      widget.onMeChanged(null);
      await widget.onLogout();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _exportChatArchive() async {
    try {
      final archive = await widget.api.exportData();
      final messages = RasanayApi.list(archive['messages']);
      final payload = <String, dynamic>{
        'app': 'Nawa',
        'exported_at': DateTime.now().toUtc().toIso8601String(),
        'messages': messages,
      };
      final directory = await getTemporaryDirectory();
      final file = File(directory.path + '/nawa-chat-archive-' +
          DateTime.now().millisecondsSinceEpoch.toString() + '.json');
      await file.writeAsString(jsonEncode(payload), flush: true);
      await Share.shareXFiles([XFile(file.path)], text: tr('د نوا د چټ تاریخ'));
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _openAccount() => openSection(
        'ستاسو حساب',
        (_) => [
          _settingsRow(
            'خاموشې شوې کلمې',
            Icons.volume_off_outlined,
            () => open(MutedWordsPage(api: widget.api)),
          ),
          _settingsRow(
            'د غلي شویو خبرتیاوو فلټر',
            Icons.notifications_off_outlined,
            () => openSection(
              'غلي شوې خبرتیاوې',
              (refresh) {
                final nf = obj(settings['notification_filters']);
                Widget nfSwitch(String key, String label) => SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      title: Text(label),
                      value: yes(nf[key]),
                      onChanged: (v) {
                        nf[key] = v;
                        settings['notification_filters'] = nf;
                        refresh(() {});
                      },
                    );
                return [
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('د هغو کسانو خبرتیاوې بندول چې:', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  nfSwitch('unfollowed', 'تاسو یې نه تعقیبوئ'),
                  nfSwitch('not_following_back', 'تاسو نه تعقیبوي'),
                  nfSwitch('new_accounts', 'نوی حساب لري'),
                  nfSwitch('default_avatar', 'اصلي/تش پروفایل عکس لري'),
                  nfSwitch('unconfirmed_email', 'ایمیل یې نه دی تایید کړی'),
                  nfSwitch('unconfirmed_phone', 'شمېره یې نه ده تایید کړې'),
                ];
              },
            ),
          ),
          _settingsRow(
            'د والدینو کنټرول',
            Icons.family_restroom,
            () => open(ParentalPage(api: widget.api)),
          ),
          _settingsRow(
            'د حساب معلومات',
            Icons.person_outline,
            () => open(AccountSettingsPage(
              api: widget.api,
              user: widget.me,
              currentEmail: txt(
                settings['email'],
                txt(settings['verified_email'], txt(widget.me['email'])),
              ),
              emailVerified: yes(
                settings['email_verified'] ?? widget.me['email_verified'],
              ),
              onMeChanged: widget.onMeChanged,
              onLogout: widget.onLogout,
              country: txt(
                settings['country'],
                txt(widget.me['country'], 'افغانستان'),
              ),
            )),
            subtitle: '@' + txt(widget.me['h']),
          ),
          
          _settingsRow(
            'پټ نوم بدلول',
            Icons.lock_outline,
            () async {
              final changed = await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                useSafeArea: true,
                builder: (_) => ChangePasswordPage(
                  api: widget.api,
                  handle: txt(widget.me['h']),
                ),
              );
              if (changed == true && mounted) {
                showAppSnackBar(context, 'پټ نوم مو بدل شو.');
              }
            },
          ),
          
          _settingsRow(
            'هېواد',
            Icons.public_outlined,
            () async {
              const countries = <String>[
                'افغانستان', 'پاکستان', 'ایران', 'تاجکستان', 'ازبکستان', 'ترکیه',
                'عربستان سعودي', 'امارات متحده عربي', 'قطر', 'جرمني', 'انګلستان',
                'متحده ایالات', 'کاناډا', 'استرالیا', 'فرانسه', 'هالنډ', 'سویډن', 'ناروې',
                'هند', 'چین', 'روسیه', 'جاپان', 'مالیزیا', 'اندونیزیا', 'مصر',
              ];
              final searchCtrl = TextEditingController();
              final picked = await showModalBottomSheet<String>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                backgroundColor: _xTimelineBackground(context),
                builder: (sheetCtx) => StatefulBuilder(
                  builder: (sheetCtx, refreshSheet) {
                    final q = searchCtrl.text.trim().toLowerCase();
                    final list = q.isEmpty
                        ? countries
                        : countries.where((c) => c.toLowerCase().contains(q)).toList();
                    return SizedBox(
                      height: MediaQuery.sizeOf(sheetCtx).height * .75,
                      child: Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text('هېواد', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            child: TextField(
                              controller: searchCtrl,
                              onChanged: (_) => refreshSheet(() {}),
                              decoration: InputDecoration(
                                hintText: tr('د هېوادونو لټون'),
                                prefixIcon: const Icon(Icons.search_rounded),
                                isDense: true,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView.builder(
                              itemCount: list.length,
                              itemBuilder: (_, idx) => ListTile(
                                title: Text(list[idx]),
                                trailing: txt(settings['country'], 'افغانستان') == list[idx]
                                    ? const Icon(Icons.check_rounded, color: verifiedBlue)
                                    : null,
                                onTap: () => Navigator.pop(sheetCtx, list[idx]),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
              searchCtrl.dispose();
              if (picked != null && mounted) {
                setValue('country', picked);
                await save();
              }
            },
            subtitle: txt(settings['country'], txt(widget.me['country'], 'افغانستان')),
          ),
          _settingsRow(
            'نښې / برچسبونه',
            Icons.label_outline_rounded,
            () => openSection(
              'نښې / برچسبونه',
              (refresh) => [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: const Text('اتومات حساب (Automation)'),
                  subtitle: const Text('په پروفایل کې د اتومات یا مدیریتي حساب نښه ښودل.'),
                  value: yes(settings['automated_account']),
                  onChanged: (v) {
                    setValue('automated_account', v);
                    refresh(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: const Text('طنز، تفسیري یا مینه وال حساب'),
                  subtitle: const Text('کاروونکو ته روښانه کوي چې حساب طنز یا تفسیري بڼه لري.'),
                  value: yes(settings['parody_account']),
                  onChanged: (v) {
                    setValue('parody_account', v);
                    refresh(() {});
                  },
                ),
              ],
            ),
          ),
          _settingsRow(
            'د حساب ډاټا',
            Icons.badge_outlined,
            _showConfirmedAccountData,
            subtitle: tr('د حساب معلومات د پټنوم له تایید وروسته ښکاري.'),
          ),
          _settingsRow(
            'د ډېټا اېکسپورټ',
            Icons.download_outlined,
            () => open(AccountExportPage(api: widget.api)),
          ),
          _settingsRow(
            'د حساب غیرفعالول',
            Icons.pause_circle_outline,
            _deactivateAccount,
            iconColor: Colors.deepOrange,
          ),
          
          _settingsRow(
            'د حساب حذفول',
            Icons.delete_forever_outlined,
            () => open(AccountDeletePage(
              api: widget.api,
              onMeChanged: widget.onMeChanged,
              onLogout: widget.onLogout,
            )),
            iconColor: Colors.red,
          ),
          _settingsRow(
            'له حسابه وتل',
            Icons.logout_rounded,
            () async {
              Navigator.pop(context);
              await widget.onLogout();
            },
            iconColor: Colors.red,
          ),
        ],
        saveable: false,
      );

  Future<void> _openSecurity() => openSection(
        'امنیت او لاسرسی',
        (_) => [
          _settingsRow(
            'فعالې ناستې او وسایل',
            Icons.devices_outlined,
            () => open(SessionsPage(api: widget.api)),
          ),
          
          _settingsRow('دوه‌پړاویز امنیت (ایمیل)', Icons.security_outlined, () async {
            try {
              final on = await widget.api.twoFactor();
              if (!mounted) return;
              final password = await _askText(context, tr(on ? 'د بندولو لپاره پټنوم' : 'د فعالولو لپاره پټنوم'), secret: true);
              if (password == null) return;
              await widget.api.setTwoFactor(!on, password);
              if (mounted) showAppSnackBar(context, on ? '2FA بند شو.' : '2FA فعال شو.');
            } catch (e) {
              if (mounted) showAppSnackBar(context, '$e');
            }
          }),
          
          _settingsRow(
            'خوندي شوي حسابونه',
            Icons.switch_account,
            () => open(SavedAccountsPage(
              currentHandle: txt(widget.me['h']),
              onSwitch: widget.onSwitchAccount,
              onAdd: widget.onAddAccount,
            )),
          ),
        ],
        saveable: false,
      );

  Future<void> _openPrivacy() => openSection(
        'محرمیت او خوندیتوب',
        (refresh) => [
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(tr('شخصي حساب')),
            subtitle: Text(tr('یوازې منل شوي تعقیبوونکي دې پوسټونه وویني.')),
            value: yes(settings['private_account']),
            onChanged: (value) {
              setValue('private_account', value);
              refresh(() {});
            },
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(tr('په لټون کې مې مه ښکاره کوه')),
            value: yes(settings['hide_search']),
            onChanged: (value) {
              setValue('hide_search', value);
              refresh(() {});
            },
          ),
          ...[
            ['discoverable_by_email', 'د ایمیل له لارې موندل کېدل'],
            ['discoverable_by_phone', 'د ټیلیفون له لارې موندل کېدل'],
            ['sync_contacts', 'د اړیکو د کتابچې همغږي کول'],
            ['data_sharing', 'د معلوماتو شریکول'],
            ['personalization', 'شخصي اعلانونه او وړاندیزونه'],
            ['protect_videos', 'د ویډیوګانو ساتنه (د ډاونلوډ مخنیوی)'],
            ['sensitive_media_post', 'پوسټ شوې رسنۍ د حساسې منځپانګې په توګه نښه کول'],
            ['show_sensitive_media', 'حساسه میډیا ښودل'],
            ['show_local_content', 'د کاوش / سیمه‌ییزې منځپانګې ښودل'],
          ].map((entry) => SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(tr(entry[1])),
            value: yes(settings[entry[0]]),
            onChanged: (value) {
              setValue(entry[0], value);
              refresh(() {});
            },
          )),
          DropdownButtonFormField<String>(
            value: txt(settings['message_privacy'], 'everyone'),
            decoration: InputDecoration(labelText: tr('څوک پیغام رالېږلی شي؟')),
            items: [
              DropdownMenuItem(value: 'everyone', child: Text(tr('هر څوک'))),
              DropdownMenuItem(value: 'followers', child: Text(tr('یوازې تعقیبوونکي'))),
              DropdownMenuItem(value: 'nobody', child: Text(tr('هیڅوک'))),
            ],
            onChanged: (value) {
              setValue('message_privacy', value ?? 'everyone');
              refresh(() {});
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: txt(settings['photo_tagging'], 'everyone'),
            decoration: InputDecoration(labelText: tr('په انځورونو کې نښه کول (Tagging)')),
            items: [
              DropdownMenuItem(value: 'everyone', child: Text(tr('هر څوک'))),
              DropdownMenuItem(value: 'following', child: Text(tr('یوازې تعقیبوونکي'))),
              DropdownMenuItem(value: 'off', child: Text(tr('بند'))),
            ],
            onChanged: (value) {
              setValue('photo_tagging', value ?? 'everyone');
              refresh(() {});
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: txt(settings['location_display_mode'], 'country'),
            decoration: InputDecoration(labelText: tr('په حساب کې د ځای ښودل')),
            items: [
              DropdownMenuItem(value: 'country', child: Text(tr('هېواد'))),
              DropdownMenuItem(value: 'region', child: Text(tr('سیمه / قاره'))),
            ],
            onChanged: (value) {
              setValue('location_display_mode', value ?? 'country');
              refresh(() {});
            },
          ),
          const Divider(height: 18),
          _settingsRow(
            'د تعقیب غوښتنې',
            Icons.person_add_alt_1_outlined,
            () => open(FollowRequestsPage(api: widget.api)),
          ),
          _settingsRow(
            'خاموش شوي او بند شوي حسابونه',
            Icons.block_outlined,
            () => open(BlockListsPage(api: widget.api)),
          ),
          _settingsRow(
            'خاموشې شوې کلمې',
            Icons.volume_off_outlined,
            () => open(MutedWordsPage(api: widget.api)),
          ),
          _settingsRow(
            'ستاسو د حساب په اړه',
            Icons.info_outline,
            () => open(AboutAccountPage(
              user: widget.me,
              calendar: AppCalendar.current,
            )),
          ),
          const Divider(height: 18),
          _legalTile('د محرمیت تګلاره', 'privacy.html'),
          _legalTile('د کارولو شرایط', 'terms.html'),
        ],
      );

  Future<void> _openChat() => openSection(
        'چټ',
        (refresh) => [
          DropdownButtonFormField<String>(
            value: txt(settings['message_privacy'], 'everyone'),
            decoration: InputDecoration(labelText: tr('د پیغام غوښتنې')),
            items: [
              DropdownMenuItem(value: 'everyone', child: Text(tr('هر څوک'))),
              DropdownMenuItem(value: 'followers', child: Text(tr('یوازې تعقیبوونکي'))),
              DropdownMenuItem(value: 'nobody', child: Text(tr('هیڅوک'))),
            ],
            onChanged: (value) {
              setValue('message_privacy', value ?? 'everyone');
              refresh(() {});
            },
          ),
          DropdownButtonFormField<String>(
            value: txt(settings['chat_data_quality'], 'auto'),
            decoration: InputDecoration(labelText: tr('د چټ کیفیت')),
            items: [
              DropdownMenuItem(value: 'auto', child: Text(tr('اتومات'))),
              DropdownMenuItem(value: 'data_saver', child: Text(tr('د ډاټا سپما'))),
              DropdownMenuItem(value: 'high', child: Text(tr('لوړ کیفیت'))),
            ],
            onChanged: (value) {
              setValue('chat_data_quality', value ?? 'auto');
              refresh(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('د لوستلو نښې')),
            value: yes(settings['read_receipts'] ?? true),
            onChanged: (value) {
              setValue('read_receipts', value);
              refresh(() {});
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('د ستونزو تشخیصي لاګونه')),
            value: yes(settings['chat_debug_logs']),
            onChanged: (value) {
              setValue('chat_debug_logs', value);
              refresh(() {});
            },
          ),
          _settingsRow(
            'د چټ تاریخ ډاونلوډ / ارشیف',
            Icons.archive_outlined,
            _exportChatArchive,
          ),
          const Divider(height: 22),
          _settingsRow(
            'د پټ کوډ بدلول',
            Icons.pin_outlined,
            () => open(ChangeDmPinPage(
              api: widget.api,
              userId: txt(widget.me['id']),
            )),
          ),
          _settingsRow(
            'ذخیره او ډېټا',
            Icons.data_usage_outlined,
            _openDataUsage,
          ),
          _settingsRow(
            'د ذخیرې مدیریت',
            Icons.sd_storage_outlined,
            () => open(const StorageManagementPage()),
          ),
        ],
      );

  Future<void> _openNotifications() => openSection(
        'خبرتیاوې او اجازې',
        (refresh) {
          final notifications = obj(settings['notifications']);
          final entries = <List<String>>[
            ['likes', 'خوښونې'],
            ['reposts', 'بیاپوسټونه'],
            ['replies', 'تبصرې او ځوابونه'],
            ['follows', 'تعقیبول'],
            ['mentions', 'یادونې'],
            ['messages', 'پیغامونه'],
          ];
          final mutedFilters = obj(settings['notification_filters']);
          final filterEntries = <List<String>>[
            ['unfollowed', 'د هغو حسابونو خبرتیاوې چې تاسې یې نه تعقیبوئ'],
            ['not_following_back', 'د هغو حسابونو خبرتیاوې چې تاسې نه تعقیبوي'],
            ['new_accounts', 'د نوو حسابونو خبرتیاوې'],
            ['default_avatar', 'د اصلي انځور نه لرونکو حسابونو خبرتیاوې'],
            ['unconfirmed_email', 'د ناتایید شوي ایمیل حسابونو خبرتیاوې'],
            ['unconfirmed_phone', 'د ناتایید شوي ټیلیفون حسابونو خبرتیاوې'],
          ];
          return [
            const PermissionManagementCard(),
            const Divider(height: 18),
            ...entries.map((entry) => SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(tr(entry[1])),
                  value: yes(notifications[entry[0]] ?? true),
                  onChanged: (value) {
                    notifications[entry[0]] = value;
                    settings['notifications'] = notifications;
                    refresh(() {});
                  },
                )),
            const Divider(height: 18),
            ...filterEntries.map((entry) => SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(tr(entry[1])),
              value: yes(mutedFilters[entry[0]]),
              onChanged: (value) {
                mutedFilters[entry[0]] = value;
                settings['notification_filters'] = mutedFilters;
                refresh(() {});
              },
            )),
          ];
        },
      );

  Future<void> _openDisplay() => openSection(
        'بڼه او کلیزه',
        (refresh) => [
          _settingsRow(
            'د لاسرسي وړتیا',
            Icons.accessibility_new_outlined,
            () => open(const AccessibilitySettingsPage()),
          ),
          DropdownButtonFormField<String>(
            value: txt(settings['theme'], 'auto'),
            decoration: InputDecoration(labelText: tr('د اپ بڼه')),
            items: [
              DropdownMenuItem(value: 'auto', child: Text(tr('د موبایل له مخې'))),
              DropdownMenuItem(value: 'light', child: Text(tr('روښانه'))),
              DropdownMenuItem(value: 'dark', child: Text(tr('تیاره'))),
            ],
            onChanged: (value) {
              setValue('theme', value ?? 'auto');
              refresh(() {});
            },
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            value: txt(settings['calendar'], 'gregorian'),
            decoration: InputDecoration(labelText: tr('کلیزه')),
            items: [
              DropdownMenuItem(value: 'shamsi', child: Text(tr('شمسي هجري'))),
              DropdownMenuItem(value: 'qamari', child: Text(tr('قمري هجري'))),
              DropdownMenuItem(value: 'gregorian', child: Text(tr('میلادي'))),
            ],
            onChanged: (value) {
              if (value == null) return;
              setValue('calendar', value);
              AppCalendar.set(value);
              refresh(() {});
            },
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(tr('د نېټې ژوندۍ بېلګه')),
              subtitle: Text(
                formatCalendarDate(DateTime.now(), calendar: AppCalendar.current),
              ),
            ),
          ),
        ],
      );

  Future<void> _openLanguages() => openSection(
        'ژبې',
        (refresh) => [
          DropdownButtonFormField<String>(
            value: txt(settings['language'], 'ps'),
            decoration: InputDecoration(labelText: tr('د اپلیکېشن ژبه')),
            items: [
              DropdownMenuItem(value: 'ps', child: Text(tr('پښتو'))),
              DropdownMenuItem(value: 'fa', child: Text(tr('دري'))),
              const DropdownMenuItem(value: 'ar', child: Text('العربية')),
              const DropdownMenuItem(value: 'ur', child: Text('اردو')),
              DropdownMenuItem(value: 'en', child: const Text('English')),
            ],
            onChanged: (value) {
              if (value == null) return;
              setValue('language', value);
              AppLanguage.set(value, userInitiated: true);
              refresh(() {});
            },
          ),
          const SizedBox(height: 16),
          _SettingsHeading(tr('د منځپانګې ژبې')),
          ...[
            ['ps', 'پښتو'],
            ['fa', 'دري'],
            ['en', 'English'],
          ].map((entry) {
            final selected = RasanayApi.list(settings['content_languages'])
                .map((value) => value.toString()).toSet();
            return CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: selected.contains(entry[0]),
              title: Text(tr(entry[1])),
              onChanged: (value) {
                if (value == true) {
                  selected.add(entry[0]);
                } else {
                  selected.remove(entry[0]);
                }
                if (selected.isEmpty) selected.add('ps');
                setValue('content_languages', selected.toList());
                refresh(() {});
              },
            );
          }),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.translate_outlined),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr('د منځپانګې ژبه جلا ده؛ د اپ ژبه د پوسټونو اصلي متن نه ژباړي.'),
                      style: const TextStyle(height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

  Future<void> _openDataUsage() => openSection(
        'حافظه او ډېټا',
        (refresh) => [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: VideoAutoplayPolicy.dataSaver.value,
            title: Text(tr('د ام‌بي سپمول (Data Saver)')),
            subtitle: Text(tr('په مبایل ډېټا کې د ویډیو اتومات چلېدل بندوي او انټرنېټ سپموي.')),
            onChanged: (value) {
              unawaited(VideoAutoplayPolicy.setDataSaver(value));
              refresh(() {});
            },
          ),
          const Divider(height: 20),
          _SettingsHeading(tr('د ویډیو اتومات چلېدل')),
          RadioListTile<bool>(
            contentPadding: EdgeInsets.zero,
            value: false,
            groupValue: VideoAutoplayPolicy.cellularAllowed.value,
            title: Text(tr('یوازې د Wi-Fi له لارې')),
            subtitle: Text(tr('په موبایل ډاټا کې د پلی تڼۍ ووهئ.')),
            onChanged: (value) {
              VideoAutoplayPolicy.cellularAllowed.value = value ?? false;
              refresh(() {});
            },
          ),
          RadioListTile<bool>(
            contentPadding: EdgeInsets.zero,
            value: true,
            groupValue: VideoAutoplayPolicy.cellularAllowed.value,
            title: Text(tr('Wi-Fi او موبایل ډاټا')),
            subtitle: Text(tr('ویډیو په دواړو شبکو کې په اتومات ډول چلېږي.')),
            onChanged: (value) {
              VideoAutoplayPolicy.cellularAllowed.value = value ?? true;
              refresh(() {});
            },
          ),
          const Divider(height: 22),
          _SettingsHeading(tr('د انځورونو حافظه')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.storage_outlined),
            title: Text(tr('د حافظې معلومات')),
            subtitle: Text(
              tr('مخکیني انځورونه') + ': ' + _previewImageByteCache.length.toString() +
              ' • ' + tr('په حافظه کې انځورونه') + ': ' + _feedImageProviderCache.length.toString(),
            ),
          ),
          OutlinedButton.icon(
            onPressed: () {
              _previewImageByteCache.clear();
              _feedImageProviderCache.clear();
              PaintingBinding.instance.imageCache.clear();
              PaintingBinding.instance.imageCache.clearLiveImages();
              refresh(() {});
            },
            icon: const Icon(Icons.cleaning_services_outlined),
            label: Text(tr('د انځورونو حافظه پاکول')),
          ),
          const Divider(height: 22),
          _settingsRow(
            'د ذخیرې مدیریت',
            Icons.sd_storage_outlined,
            () => open(const StorageManagementPage()),
          ),
        ],
      );

  Future<void> _openResources() => openSection(
        'نورې سرچینې',
        (_) => [
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: Text(tr('د اپ نسخه')),
              subtitle: Text(
                snapshot.hasData
                    ? snapshot.data!.version + ' (' + snapshot.data!.buildNumber + ')'
                    : tr('د نسخې معلومات لوستل کېږي...'),
                textDirection: TextDirection.ltr,
              ),
            ),
          ),
          _legalTile('د مرستې مرکز', 'help.html'),
          _legalTile('د کارولو شرایط', 'terms.html'),
          _legalTile('د محرمیت تګلاره', 'privacy.html'),
          _legalTile('د کوکیز تګلاره', 'cookies.html'),
          _legalTile('قانوني معلومات', 'legal.html'),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            leading: const Icon(Icons.code_outlined),
            title: Text(tr('د خلاص سرچینې جوازونه')),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Nawa',
            ),
          ),
          const SizedBox(height: 22),
          const Center(
            child: Text(
              '© Nawa',
              textDirection: TextDirection.ltr,
              style: TextStyle(color: Colors.grey),
            ),
          ),
        ],
        saveable: false,
      );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context),
      child: Builder(
        builder: (context) {
          if (loading) {
            return const Scaffold(
              
              body: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)),
            );
          }
          if (error != null) {
            return Scaffold(
              
              appBar: AppBar(),
              body: _ErrorPanel(message: error!, retry: load),
            );
          }
          return Scaffold(
            
            appBar: AppBar(title: const Text('امستنې')),
            body: ListView(
              padding: EdgeInsets.fromLTRB(
                12, 8, 12, 24 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
                  child: TextField(
                    controller: search,
                    
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: tr('په امستنو کې لټون'),
                      prefixIcon: const Icon(Icons.search_rounded, size: 19),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (visible('حساب your account account information logout')) ...[
                  _settingsRow(
                    'حساب',
                    Icons.person_outline_rounded,
                    _openAccount,
                    subtitle: '@' + txt(widget.me['h']),
                  ),
                  
                ],
                if (txt(widget.me['role']) == 'admin' && visible('فونټونه font fonts admin اپ')) ...[
                  _settingsRow(
                    'د اپ فونټونه (اډمین)',
                    Icons.font_download_outlined,
                    () => open(AdminFontSettingsPage(api: widget.api)),
                    subtitle: tr('د ټولو کارنانو لپاره ۵۰ فونټونه'),
                  ),
                ],
                if (visible('امنیت او لاسرسی security account access sessions')) ...[
                  _settingsRow(
                    'امنیت او لاسرسی',
                    Icons.security_outlined,
                    _openSecurity,
                  ),
                  
                ],
                if (visible('محرمیت privacy private mute block')) ...[
                  _settingsRow(
                    'محرمیت',
                    Icons.lock_outline_rounded,
                    _openPrivacy,
                  ),
                  
                ],
                if (visible('خبرتیاوې notifications alerts')) ...[
                  _settingsRow(
                    'خبرتیاوې',
                    Icons.notifications_none_rounded,
                    _openNotifications,
                  ),
                  
                ],
                if (visible('جوړوونکي عاید creator monetization dashboard tips subscriptions payout'))
                  _settingsRow('د جوړوونکي ډشبورډ', Icons.insights_outlined,
                    () => open(CreatorDashboardPage(api: widget.api, currentUser: widget.me))),
                if (visible('تایید / پریمیم verification verified premium')) ...[
                  _settingsRow(
                    'اشتراک (بلوټیک)',
                    Icons.verified_outlined,
                    () => open(VerificationPage(api: widget.api)),
                  ),
                  
                ],
                if (visible('بڼه display theme appearance')) ...[
                  _settingsRow(
                    'بڼه',
                    Icons.palette_outlined,
                    _openDisplay,
                  ),
                  
                ],
                if (visible('لاسرسی وړتیا accessibility text size motion'))
                  _settingsRow(
                    'لاسرسی وړتیا',
                    Icons.accessibility_new_outlined,
                    () => open(const AccessibilitySettingsPage()),
                  ),
                if (visible('بهرني لینکونه links browser'))
                  _settingsRow('بهرني لینکونه', Icons.open_in_browser, () async {
                    final value = await showDialog<bool>(
                      context: context,
                      builder: (dialog) => SimpleDialog(title: const Text('بهرني لینکونه'), children: [
                        SimpleDialogOption(onPressed: () => Navigator.pop(dialog, true), child: const Text('د اپ دننه براوزر')),
                        SimpleDialogOption(onPressed: () => Navigator.pop(dialog, false), child: const Text('بهرنی براوزر')),
                      ]),
                    );
                    if (value != null) (await SharedPreferences.getInstance()).setBool('links_in_app', value);
                  }),
                if (visible('چټ پیغام chat message'))
                  _settingsRow('چټ', Icons.chat_bubble_outline, _openChat),
                if (visible('ژبې languages app language')) ...[
                  _settingsRow(
                    'ژبې',
                    Icons.language_outlined,
                    _openLanguages,
                  ),
                  
                ],
                if (visible('ذخیره او ډېټا data usage storage video autoplay')) ...[
                  _settingsRow(
                    'ذخیره او ډېټا',
                    Icons.storage_outlined,
                    _openDataUsage,
                  ),
                  
                ],
                if (visible('نورې سرچینې additional resources help legal terms privacy')) ...[
                  _settingsRow(
                    'نورې سرچینې',
                    Icons.help_outline_rounded,
                    _openResources,
                  ),
                ],
                const SizedBox(height: 14),
                FutureBuilder<PackageInfo>(
                  future: PackageInfo.fromPlatform(),
                  builder: (context, snapshot) => snapshot.hasData
                      ? Center(
                          child: Text(
                            snapshot.data!.version +
                                '-prod.' +
                                snapshot.data!.buildNumber,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(color: Theme.of(context).hintColor),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}

class AccountExportPage extends StatefulWidget {
  const AccountExportPage({super.key, required this.api});
  final RasanayApi api;
  @override
  State<AccountExportPage> createState() => _AccountExportPageState();
}

class _AccountExportPageState extends State<AccountExportPage> {
  bool busy = false;

  Future<void> exportData() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final data = await widget.api.exportData();
      await Share.share(
        const JsonEncoder.withIndent('  ').convert(data),
        subject: 'د نوا معلومات',
      );
      if (mounted) showAppSnackBar(context, 'معلومات صادر شول.');
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, '$e');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('د ډېټا اېکسپورټ'))),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.download_for_offline_outlined, size: 58),
            const SizedBox(height: 14),
            Text(
              tr('د خپل حساب معلومات په فایل کې صادر او له نورو اپونو سره یې شریک کړئ.'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: busy ? null : exportData,
              icon: const Icon(Icons.download_outlined),
              label: Text(busy ? tr('چمتو کېږي...') : tr('اېکسپورټ کول')),
            ),
          ],
        ),
      );
}

class AccountDeletePage extends StatefulWidget {
  const AccountDeletePage({
    super.key,
    required this.api,
    required this.onMeChanged,
    required this.onLogout,
  });
  final RasanayApi api;
  final ValueChanged<Map<String, dynamic>?> onMeChanged;
  final Future<void> Function() onLogout;
  @override
  State<AccountDeletePage> createState() => _AccountDeletePageState();
}

class _AccountDeletePageState extends State<AccountDeletePage> {
  final password = TextEditingController();
  bool busy = false;
  bool _hideDeletePw = true;

  Future<void> deleteAccount() async {
    if (busy || password.text.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('حساب حذفول')),
        content: Text(tr('دا کار نه بېرته راګرځي. د حساب د حذف تایید کوئ؟')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('لغوه')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('حذفول')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => busy = true);
    try {
      await widget.api.deleteAccount(password.text);
      widget.onMeChanged(null);
      await widget.onLogout();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, '$e');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('د حساب حذفول'))),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 54),
            const SizedBox(height: 12),
            Text(
              tr('د حساب حذفول به ستاسې حساب او اړوند معلومات لرې کړي.'),
              style: const TextStyle(height: 1.6),
            ),
            const SizedBox(height: 18),
            StatefulBuilder(
              builder: (ctx, setPwState) {
                return TextField(
                  controller: password,
                  obscureText: _hideDeletePw,
                  decoration: InputDecoration(
                    labelText: tr('اوسنی پټنوم'),
                    suffixIcon: IconButton(
                      icon: Icon(_hideDeletePw ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setPwState(() => _hideDeletePw = !_hideDeletePw),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: busy ? null : deleteAccount,
              child: Text(busy ? tr('لږ صبر وکړئ...') : tr('حساب حذفول')),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }
}

class SavedAccountsPage extends StatefulWidget {
  const SavedAccountsPage({
    super.key,
    required this.currentHandle,
    required this.onSwitch,
    required this.onAdd,
  });
  final String currentHandle;
  final Future<void> Function(String handle) onSwitch;
  final LoginAction onAdd;
  @override
  State<SavedAccountsPage> createState() => _SavedAccountsPageState();
}

class _SavedAccountsPageState extends State<SavedAccountsPage> {
  List<Map<String, dynamic>> accounts = [];
  bool loading = true;
  String? switching;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    final items = await SavedAccountStore.all();
    if (mounted) setState(() { accounts = items; loading = false; });
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      surfaceTintColor: Colors.transparent,
      title: const Text('خوندي شوي حسابونه'),
    ),
    body: loading
      ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
      : ListView(children: [
          ...accounts.map((item) {
            final handle = txt(item['handle']);
            final current = handle.toLowerCase() == widget.currentHandle.toLowerCase();
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(txt(item['name'], handle)),
              subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@$handle')),
              trailing: current
                ? const Chip(label: Text('اوسنی حساب'))
                : switching == handle
                  ? const SizedBox(width: 22,height: 22,child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      tooltip: tr('دې حساب ته اوښتل'),
                      icon: const Icon(Icons.switch_account),
                      onPressed: () async {
                        setState(() => switching = handle);
                        try {
                          await widget.onSwitch(handle);
                          if (mounted) Navigator.pop(context);
                        } catch (e) {
                          if (mounted) showAppSnackBar(context, '$e');
                        } finally {
                          if (mounted) setState(() => switching = null);
                        }
                      },
                    ),
            );
          }),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.person_add_alt_1),
            title: const Text('بل حساب ورزیات کړئ'),
            onTap: () async {
              await widget.onAdd(signup: false);
              await load();
            },
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('د حساب نومونه په خوندي زېرمه کې ساتل کېږي؛ د پټنومونو ذخیره نه کېږي او د هر حساب ناسته جلا ده.'),
          ),
        ]),
  );
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  );
}

class EmailVerificationPage extends StatefulWidget {
  const EmailVerificationPage({super.key, required this.api, required this.emailSet});
  final RasanayApi api;
  final bool emailSet;
  @override
  State<EmailVerificationPage> createState() => _EmailVerificationPageState();
}

class _EmailVerificationPageState extends State<EmailVerificationPage> {
  final code = TextEditingController();
  bool sent = false;
  bool busy = false;
  bool verified = false;
  String? error;

  Future<void> sendCode() async {
    setState(() { busy = true; error = null; });
    try {
      await widget.api.sendEmailCode();
      if (mounted) setState(() { sent = true; });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verify() async {
    if (!RegExp(r'^\d{6}$').hasMatch(code.text.trim())) {
      setState(() => error = '۶ عددي کوډ ولیکئ.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      await widget.api.verifyEmailCode(code.text.trim());
      if (mounted) setState(() { verified = true; });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('د برېښنالیک تایید')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      Icon(
        verified ? Icons.mark_email_read_outlined : Icons.email_outlined,
        size: 52,
        color: verified ? brand : Theme.of(context).hintColor,
      ),
      const SizedBox(height: 12),
      Text(
        verified ? 'برېښنالیک مو تایید شو.' : 'د برېښنالیک تایید',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      if (!widget.emailSet)
        const Text('لومړی د حساب معلوماتو برخه کې خپل برېښنالیک ثبت کړئ.')
      else if (verified)
        const Text('ستاسې برېښنالیک په بریالیتوب تایید شو.')
      else ...[
        const Text('د تایید کوډ ستاسې ثبت شوي برېښنالیک ته لېږل کېږي.'),
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            AppLanguage.current == 'en'
                ? "If the code isn't in your Inbox, check your Spam/Junk folder."
                : 'که کوډ په Inbox کې نه وي، د Spam/Junk فولډر هم وګورئ.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 14),
        if (sent) ...[
          TextField(
            controller: code,
            keyboardType: TextInputType.number,
            textDirection: AppLanguage.direction,
            maxLength: 6,
            decoration: InputDecoration(
              labelText: tr('۶ عددي کوډ'),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: busy ? null : verify,
            child: const Text('برېښنالیک تاییدول'),
          ),
        ] else
          FilledButton(
            onPressed: busy ? null : sendCode,
            child: const Text('د تایید کوډ راولېږئ'),
          ),
      ],
      if (busy) const Padding(
        padding: EdgeInsets.all(12),
        child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: const TextStyle(color: Colors.red)),
        ),
    ]),
  );

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }
}

class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({
    super.key,
    required this.api,
    required this.user,
    required this.currentEmail,
    required this.emailVerified,
    required this.onMeChanged,
    required this.onLogout,
    required this.country,
  });
  final RasanayApi api;
  final Map<String, dynamic> user;
  final String currentEmail;
  final bool emailVerified;
  final ValueChanged<Map<String, dynamic>?> onMeChanged;
  final Future<void> Function() onLogout;
  final String country;
  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}
class _AccountSettingsPageState extends State<AccountSettingsPage> {
  late final name = TextEditingController(text: txt(widget.user['n']));
  late final handle = TextEditingController(text: txt(widget.user['h']));
  final email = TextEditingController();
  final currentPassword = TextEditingController();
  bool clearEmail = false;
  bool busy = false;
  String birthDate = '';
  @override
  void initState() { super.initState(); loadBirthDate(); }
  Future<void> loadBirthDate() async {
    try {
      final settings = await widget.api.settings();
      final value = txt(settings['date_of_birth'], txt(widget.user['dob']));
      if (mounted) setState(() => birthDate = value);
    } catch (_) {
      if (mounted) setState(() => birthDate = txt(widget.user['dob']));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('د حساب معلومات')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('د حساب پېژندنه',
                style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('کارن نوم'),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text('@${txt(widget.user['h'])}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 8),
              const Text('ثبت شوی برېښنالیک'),
              Text(
                widget.currentEmail.isEmpty
                    ? 'د برېښنالیک پته د سرور له خوا نه ده راګرځول شوې.'
                    : widget.currentEmail,
                textDirection: TextDirection.ltr,
              ),
              const SizedBox(height: 10),
              const Text('د زېږون نېټه'),
              Text(birthDate.isEmpty ? tr('معلومات نه دي ورکړل شوي') : formatCalendarDate(birthDate)),
              const SizedBox(height: 8),
              const Text('هېواد / سیمه'),
              Text(widget.country.trim().isEmpty ? 'افغانستان' : widget.country),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.emailVerified)
                    const Icon(Icons.verified, size: 16, color: verifiedBlue),
                  const SizedBox(width: 4),
                  Text(
                    widget.emailVerified ? 'تایید شوی' : 'لا تایید شوی نه دی',
                    style: TextStyle(
                      color: widget.emailVerified ? verifiedBlue : Theme.of(context).hintColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      TextField(controller: name, decoration: InputDecoration(labelText: tr('بشپړ نوم'))),
      TextField(controller: handle, textDirection: AppLanguage.direction, decoration: InputDecoration(labelText: tr('کارن نوم'))),
      TextField(controller: email, textDirection: AppLanguage.direction, keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(labelText: tr('نوی برېښنالیک'), helperText: tr('اوسنی برېښنالیک د امنیت لپاره نه ښودل کېږي.'))),
      TextField(controller: currentPassword, obscureText: true, textDirection: AppLanguage.direction,
        decoration: InputDecoration(labelText: tr('اوسنی پټنوم'), helperText: tr('یوازې د برېښنالیک بدلولو یا لرې کولو لپاره اړین دی.'))),
      SwitchListTile(value: clearEmail, onChanged: (v) => setState(() => clearEmail = v), title: const Text('برېښنالیک له حسابه لرې کول')),
      const Text('کارن نوم یوازې هر ۳۰ ورځې بدلولای شئ. د نوي برېښنالیک تایید به اړین وي.'),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: busy ? null : () async {
          setState(() => busy = true);
          try {
            final result = await widget.api.updateAccount(
              name: name.text.trim(),
              handle: handle.text.trim(),
              email: email.text.trim().isEmpty ? null : email.text.trim(),
              clearEmail: clearEmail,
              currentPassword: currentPassword.text,
            );
            widget.onMeChanged(obj(result['user']));
            if (mounted) Navigator.pop(context, true);
          } catch (e) {
            if (mounted) showAppSnackBar(context, '$e');
          } finally {
            if (mounted) setState(() => busy = false);
          }
        },
        child: busy ? const CircularProgressIndicator() : const Text('خوندي کول'),
      ),
      const SizedBox(height: 22),
      OutlinedButton.icon(
        onPressed: busy ? null : widget.onLogout,
        icon: const Icon(Icons.logout_outlined, color: Colors.red),
        label: Text(
          tr('وتل'),
          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.red),
          minimumSize: const Size.fromHeight(48),
        ),
      ),
    ]),
  );
  @override
  void dispose() { name.dispose(); handle.dispose(); email.dispose(); currentPassword.dispose(); super.dispose(); }
}

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({
    super.key,
    required this.api,
    this.handle = '',
  });
  final RasanayApi api;
  final String handle;
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final current = TextEditingController();
  final next = TextEditingController();
  bool busy = false;
  bool obscureCurrent = true;
  bool obscureNext = true;

  Future<void> updatePassword() async {
    if (busy || current.text.isEmpty || next.text.isEmpty) return;
    setState(() => busy = true);
    try {
      await widget.api.changePassword(current.text, next.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, '$e');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void forgotPassword() {
    final navigator = RasanayNavigator.navigatorKey.currentState!;
    Navigator.of(context).pop();
    navigator.push(
      MaterialPageRoute(
        builder: (_) => AuthPage(
          api: widget.api,
          initialForgot: true,
          initialIdentifier: widget.handle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 22,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('پټ نوم بدلول'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: current,
                  obscureText: obscureCurrent,
                  decoration: InputDecoration(
                    labelText: tr('اوسنی پټنوم'),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => obscureCurrent = !obscureCurrent),
                      icon: Icon(obscureCurrent ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    ),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: forgotPassword,
                    child: Text(tr('پټ نوم مو هېر شوی؟')),
                  ),
                ),
                TextField(
                  controller: next,
                  obscureText: obscureNext,
                  decoration: InputDecoration(
                    labelText: tr('نوی پټنوم'),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => obscureNext = !obscureNext),
                      icon: Icon(obscureNext ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: busy ? null : updatePassword,
                  child: Text(busy ? tr('لږ صبر وکړئ...') : tr('دوام / پټ نوم بدلول')),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    super.dispose();
  }
}

class FollowRequestsPage extends StatefulWidget {
  const FollowRequestsPage({super.key, required this.api});
  final RasanayApi api;
  @override
  State<FollowRequestsPage> createState() => _FollowRequestsPageState();
}
class _FollowRequestsPageState extends State<FollowRequestsPage> {
  List<dynamic> requests = [];
  bool loading = true;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final values = await widget.api.followRequests();
      if (mounted) setState(() => requests = values);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      surfaceTintColor: Colors.transparent,
      title: const Text('د تعقیب غوښتنې'),
    ),
    body: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
        : requests.isEmpty ? const _EmptyPanel('اوس د تعقیب غوښتنه نشته.')
        : ListView.builder(
            itemCount: requests.length,
            itemBuilder: (context, i) {
              final row = obj(requests[i]);
              final user = obj(row['user']);
              return ListTile(
                leading: _Avatar(api: widget.api, user: user),
                title: VerifiedName.fromUser(user, overflow: TextOverflow.ellipsis),
                subtitle: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('@${txt(user['h'])}'),
                  ),
                ),
                trailing: Wrap(children: [
                  IconButton(
                    tooltip: tr('منل'),
                    onPressed: () async { await widget.api.reviewFollow(txt(user['id']), true); await load(); },
                    icon: const Icon(Icons.check, color: brand),
                  ),
                  IconButton(
                    tooltip: tr('ردول'),
                    onPressed: () async { await widget.api.reviewFollow(txt(user['id']), false); await load(); },
                    icon: const Icon(Icons.close, color: Colors.red),
                  ),
                ]),
              );
            },
          ),
  );
}

class SessionsPage extends StatefulWidget {
  const SessionsPage({super.key, required this.api, this.onLogout});
  final RasanayApi api;
  final Future<void> Function()? onLogout;
  @override
  State<SessionsPage> createState() => _SessionsPageState();
}
class _SessionsPageState extends State<SessionsPage> {
  List<dynamic> sessions = [];
  bool loading = true;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final values = await widget.api.sessions(); if (mounted) setState(() => sessions = values); }
    catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
    finally { if (mounted) setState(() => loading = false); }
  }
  Future<void> logoutAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('له ټولو وسایلو وتل'),
        content: const Text('دا کار به په نورو موبایلونو او براوزرونو کې هم ستاسې ناستې بندې کړي.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ټولې ناستې بندول')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.api.logoutAll();
      await widget.onLogout?.call();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      surfaceTintColor: Colors.transparent,
      title: const Text('فعالې ناستې'),
      actions: [
        IconButton(
          tooltip: tr('له ټولو وسایلو وتل'),
          onPressed: logoutAll,
          icon: const Icon(Icons.logout_outlined),
        ),
      ],
    ),
    body: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
      : ListView.builder(
          itemCount: sessions.length,
          itemBuilder: (context, i) {
            final session = obj(sessions[i]);
            return ListTile(
              leading: const Icon(Icons.devices_outlined),
              title: Text(txt(session['device'], 'وسیله')),
              subtitle: Text(tr('وروستی فعالیت: ') + relativeTime(session['last_seen'])), 
              trailing: yes(session['current'])
                  ? const Chip(label: Text('دا وسیله'))
                  : IconButton(
                      tooltip: tr('ناسته بنده کړه'),
                      onPressed: () async { await widget.api.revokeSession(txt(session['id'])); await load(); },
                      icon: const Icon(Icons.logout_outlined),
                    ),
            );
          },
        ),
  );
}

class BlockListsPage extends StatefulWidget {
  const BlockListsPage({super.key, required this.api});
  final RasanayApi api;
  @override
  State<BlockListsPage> createState() => _BlockListsPageState();
}
class _BlockListsPageState extends State<BlockListsPage> {
  Map<String, dynamic> data = {};
  bool loading = true;
  Future<void> load() async {
    try { final v = await widget.api.blockLists(); if (mounted) setState(() => data = v); }
    catch (_) {}
    finally { if (mounted) setState(() => loading = false); }
  }
  @override
  void initState() { super.initState(); load(); }
  Widget entry(dynamic value, String route, String label) {
    final user = obj(value);
    return ListTile(
      leading: _Avatar(api: widget.api, user: user),
      title: VerifiedName.fromUser(user, overflow: TextOverflow.ellipsis),
      subtitle: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text('@${txt(user['h'])}'),
        ),
      ),
      trailing: TextButton(
        onPressed: () async { await widget.api.relation(route, txt(user['id'])); await load(); },
        child: Text(label),
      ),
    );
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      surfaceTintColor: Colors.transparent,
      title: const Text('بلاک او خاموش شوي'),
    ),
    body: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)) : ListView(children: [
      const ListTile(title: Text('بلاک شوي حسابونه')),
      ...RasanayApi.list(data['blocked']).map((v) => entry(v, 'unblockUser', 'بلاک لرې کول')),
      const Divider(),
      const ListTile(title: Text('خاموش شوي حسابونه')),
      ...RasanayApi.list(data['muted']).map((v) => entry(v, 'unmuteUser', 'خاموشي لرې کول')),
    ]),
  );
}


class VerificationHubPage extends StatefulWidget {
  const VerificationHubPage({super.key, required this.api, required this.user});
  final RasanayApi api;
  final Map<String, dynamic> user;

  @override
  State<VerificationHubPage> createState() => _VerificationHubPageState();
}

class _VerificationHubPageState extends State<VerificationHubPage> {
  dynamic status;

  @override
  void initState() {
    super.initState();
    widget.api.verificationStatus().then((value) {
      if (mounted) setState(() => status = value);
    }).catchError((_) {});
  }

  void _openRequest({String tier = 'blue', String category = 'journalist'}) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => VerificationPage(
        api: widget.api,
        initialTier: tier,
        initialCategory: category,
      ),
    ));
  }

  Widget _perk(IconData icon, String title, String detail) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 22, color: Theme.of(context).brightness == Brightness.dark
        ? Colors.white70 : Colors.black54),
      const SizedBox(width: 13),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, softWrap: true, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        Text(detail, softWrap: true,
          style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
      ])),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final handle = txt(user['h']);
    final tier = txt(user['verified_tier'], 'none').toLowerCase();
    final verified = yes(user['v']) && const {'blue', 'gold', 'gray'}.contains(tier);
    final date = formatCalendarDate(user['verified_at'] ?? user['created'] ?? user['created_at']);
    final isGold = tier == 'gold';
    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      appBar: AppBar(
        backgroundColor: _xTimelineBackground(context),
        surfaceTintColor: Colors.transparent,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('تایید / پریمیم'),
          if (handle.isNotEmpty)
            Directionality(textDirection: TextDirection.ltr, child: Text('@$handle',
              style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor))),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: verified ? brand.withOpacity(.13) :
                (Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF17191C) : const Color(0xFFF4F5F6)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: verified ? brand.withOpacity(.55) :
                Theme.of(context).dividerColor),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Icon(verified ? Icons.verified_rounded : Icons.workspace_premium_outlined,
                size: 34, color: isGold ? const Color(0xFFD6B15A) : verifiedBlue),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  verified ? 'تایید شوی حساب' : 'د تایید نښه ترلاسه کړئ',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  verified
                    ? '${tier == 'gold' ? 'طلایي' : tier == 'gray' ? 'خړه' : 'آبي'} نښه • $date'
                    : 'د خپل هویت او حساب لپاره د تایید غوښتنه واستوئ.',
                  softWrap: true,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                ),
                if (status != null && txt(obj(status)['status']).isNotEmpty)
                  Text(tr('د غوښتنې حالت: ') + verificationStatusLabel(obj(status)['status']),
                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
              ])),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _openRequest(tier: 'blue'),
                style: FilledButton.styleFrom(
                  backgroundColor: brand,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  minimumSize: const Size(0, 36),
                  shape: const StadiumBorder(),
                ),
                child: Text(verified ? 'ارتقا' : 'پیل کړئ'),
              ),
            ]),
          ),
          const SizedBox(height: 25),
          const Text('اسانتیاوې او ګټې',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          _perk(Icons.verified_outlined, 'آبي تایید نښه او د هویت تایید',
            'د حساب د هویت او اعتبار څرګندول.'),
          _perk(Icons.video_library_outlined, 'اوږده لیکنې او اوږدې ویډیوګانې',
            'د اوږدې منځپانګې خپرول او د ویډیو د خوندي کولو اسانتیاوې.'),
          _perk(Icons.campaign_outlined, 'کم اعلانونه او د ځوابونو لومړیتوب',
            'په فېډ کې د اعلانونو لږه تجربه او د ځوابونو لومړیتوب.'),
          _perk(Icons.edit_outlined, 'د پوسټ سمول (Edit) او ۲۵,۰۰۰ توري',
            'د تایید شوو حسابونو لپاره تر ۱ ساعت پورې د پوسټ سمول او اوږدې لیکنې (عادي حساب: ۲۸۰ توري).'),
          _perk(Icons.workspace_premium_outlined, 'طلایي نښه (سازمانونه او رسنۍ)',
            'د رسمي ادارو، شرکتونو او رسنیو نښه او د کارکوونکو د اکاونټونو تړل (Affiliate Badges).'),
          _perk(Icons.account_balance_outlined, 'خړه نښه (دولتي او رسمي ارګانونه)',
            'د دولتي چارواکو او رسمي بنسټونو ځانګړې پیژندنه او د جعل ضد خوندیتوب.'),
          _perk(Icons.analytics_outlined, 'تحلیلي معلومات او خوندي فولډرونه',
            'د پوسټونو احصایې، خوندي شوي فولډرونه او د پروفایل/اپ تنظیمات.'),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF292114), Color(0xFF100E0A), Color(0xFF070707)],
              ),
              border: Border.all(color: const Color(0xFFD6B15A).withOpacity(.55)),
              boxShadow: [
                BoxShadow(color: const Color(0xFFD6B15A).withOpacity(.15), blurRadius: 22),
              ],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFD6B15A).withOpacity(.13),
                    boxShadow: [BoxShadow(color: const Color(0xFFD6B15A).withOpacity(.25), blurRadius: 16)],
                  ),
                  child: const Icon(Icons.verified_rounded, color: Color(0xFFE5C46A), size: 31),
                ),
                const SizedBox(width: 12),
                const Expanded(child: Text('طلایي تایید / سوداګري ته ارتقا',
                  softWrap: true,
                  style: TextStyle(color: Color(0xFFF0D88E), fontSize: 16, fontWeight: FontWeight.w800))),
              ]),
              const SizedBox(height: 10),
              const Text('د رسنیو، ادارو او شرکتونو لپاره باور او مسلکي وسایل',
                style: TextStyle(color: Colors.white70, height: 1.5)),
              const SizedBox(height: 14),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton.tonal(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => GoldVerificationPage(api: widget.api),
                  )),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD6B15A),
                    foregroundColor: Colors.black,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('نور پوه شئ / ارتقا'),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          if (status != null && txt(obj(status)['staff_note']).isNotEmpty)
            Text(tr('د ادارې یادونه: ') + txt(obj(status)['staff_note']),
              style: TextStyle(color: Theme.of(context).hintColor)),
        ],
      ),
    );
  }
}

class GoldVerificationPage extends StatelessWidget {
  const GoldVerificationPage({super.key, required this.api});
  final RasanayApi api;

  Widget _feature(BuildContext context, IconData icon, String title, String detail) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xFFD6B15A), size: 24),
        const SizedBox(width: 13),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(detail, softWrap: true,
            style: TextStyle(color: Theme.of(context).hintColor, height: 1.45)),
        ])),
      ]),
    );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF000000),
    appBar: AppBar(
      backgroundColor: const Color(0xFF000000),
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: const Text('طلایي تایید / سوداګري'),
    ),
    body: SafeArea(child: Column(children: [
      Expanded(child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          Center(child: Container(
            width: 86, height: 86,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFD6B15A).withOpacity(.12),
              boxShadow: [BoxShadow(color: const Color(0xFFD6B15A).withOpacity(.32), blurRadius: 30)],
              border: Border.all(color: const Color(0xFFD6B15A).withOpacity(.65)),
            ),
            child: const Icon(Icons.verified_rounded, color: Color(0xFFE8C96E), size: 56),
          )),
          const SizedBox(height: 17),
          const Text('د رسنیو، ادارو او شرکتونو لپاره باور او مسلکي وسایل',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFE8C96E), fontWeight: FontWeight.w800, fontSize: 19)),
          const SizedBox(height: 8),
          const Text('طلایي تایید د سازمان رسمي هویت او د هغه د کارکوونکو د حسابونو ترمنځ روښانه اړیکه پیاوړې کوي.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, height: 1.55)),
          const Divider(color: Colors.white24, height: 30),
          _feature(context, Icons.verified_rounded,
            'طلایي نښه او مربع پروفایل انځور',
            'رسمي طلایي تایید نښه او د سازمان لپاره مربع، ګرد-څنډې لرونکی پروفایل انځور.'),
          _feature(context, Icons.groups_2_outlined,
            'د همکارانو نښلول، ویډیو ډاونلوډ او بې‌حده اپلوډ',
            'د طلايي بلوټیک لرونکي بې‌حده MB ویډیو اپلوډ او د ویډیوګانو ډاونلوډ کولی شي. د کارکوونکي تر څنګ یوازې د ادارې لومړۍ لېږل شوې لوګو ښکاره کېږي (بې له اداري تایید خپل‌سر بلوټیک نه ورکول کېږي).'),
          _feature(context, Icons.analytics_outlined,
            'پرمختللی تحلیل او د جعلي هویت ساتنه',
            'د برانډ د لیدنو احصایې، د لومړیتوب ملاتړ او د جعلي/مشابه حسابونو پر وړاندې د ساتنې اسانتیاوې.'),
          const SizedBox(height: 8),
          const Text('بیې د موجودې محلي تایید غوښتنې له فورم سره سمې دي؛ میاشتنی او کلنی فیس په هماغه فورم کې ښکاري.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5)),
        ],
      )),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => VerificationPage(
                api: api, initialTier: 'gold', initialCategory: 'organization',
              ),
            )),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD6B15A),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: const StadiumBorder(),
            ),
            child: const Text('اوس غوښتنه وکړئ',
              style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    ])),
  );
}

class VerificationPage extends StatefulWidget {
  const VerificationPage({
    super.key,
    required this.api,
    this.initialTier = 'blue',
    this.initialCategory = 'journalist',
  });
  final RasanayApi api;
  final String initialTier;
  final String initialCategory;
  @override
  State<VerificationPage> createState() => _VerificationPageState();
}
class _VerificationPageState extends State<VerificationPage> {
  final name = TextEditingController();
  final links = TextEditingController();
  final details = TextEditingController();
  late String category;
  late String tier;
  String period = 'month';
  String? idImage;
  String? paymentReceipt;
  bool busy = false;
  dynamic status;

  @override
  void initState() {
    super.initState();
    category = widget.initialCategory;
    tier = widget.initialTier;
    widget.api.verificationStatus().then((v) {
      if (mounted) setState(() => status = v);
    }).catchError((_) {});
  }

  Future<void> pickIdImage() async {
    try {
      final source = await chooseImageSource(
        context,
        title: 'د پېژندپاڼې انځور وټاکئ',
      );
      if (source == null) return;
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1440,
        maxHeight: 1440,
      );
      if (file == null) return;
      final value = await compressImage(file);
      if (mounted) setState(() => idImage = value);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> pickPaymentReceipt() async {
    try {
      final source = await chooseImageSource(context, title: 'د بانک د تادیې رسید وټاکئ');
      if (source == null) return;
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 1440,
        maxHeight: 1440,
      );
      if (file == null) return;
      final value = await compressImage(file);
      if (mounted) setState(() => paymentReceipt = value);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> submit() async {
    if (tier != 'blue' && (idImage == null || idImage!.isEmpty)) {
      showAppSnackBar(context, 'د Gold/Gray نښې لپاره د هویت سند هم اپلوډ کړئ.');
      return;
    }
    if (tier != 'blue' && (paymentReceipt == null || paymentReceipt!.isEmpty)) {
      showAppSnackBar(context, tr('د Gold/Gray تایید لپاره د تادیې رسید ورزیات کړئ.'));
      return;
    }
    setState(() => busy = true);
    try {
      await widget.api.requestVerification(
        name.text.trim(),
        category,
        links.text.trim(),
        details: details.text.trim(),
        tier: tier,
        period: period,
        paymentReceipt: paymentReceipt,
        idImage: idImage,
      );
      final updatedStatus = await widget.api.verificationStatus();
      if (mounted) {
        setState(() => status = updatedStatus);
        showAppSnackBar(context, 'د تایید غوښتنه ولېږل شوه.');
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget _plan(String id, String name, String price, String note) => Card(
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: tier == id ? const Color(0xFF1D9BF0) : Theme.of(context).dividerColor),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      title: Text('${tr(name)}\n${tr(price)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      subtitle: Text('${tr(note)}\n✓ ${tr(id == 'gold' ? 'طلایي نښه او مربع انځور' : id == 'gray' ? 'خړه دولتي نښه او ګرد انځور' : 'آبي نښه او ګرد انځور')}\n✓ ${tr('په ځوابونو کې لومړیتوب')}\n✓ ${tr('تر ۲۵۰۰۰ تورو اوږد پوسټ')}'),
      trailing: Icon(Icons.verified, color: id == 'gold' ? const Color(0xFFE0A100) : id == 'gray' ? const Color(0xFF71767B) : const Color(0xFF1D9BF0)),
      onTap: busy ? null : () => setState(() {
        tier = id;
        if (id == 'gray') category = 'government_official';
        if (id == 'gold' && category != 'organization') category = 'journalist';
      }),
    ),
  );

  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('پریمیم')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('خپل پلان وټاکئ',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 9),
      _plan('blue', 'آبي نښه', 'وړیا', 'د ادارې له تایید وروسته'),
      _plan('gold', 'طلایي نښه', '۵۰۰ افغانۍ / میاشت', '۶۰۰۰ افغانۍ / کال · رسنۍ او خبریالان'),
      _plan('gray', 'خړه نښه', '۳۰۰ افغانۍ / میاشت', '۳۶۰۰ افغانۍ / کال · دولتي چارواکي'),
      if (status != null)
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: brand.withOpacity(.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('د غوښتنې حالت: ') + verificationStatusLabel(obj(status)['status'])),
              if (txt(obj(status)['full_name']).isNotEmpty)
                Text(tr('قانوني نوم: ') + txt(obj(status)['full_name'])),
              if (txt(obj(status)['category']).isNotEmpty)
                Text(tr('ډول: ') + verificationCategoryLabel(obj(status)['category'])),
              if (txt(obj(status)['proof_links']).isNotEmpty)
                Text(tr('د ثبوت لینکونه: ') + txt(obj(status)['proof_links'])),
              if (txt(obj(status)['details']).isNotEmpty)
                Text(tr('تفصیلي وضاحت: ') + txt(obj(status)['details'])),
              if (txt(obj(status)['tier']).isNotEmpty)
                Text(tr('د تایید کچه: ') + tr(txt(obj(status)['tier']))),
              if (numOf(obj(status)['amount_afn']) > 0)
                Text(tr('د تادیې مبلغ: ') + fa(txt(obj(status)['amount_afn'])) + tr(' افغانۍ')),
              if (txt(obj(status)['payment_status']).isNotEmpty)
                Text(tr('د تادیې حالت: ') + tr(txt(obj(status)['payment_status']))),
              if (txt(obj(status)['staff_note']).isNotEmpty)
                Text(tr('د ادارې یادونه: ') + txt(obj(status)['staff_note'])),
            ],
          ),
        ),
      TextField(controller: name, decoration: InputDecoration(labelText: tr('بشپړ قانوني نوم'))),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        value: category,
        items: const [
          DropdownMenuItem(value: 'journalist', child: Text('خبریال / رسنۍ')),
          DropdownMenuItem(value: 'organization', child: Text('سازمان / شرکت')),
          DropdownMenuItem(value: 'public_figure', child: Text('عامه څېره')),
          DropdownMenuItem(value: 'creator', child: Text('منځپانګه جوړوونکی')),
          DropdownMenuItem(value: 'government_official', child: Text('دولتي چارواکی')),
        ],
        onChanged: (v) {
          setState(() {
            category = v ?? 'journalist';
            if (tier == 'gray' && category != 'government_official') tier = 'blue';
            if (tier == 'gold' &&
                !const {'journalist', 'organization'}.contains(category)) {
              tier = 'blue';
            }
            if (category == 'government_official' && tier == 'gold') tier = 'blue';
          });
        },
      ),
      if (tier != 'blue') ...[
        const SizedBox(height: 10),
        const _BankPaymentCard(),
        const SizedBox(height: 12),
      ],
      DropdownButtonFormField<String>(
        value: tier,
        decoration: InputDecoration(labelText: tr('د تایید نښه او بیه')),
        items: [
          DropdownMenuItem(value: 'blue', child: Text(tr('آبي — وړیا (د ادارې تایید)'))),
          if (category == 'journalist' || category == 'organization')
            DropdownMenuItem(value: 'gold', child: Text(tr('طلایي — ۵۰۰ افغانۍ / میاشت یا ۶۰۰۰ / کال'))),
          if (category == 'government_official')
            DropdownMenuItem(value: 'gray', child: Text(tr('خړه — ۳۰۰ افغانۍ / میاشت یا ۳۶۰۰ / کال'))),
        ],
        onChanged: busy ? null : (v) => setState(() => tier = v ?? 'blue'),
      ),
      if (tier != 'blue') ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: busy ? null : pickIdImage,
          icon: const Icon(Icons.badge_outlined),
          label: Text(idImage == null ? 'د هویت سند اپلوډ کړئ (حتمي)' : 'د هویت سند ټاکل شوی؛ بدلول'),
        ),
        if (idImage != null) SizedBox(height: 100, child: Image.memory(cachedPreviewBytes(idImage!), fit: BoxFit.contain)),
        DropdownButtonFormField<String>(
          value: period,
          decoration: InputDecoration(labelText: tr('د تادیې موده')),
          items: const [
            DropdownMenuItem(value: 'month', child: Text('میاشتنی')),
            DropdownMenuItem(value: 'year', child: Text('کلنی')),
          ],
          onChanged: busy ? null : (v) => setState(() => period = v ?? 'month'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: busy ? null : pickPaymentReceipt,
          icon: const Icon(Icons.receipt_long_outlined),
          label: Text(paymentReceipt == null ? tr('د بانک د تادیې رسید اپلوډ کړئ (حتمي)') : tr('د تادیې رسید ټاکل شوی؛ بدلول')),
        ),
        if (paymentReceipt != null)
          SizedBox(
            height: 110,
            child: Image.memory(
              cachedPreviewBytes(paymentReceipt!),
              fit: BoxFit.contain,
            ),
          ),
      ],
      const SizedBox(height: 10),
      TextField(
        controller: links,
        minLines: 4,
        maxLines: 10,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(
          labelText: tr('د ثبوت لینکونه او تفصیلي وضاحت (هر یو په جلا کرښه)'),
          hintText: tr('د تایید لپاره اړوند معلومات په تفصیل ولیکئ.'),
          alignLabelWithHint: true,
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: details,
        minLines: 5,
        maxLines: 12,
        maxLength: 8000,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(
          labelText: tr('تفصیلي وضاحت'),
          hintText: tr('د خپل هویت، کار او د تایید د اړتیا په اړه اړین معلومات په تفصیل ولیکئ.'),
          alignLabelWithHint: true,
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: pickIdImage,
        icon: const Icon(Icons.badge_outlined),
        label: Text(idImage == null ? 'د پېژندپاڼې انځور (اختیاري، شخصي ساتل کېږي)' : 'د پېژندپاڼې انځور وټاکل شو'),
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: busy ? null : submit,
        child: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('غوښتنه ولېږئ'),
      ),
    ]),
  );

  @override
  void dispose() {
    name.dispose();
    links.dispose();
    details.dispose();
    super.dispose();
  }
}

class _BankPaymentCard extends StatelessWidget {
  const _BankPaymentCard();

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('د بانکي تادیې معلومات'),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(tr('بانک: نوی کابل بانک')),
              SelectableText(tr('د حساب شمېره: 94180038')),
              SelectableText(tr('د کارت شمېره: 9004 0809 4180 0382')),
              Text(tr('د حساب خاوند: HABIBULLAH')),
              const SizedBox(height: 4),
              Text(
                tr('رسید باید اپلوډ شي؛ د حساب د تایید یا اعلان فعالول د مدیر له لاسي تایید وروسته کېږي.'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
}

class BoostPostSheet extends StatefulWidget {
  const BoostPostSheet({super.key, required this.api, required this.postId});
  final RasanayApi api;
  final String postId;

  static Future<bool?> show(BuildContext context, {required RasanayApi api, required String postId}) {
    return showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (_) => BoostPostSheet(api: api, postId: postId),
    );
  }

  @override
  State<BoostPostSheet> createState() => _BoostPostSheetState();
}

class _BoostPostSheetState extends State<BoostPostSheet> {
  String? receipt;
  bool submitting = false;
  String? error;

  Future<void> pickReceipt() async {
    try {
      final source = await chooseImageSource(context, title: 'د بانک رسید اپلوډ کړئ');
      if (source == null) return;
      final file = await ImagePicker().pickImage(source: source, imageQuality: 88, maxWidth: 1440, maxHeight: 1440);
      if (file == null) return;
      final encoded = await compressImage(file);
      if (mounted) setState(() => receipt = encoded);
    } catch (e) { if (mounted) setState(() => error = '$e'); }
  }

  Future<void> submit() async {
    if (receipt == null || receipt!.isEmpty) { setState(() => error = 'د سپانسر کولو لپاره بانکي رسید اړین دی.'); return; }
    setState(() { submitting = true; error = null; });
    try {
      await widget.api.boostPost(postId: widget.postId, paymentReceipt: receipt!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) { if (mounted) setState(() => error = '$e'); }
    finally { if (mounted) setState(() => submitting = false); }
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(
    padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
    child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(tr('سپانسر کول'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      const Text('د پوسټ وده — ۵۰۰ افغانۍ / میاشت (۳۰ ورځې)'),
      const ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.public_outlined), title: Text('هدفمنه سیمه'), subtitle: Text('افغانستان')),
      const Card(child: Padding(padding: EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('نوی کابل بانک', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 8),
        Text('حساب: 94180038'),
        SelectableText('کارت: 9004 0809 4180 0382', textDirection: TextDirection.ltr),
        Text('د حساب لرونکی: HABIBULLAH'),
        Text('د کارت د ختمېدو نېټه نه غواړي.'),
      ]))),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: submitting ? null : pickReceipt, icon: const Icon(Icons.receipt_long_outlined), label: Text(receipt == null ? 'د payment_receipt بانکي رسید اپلوډ کړئ' : 'رسید ټاکل شوی؛ بدلول')),
      if (receipt != null) Padding(padding: const EdgeInsets.only(top: 8), child: Image.memory(cachedPreviewBytes(receipt!), height: 115, fit: BoxFit.contain)),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: submitting ? null : submit, child: submitting ? const CircularProgressIndicator() : const Text('د ادارې تایید ته لېږل'))),
      const SizedBox(height: 4),
      Text('اعلان به د مدیر له تایید او د بانک له لاسي تصدیق وروسته فعال شي.', style: Theme.of(context).textTheme.bodySmall),
    ])),
  ));
}
class SponsoredAdsPage extends StatefulWidget {
  const SponsoredAdsPage({super.key, required this.api});
  final RasanayApi api;
  @override
  State<SponsoredAdsPage> createState() => _SponsoredAdsPageState();
}

class _SponsoredAdsPageState extends State<SponsoredAdsPage> {
  final text = TextEditingController();
  final link = TextEditingController();
  String image = '';
  String? paymentReceipt;
  List<dynamic> items = [];
  bool loading = true, submitting = false;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final values = await widget.api.sponsoredAds();
      if (mounted) setState(() { items = values; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = '$e'; });
    }
  }

  Future<void> pickAdImage() async {
    try {
      final source = await chooseImageSource(context, title: 'د اعلان انځور');
      if (source == null) return;
      final file = await ImagePicker().pickImage(source: source, imageQuality: 85,
        maxWidth: 1400, maxHeight: 1400);
      if (file == null) return;
      final encoded = await compressImage(file);
      if (mounted) setState(() => image = encoded);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> pickAdReceipt() async {
    try {
      final source = await chooseImageSource(context, title: 'د اعلان د بانک رسید وټاکئ');
      if (source == null) return;
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 1440,
        maxHeight: 1440,
      );
      if (file == null) return;
      final encoded = await compressImage(file);
      if (mounted) setState(() => paymentReceipt = encoded);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> submit() async {
    if (text.text.trim().length < 10) {
      showAppSnackBar(context, tr('د اعلان متن لږ تر لږه ۱۰ توري ولیکئ.'));
      return;
    }
    if (paymentReceipt == null || paymentReceipt!.isEmpty) {
      showAppSnackBar(context, tr('د اعلان لپاره د بانک د تادیې رسید اړین دی.'));
      return;
    }
    setState(() { submitting = true; error = null; });
    try {
      await widget.api.submitSponsoredAd(
        text: text.text.trim(),
        paymentReceipt: paymentReceipt!,
        image: image,
        linkUrl: link.text.trim(),
      );
      text.clear();
      link.clear();
      if (mounted) setState(() { image = ''; paymentReceipt = null; });
      await load();
      if (mounted) showAppSnackBar(context, tr('اعلان د ارزونې لپاره ولېږل شو.'));
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  String statusLabel(String value) {
    const labels = {
      'pending':'تر ارزونې لاندې','active':'فعال','paused':'درول شوی',
      'rejected':'رد شوی','expired':'مهلت پای ته رسېدلی'
    };
    return tr(labels[value] ?? value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('سپانسر شوی اعلان')),
    body: ListView(padding: const EdgeInsets.all(14), children: [
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('۵۰۰ افغانۍ / میاشت (۳۰ ورځې)',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('اعلان د مدیر تر تایید او د فیس تر بهرني تایید وروسته فعالېږي. په اپ کې آنلاین تادیه نشته.'),
          const SizedBox(height: 10),
          const _BankPaymentCard(),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: submitting ? null : pickAdReceipt,
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(paymentReceipt == null ? 'د ۵۰۰ افغانیو د تادیې رسید اپلوډ کړئ (حتمي)' : 'رسید ټاکل شوی؛ بیا بدلول'),
          ),
          if (paymentReceipt != null)
            SizedBox(
              height: 110,
              child: Image.memory(
                cachedPreviewBytes(paymentReceipt!),
                fit: BoxFit.contain,
              ),
            ),
          const SizedBox(height: 12),
          TextField(controller: text, minLines: 3, maxLines: 6, maxLength: 1000,
            decoration: InputDecoration(labelText: tr('د اعلان متن'), border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: link, keyboardType: TextInputType.url,
            textDirection: AppLanguage.direction,
            decoration: InputDecoration(labelText: tr('د اعلان لینک (اختیاري)'), border: OutlineInputBorder())),
          const SizedBox(height: 10),
          OutlinedButton.icon(onPressed: submitting ? null : pickAdImage,
            icon: const Icon(Icons.image_outlined),
            label: Text(image.isEmpty ? 'انځور زیاتول (اختیاري)' : 'انځور ټاکل شوی؛ بیا بدلول')),
          if (image.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(cachedPreviewBytes(image), height: 140, fit: BoxFit.cover))),
          const SizedBox(height: 12),
          FilledButton(onPressed: submitting ? null : submit,
            child: submitting ? const CircularProgressIndicator() : const Text('اعلان د تایید لپاره لېږل')),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 8),
            child: Text(error!, style: const TextStyle(color: Colors.red))),
        ],
      ))),
      const SizedBox(height: 8),
      Text(tr('زما اعلانونه'), style: Theme.of(context).textTheme.titleMedium),
      if (loading) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator(minHeight: 2))
      else if (items.isEmpty) _EmptyPanel(tr('تر اوسه مو اعلان نه دی لېږلی.'))
      else ...items.map((value) {
        final item = obj(value);
        final note = txt(item['staff_note']);
        return Card(child: ListTile(
          title: Text(txt(item['text']), maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(statusLabel(txt(item['status'])) + ' • ' + tr('۵۰۰ افغانۍ / میاشت') +
            (note.isNotEmpty ? '\n' + note : '')),
          isThreeLine: note.isNotEmpty,
        ));
      }),
    ]),
  );

  @override
  void dispose() { text.dispose(); link.dispose(); super.dispose(); }
}

class AdminFontSettingsPage extends StatefulWidget {
  const AdminFontSettingsPage({super.key, required this.api});
  final RasanayApi api;

  @override
  State<AdminFontSettingsPage> createState() => _AdminFontSettingsPageState();
}

class _AdminFontSettingsPageState extends State<AdminFontSettingsPage> {
  static const List<Map<String, String>> _langs = [
    {'code': 'ps', 'label': 'پښتو', 'sample': 'نوا — د ازادو نظرونو شبکه او چټک خبرونه'},
    {'code': 'fa', 'label': 'دري / فارسي', 'sample': 'نوا — شبکه آزاد اندیشه‌ها و خبرهای فوری'},
    {'code': 'en', 'label': 'English', 'sample': 'Nawa — Fast, clean modern social feed'},
    {'code': 'ar', 'label': 'عربي', 'sample': 'نوا — منصة التواصل السريعة والحديثة'},
    {'code': 'ur', 'label': 'اردو', 'sample': 'نوا — تیز اور خوبصورت سماجی نیٹ ورک'},
  ];

  static const List<String> _arabicScript50 = [
    'IBM Plex Sans Arabic',
    'Vazirmatn',
    'Cairo',
    'Tajawal',
    'Almarai',
    'Noto Sans Arabic',
    'Noto Kufi Arabic',
    'Noto Naskh Arabic',
    'Readex Pro',
    'Rubik',
    'Amiri',
    'Lateef',
    'Scheherazade New',
    'Markazi Text',
    'Harmattan',
    'Changa',
    'El Messiri',
    'Mada',
    'Lalezar',
    'Lemonada',
    'Mirza',
    'Rakkas',
    'Aref Ruqaa',
    'Reem Kufi',
    'Reem Kufi Fun',
    'Reem Kufi Ink',
    'Katibeh',
    'Jomhuria',
    'Qahiri',
    'Alkalami',
    'Blaka',
    'Blaka Hollow',
    'Gulzar',
    'Marhey',
    'Baloo Bhaijaan 2',
    'Alexandria',
    'Zain',
    'Beiruti',
    'Handjet',
    'Fustat',
    'Playpen Sans Arabic',
    'Noto Nastaliq Urdu',
    'Kufam',
    'Vibes',
    'Amiri Quran',
    'Badeen Display',
    'IBM Plex Sans',
    'Inter',
    'Roboto',
    'Poppins',
  ];

  static const List<String> _latin50 = [
    'IBM Plex Sans',
    'Inter',
    'Roboto',
    'Poppins',
    'Open Sans',
    'Montserrat',
    'Lato',
    'Nunito',
    'Plus Jakarta Sans',
    'DM Sans',
    'Manrope',
    'Outfit',
    'Space Grotesk',
    'Work Sans',
    'Rubik',
    'Quicksand',
    'Mulish',
    'Raleway',
    'Ubuntu',
    'Merriweather',
    'Playfair Display',
    'Fira Sans',
    'Barlow',
    'Source Sans 3',
    'Figtree',
    'Urbanist',
    'Sora',
    'Lexend',
    'Cabin',
    'Karla',
    'Josefin Sans',
    'Archivo',
    'Titillium Web',
    'Heebo',
    'Assistant',
    'Oxygen',
    'PT Sans',
    'Noto Sans',
    'Kanit',
    'Prompt',
    'Hind',
    'Overpass',
    'Red Hat Display',
    'Be Vietnam Pro',
    'Bricolage Grotesque',
    'Onest',
    'Instrument Sans',
    'Albert Sans',
    'IBM Plex Sans Arabic',
    'Cairo',
  ];

  String _selectedLang = 'ps';
  String _query = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(AppFontController.sync(widget.api));
  }

  List<String> _fontsForLang(String code) {
    final base = code == 'en' ? _latin50 : _arabicScript50;
    if (_query.trim().isEmpty) return base;
    final q = _query.trim().toLowerCase();
    return base.where((f) => f.toLowerCase().contains(q)).toList();
  }

  Future<void> _selectFont(String fontName, {bool applyAll = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final updated = await widget.api.adminSaveAppFont(
        applyAll ? 'all' : _selectedLang,
        fontName,
      );
      await AppFontController.setFonts(updated);
      if (mounted) {
        showAppSnackBar(context, '${tr('فونټ د ټولو کارنانو لپاره بدل شو')}: $fontName');
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final langObj = _langs.firstWhere((l) => l['code'] == _selectedLang, orElse: () => _langs.first);
    final list = _fontsForLang(_selectedLang);
    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      appBar: AppBar(
        backgroundColor: _xTimelineBackground(context),
        title: Text(tr('د اپ فونټونه (اډمین)')),
      ),
      body: ValueListenableBuilder<Map<String, String>>(
        valueListenable: AppFontController.fonts,
        builder: (context, fontMap, _) {
          final current = fontMap[_selectedLang] ?? 'IBM Plex Sans Arabic';
          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: _langs.map((l) {
                    final sel = l['code'] == _selectedLang;
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(l['label']!),
                        selected: sel,
                        onSelected: (_) => setState(() => _selectedLang = l['code']!),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: tr('په فونټونو کې لټون...'),
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (_saving) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: _xTimelineDivider(context)),
                  itemBuilder: (context, i) {
                    final fontName = list[i];
                    final isSelected = fontName == current;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: isSelected ? brand : brand.withOpacity(0.12),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? Colors.white : brand,
                          ),
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              fontName,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isSelected ? brand : null,
                              ),
                            ),
                          ),
                          if (isSelected) Icon(Icons.check_circle_rounded, color: brand, size: 20),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          langObj['sample']!,
                          style: _safeGoogleFontStyle(fontName, fontSize: 15, height: 1.5),
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: tr('ټولو ژبو ته یې وټاکئ'),
                        icon: const Icon(Icons.done_all_rounded, size: 19),
                        onPressed: _saving ? null : () => _selectFont(fontName, applyAll: true),
                      ),
                      onTap: _saving ? null : () => _selectFont(fontName),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.api, required this.role});
  final RasanayApi api;
  final String role;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  String tab = 'reports';
  String reportSection = 'posts';
  String reportCategory = 'all';
  bool loading = true;
  bool refreshing = false;
  String? error;
  final search = TextEditingController();
  List<dynamic> reports = [];
  List<dynamic> appeals = [];
  List<dynamic> users = [];
  List<dynamic> verifications = [];
  List<dynamic> deletions = [];
  List<dynamic> sponsoredAds = [];
  List<dynamic> exploreAds = [];
  final exploreAdTitleController = TextEditingController();
  final exploreAdSubtitleController = TextEditingController();
  final exploreAdAdvertiserController = TextEditingController();
  final exploreAdLinkController = TextEditingController();
  final exploreAdImgUrlController = TextEditingController();
  final exploreAdVideoUrlController = TextEditingController();
  String? exploreAdPickedPath;
  String? exploreAdPickedVideoPath;
  bool exploreAdActive = true;
  bool savingExploreAd = false;
  List<dynamic> audit = [];
  Map<String, dynamic> creatorQueue = {};
  Map<String, dynamic> appUpdateSettings = {};
  final minVersionController = TextEditingController();
  final latestVersionController = TextEditingController();
  final updateMessageController = TextEditingController();
  final apkUrlController = TextEditingController();
  bool savingAppUpdate = false;

  bool get isAdmin => widget.role == 'admin';

  @override
  void initState() {
    super.initState();
    load();
  }

  bool _hasCurrentTabData() {
    switch (tab) {
      case 'reports': return reports.isNotEmpty;
      case 'appeals': return appeals.isNotEmpty;
      case 'users': return users.isNotEmpty;
      case 'verification': return verifications.isNotEmpty;
      case 'deletions': return deletions.isNotEmpty;
      case 'sponsored': return sponsoredAds.isNotEmpty;
      case 'explore_ads': return exploreAds.isNotEmpty;
      case 'audit': return audit.isNotEmpty;
      case 'app_update': return appUpdateSettings.isNotEmpty;
      case 'creator_payments': return creatorQueue.isNotEmpty;
      default: return false;
    }
  }

  Future<void> load() async {
    if (!mounted) return;
    final hasData = _hasCurrentTabData();
    setState(() {
      loading = !hasData;
      refreshing = hasData;
      error = null;
    });
    try {
      if (tab == 'reports') {
        reports = await widget.api.adminReports();
      } else if (tab == 'appeals') {
        appeals = await widget.api.adminAppeals();
      } else if (tab == 'users') {
        users = await widget.api.adminUsers(search.text.trim());
      } else if (tab == 'verification') {
        verifications = await widget.api.adminVerifications();
      } else if (tab == 'deletions' && isAdmin) {
        deletions = await widget.api.adminDeletionRequests();
      } else if (tab == 'sponsored' && isAdmin) {
        sponsoredAds = await widget.api.adminSponsoredAds();
      } else if (tab == 'explore_ads' && isAdmin) {
        exploreAds = await widget.api.adminExploreAds();
      } else if (tab == 'audit' && isAdmin) {
        audit = await widget.api.adminAudit();
      } else if (tab == 'creator_payments' && isAdmin) {
        creatorQueue = await widget.api.adminCreatorQueue();
      } else if (tab == 'app_update' && isAdmin) {
        appUpdateSettings = await widget.api.adminAppUpdate();
        minVersionController.text = txt(appUpdateSettings['min_version_code']);
        latestVersionController.text = txt(appUpdateSettings['latest_version_name']);
        updateMessageController.text = txt(appUpdateSettings['update_message']);
        apkUrlController.text = txt(appUpdateSettings['apk_download_url']);
      }
      if (mounted) setState(() { loading = false; refreshing = false; });
    } catch (e) {
      if (mounted) setState(() {
        loading = false;
        refreshing = false;
        error = e.toString();
      });
    }
  }

  Future<void> _creatorPaymentAction(Map<String, dynamic> item, String type, String decision) async {
    final note = await _reasonDialog(decision == 'approve' ? 'د جوړوونکي رسید تایید' : 'د جوړوونکي رسید ردول');
    if (note == null) return;
    try {
      await widget.api.reviewCreatorPayment(
        type: type,
        id: txt(item['id']),
        decision: decision,
        note: note,
      );
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _creatorPayoutAction(Map<String, dynamic> item, String action) async {
    final note = await _reasonDialog(
      action == 'paid' ? 'د پیسو ورکړه ثبتول' : (action == 'approve' ? 'د پیسو ایستل تایید' : 'د پیسو ایستل ردول'),
    );
    if (note == null) return;
    try {
      await widget.api.reviewCreatorPayout(
        id: txt(item['id']),
        action: action,
        note: note,
      );
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Widget _creatorPaymentCard(Map<String, dynamic> item, String type) {
    final supporter = obj(item['supporter']);
    final creator = obj(item['creator']);
    final label = type == 'tip' ? 'یو ځل ملاتړ' : 'د جوړوونکي ګډون';
    final receiptType = type == 'tip' ? 'creator_tip' : 'creator_subscription';
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label + ' · ' + txt(item['amount_afn']) + ' افغانۍ',
            style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Directionality(textDirection: TextDirection.ltr, child: Text('له: ' + txt(supporter['name']) + ' (@' + txt(supporter['handle']) + ')')),
          Directionality(textDirection: TextDirection.ltr, child: Text('ته: ' + txt(creator['name']) + ' (@' + txt(creator['handle']) + ')')),
          if (type == 'subscription')
            Text('د ګډون موده: ' + (txt(item['plan']) == 'year' ? 'کلنی' : 'میاشتنی')),
          if (txt(item['note']).isNotEmpty) Text('یادونه: ' + txt(item['note'])),
          Text(relativeTime(item['created']), style: Theme.of(context).textTheme.bodySmall),
          if (yes(item['has_receipt']))
            TextButton.icon(
              onPressed: () => _showPaymentReceipt(txt(item['id']), type: receiptType),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('د تادیې رسید کتل'),
            ),
          Wrap(children: [
            TextButton(
              onPressed: () => _creatorPaymentAction(item, type, 'reject'),
              child: const Text('ردول'),
            ),
            FilledButton.tonal(
              onPressed: () => _creatorPaymentAction(item, type, 'approve'),
              child: const Text('رسید تاییدول'),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _creatorPaymentsBody() {
    if (!isAdmin) return const _EmptyPanel('دا برخه یوازې عمومي مدیر لیدلی شي.');
    final tips = RasanayApi.list(creatorQueue['tips']).map(obj).toList();
    final subscriptions = RasanayApi.list(creatorQueue['subscriptions']).map(obj).toList();
    final payouts = RasanayApi.list(creatorQueue['payouts']).map(obj).toList();
    if (tips.isEmpty && subscriptions.isEmpty && payouts.isEmpty) {
      return const _EmptyPanel('د جوړوونکي د تایید نوې غوښتنه نشته.');
    }
    return ListView(
      children: [
        if (tips.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.fromLTRB(14, 14, 14, 4),
            child: Text('د ملاتړ رسیدونه', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
          ...tips.map((item) => _creatorPaymentCard(item, 'tip')),
        ],
        if (subscriptions.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.fromLTRB(14, 14, 14, 4),
            child: Text('د د جوړوونکي ګډون رسیدونه', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
          ...subscriptions.map((item) => _creatorPaymentCard(item, 'subscription')),
        ],
        if (payouts.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.fromLTRB(14, 14, 14, 4),
            child: Text('د پیسو ایستلو غوښتنې', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
          ...payouts.map((item) {
            final creator = obj(item['creator']);
            return Card(
              margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(txt(item['amount_afn']) + ' افغانۍ · ' + txt(creator['name']),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                  Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(creator['handle']) + ' · ' + txt(item['method']))),
                  Text(txt(item['destination_details'])),
                  Text(relativeTime(item['created']), style: Theme.of(context).textTheme.bodySmall),
                  Wrap(children: [
                    if (txt(item['status']) == 'pending') ...[
                      TextButton(onPressed: () => _creatorPayoutAction(item, 'reject'), child: const Text('ردول')),
                      FilledButton.tonal(onPressed: () => _creatorPayoutAction(item, 'approve'), child: const Text('تایید')),
                    ],
                    if (txt(item['status']) == 'approved')
                      FilledButton.tonal(onPressed: () => _creatorPayoutAction(item, 'paid'), child: const Text('ورکړه وشوه')),
                  ]),
                ]),
              ),
            );
          }),
        ],
      ],
    );
  }

  Future<void> _saveAppUpdate() async {
    if (savingAppUpdate) return;
    setState(() => savingAppUpdate = true);
    try {
      await widget.api.saveAdminAppUpdate({
        'force_update': yes(appUpdateSettings['force_update']),
        'min_version_code': int.tryParse(minVersionController.text.trim()) ?? 0,
        'latest_version_name': latestVersionController.text.trim(),
        'update_message': updateMessageController.text.trim(),
        'apk_download_url': apkUrlController.text.trim(),
      });
      if (mounted) showAppSnackBar(context, tr('د اپ د تازه کولو امستنې خوندي شوې.'));
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => savingAppUpdate = false);
    }
  }

  Future<String?> _reasonDialog(String title, {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: tr('د اقدام لامل یا یادونه'),
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('تایید')),
        ],
      ),
    );
    controller.dispose();
    return value;
  }

  Future<void> _openReportUrl(String value) async {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      if (mounted) showAppSnackBar(context, tr('د راپور لینک ناسم دی.'));
      return;
    }
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) showAppSnackBar(context, tr('لینک پرانیستل نه شو.'));
    } catch (error) {
      if (mounted) showAppSnackBar(context, '$error');
    }
  }

  Future<void> _reportAction(Map<String, dynamic> item, String action) async {
    final reason = await _reasonDialog('د راپور ارزونه');
    if (reason == null) return;
    try {
      await widget.api.adminReportAction(
        reportId: txt(item['id']),
        action: action,
        reason: reason,
      );
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _appealAction(Map<String, dynamic> item, String action) async {
    final note = await _reasonDialog(
      action == 'approve' ? 'بیا غوښتنه منل' : 'بیا غوښتنه ردول',
    );
    if (note == null) return;
    try {
      await widget.api.adminAppealAction(
        id: txt(item['id']),
        action: action,
        note: note,
      );
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _verificationAction(Map<String, dynamic> item, String action) async {
    final reason = await _reasonDialog(action == 'approve' ? 'غوښتنه منل' : 'غوښتنه ردول');
    if (reason == null || reason.isEmpty) return;
    try {
      await widget.api.adminVerificationAction(
        requestId: txt(item['id']),
        action: action,
        reason: reason,
      );
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _userAction(Map<String, dynamic> item, String action) async {
    final user = obj(item['user']);
    var apiAction = action;
    String? role;
    String? tier;
    String? organizationId;
    var identityConfirmed = false;
    var days = 7;

    if (action.startsWith('role_')) {
      apiAction = 'role';
      role = action.substring('role_'.length);
    } else if (action.startsWith('tier_')) {
      apiAction = 'tier';
      tier = action.substring('tier_'.length);
      if (tier == 'gold' || tier == 'gray') {
        final controller = TextEditingController(text: '30');
        final entered = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(tr('د تایید نښې د اعتبار ورځې')),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: tr('ورځې؛ ۳۰ میاشت او ۳۶۵ کال')),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغوه'))),
              FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: Text(tr('تایید'))),
            ],
          ),
        );
        controller.dispose();
        if (entered == null) return;
        days = int.tryParse(entered) ?? 0;
        if (days < 1 || days > 3650) {
          showAppSnackBar(context, tr('د اعتبار ورځې باید له ۱ تر ۳۶۵۰ وي.'));
          return;
        }
      } else {
        days = 0;
      }
    } else if (action == 'org_link') {
      final controller = TextEditingController();
      final entered = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('د زرین سازمان پېژندشمېره')),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: tr('Organization ID')),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغوه'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: Text(tr('تایید'))),
          ],
        ),
      );
      controller.dispose();
      if (entered == null || entered.isEmpty) return;
      organizationId = entered;
    }

    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('د کارن حساب حذفول')),
          content: Directionality(textDirection: TextDirection.ltr, child: Text(tr('ایا د @') + txt(user['h']) + tr(' حساب او اړوند معلومات حذف کړئ؟ دا کار بېرته نه راګرځي.'))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('لغوه'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حذف تاییدول'))),
          ],
        ),
      );
      if (confirmed != true) return;
      identityConfirmed = true;
    }

    final reason = await _reasonDialog('د کارن مدیریت');
    if (reason == null) return;
    try {
      await widget.api.adminUserAction(
        userId: txt(user['id']),
        action: apiAction,
        reason: reason,
        role: role,
        tier: tier,
        days: days,
        organizationId: organizationId,
        identityConfirmed: identityConfirmed,
      );
      showAppSnackBar(context, tr('اداري اقدام ثبت شو.'));
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _deletionAction(Map<String, dynamic> item, String action) async {
    var identityConfirmed = false;
    if (action == 'complete') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('د حذف غوښتنه بشپړول'),
          content: const Text('یوازې هغه وخت ادامه ورکړئ چې د حساب د مالک هویت مو له بهرني تماس څخه تایید کړی وي.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('هویت تایید شوی؛ حذف یې کړه')),
          ],
        ),
      );
      if (confirm != true) return;
      identityConfirmed = true;
    }
    final reason = await _reasonDialog('د حذف غوښتنې یادونه');
    if (reason == null) return;
    try {
      await widget.api.adminDeletionAction(
        id: txt(item['id']), action: action,
        reason: reason, identityConfirmed: identityConfirmed,
      );
      showAppSnackBar(context, tr('اداري اقدام ثبت شو.'));
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _sponsoredAction(Map<String, dynamic> item, String action) async {
    if (action == 'approve') {
      final paymentConfirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('اعلان فعالول'),
          content: const Text('د ۵۰۰ افغانۍ د یوې میاشتې فیس له اعلان ورکوونکي څخه په بهرني ډول تایید کړئ؛ د اپ دننه تادیه نه ترسره کېږي. ایا تادیه تایید ده؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تادیه تایید او فعالول')),
          ],
        ),
      );
      if (paymentConfirmed != true) return;
    }
    final note = await _reasonDialog('د اعلان ارزونه');
    if (note == null) return;
    try {
      await widget.api.adminSponsoredAction(id: txt(item['id']), action: action, note: note);
      showAppSnackBar(context, tr('اداري اقدام ثبت شو.'));
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _showVerificationId(String id) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FutureBuilder<Uint8List>(
            future: widget.api.adminVerificationImage(id),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(height: 180, child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)));
              }
              if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                return Padding(padding: const EdgeInsets.all(18),
                  child: Text(tr('شخصي سند ونه لوستل شو: ') + (snapshot.error?.toString() ?? '')));
              }
              return InteractiveViewer(child: Image.memory(snapshot.data!, fit: BoxFit.contain));
            },
          ),
        ),
      ),
    );
  }

  Future<void> _showPaymentReceipt(String id, {String type = 'verification'}) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FutureBuilder<Uint8List>(
            future: widget.api.adminPaymentReceipt(id, type: type),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(height: 180, child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)));
              }
              if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(tr('د تادیې رسید ونه لوستل شو: ') + (snapshot.error?.toString() ?? '')),
                );
              }
              return InteractiveViewer(child: Image.memory(snapshot.data!, fit: BoxFit.contain));
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if ((tab == 'audit' || tab == 'deletions' || tab == 'sponsored' || tab == 'explore_ads' || tab == 'creator_payments' || tab == 'app_update') && !isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('اداري برخه')),
        body: const _EmptyPanel('د پلټنې ثبت یوازې عمومي مدیر لیدلی شي.'),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('اداري برخه')),
      body: SafeArea(
        top: false,
        child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _AdminTab(label: 'راپورونه', selected: tab == 'reports', onTap: () { setState(() => tab = 'reports'); load(); }),
                _AdminTab(label: 'بیا غوښتنې', selected: tab == 'appeals', onTap: () { setState(() => tab = 'appeals'); load(); }),
                _AdminTab(label: 'کارنان', selected: tab == 'users', onTap: () { setState(() => tab = 'users'); load(); }),
                _AdminTab(label: 'تایید غوښتنې', selected: tab == 'verification', onTap: () { setState(() => tab = 'verification'); load(); }),
                if (isAdmin) _AdminTab(label: 'حذف غوښتنې', selected: tab == 'deletions', onTap: () { setState(() => tab = 'deletions'); load(); }),
                if (isAdmin) _AdminTab(label: 'سپانسر شوي', selected: tab == 'sponsored', onTap: () { setState(() => tab = 'sponsored'); load(); }),
                if (isAdmin) _AdminTab(label: 'د سرچ اعلانات', selected: tab == 'explore_ads', onTap: () { setState(() => tab = 'explore_ads'); load(); }),
                if (isAdmin) _AdminTab(label: 'پلټنې', selected: tab == 'audit', onTap: () { setState(() => tab = 'audit'); load(); }),
                if (isAdmin) _AdminTab(label: 'د جوړوونکو پیسې', selected: tab == 'creator_payments', onTap: () { setState(() => tab = 'creator_payments'); load(); }),
                if (isAdmin) _AdminTab(label: 'د اپ تازه کول', selected: tab == 'app_update', onTap: () { setState(() => tab = 'app_update'); load(); }),
              ],
            ),
          ),
          if (tab == 'users')
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: search,
                onSubmitted: (_) => load(),
                decoration: InputDecoration(
                  hintText: tr('د نوم یا کارن نوم له مخې لټون'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(onPressed: load, icon: const Icon(Icons.arrow_forward)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          if (loading)
            const Expanded(child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)))
          else if (error != null && !_hasCurrentTabData())
            Expanded(child: _ErrorPanel(message: error!, retry: load))
          else
            Expanded(
              child: Column(
                children: [
                  if (refreshing) const LinearProgressIndicator(minHeight: 2),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: Row(children: [
                        Expanded(child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                        TextButton(onPressed: load, child: Text(tr('بیا هڅه'))),
                      ]),
                    ),
                  Expanded(child: _body()),
                ],
              ),
            ),
        ],
      ),
      ),
    );
  }

  Widget _exploreAdsBody() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          tr('د سرچ پاڼې اعلان خپرول'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: exploreAdAdvertiserController,
          decoration: InputDecoration(labelText: tr('د اعلانوونکي نوم (مثلاً Webull)')),
        ),
        TextField(
          controller: exploreAdTitleController,
          decoration: InputDecoration(labelText: tr('د اعلان سرلیک')),
        ),
        TextField(
          controller: exploreAdSubtitleController,
          decoration: InputDecoration(labelText: tr('لنډ تفصیل')),
        ),
        TextField(
          controller: exploreAdLinkController,
          keyboardType: TextInputType.url,
          textDirection: AppLanguage.direction,
          decoration: InputDecoration(labelText: tr('لینک (URL)')),
        ),
        TextField(
          controller: exploreAdImgUrlController,
          keyboardType: TextInputType.url,
          textDirection: AppLanguage.direction,
          decoration: InputDecoration(labelText: tr('د انځور لینک (ګوګل / بهرنی - اختیاري)')),
        ),
        TextField(
          controller: exploreAdVideoUrlController,
          keyboardType: TextInputType.url,
          textDirection: AppLanguage.direction,
          decoration: InputDecoration(labelText: tr('د ویډیو لینک (ګوګل / بهرنی - اختیاري)')),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
                if (picked != null && mounted) {
                  setState(() => exploreAdPickedPath = picked.path);
                }
              },
              icon: const Icon(Icons.image_outlined),
              label: Text(exploreAdPickedPath == null ? tr('انځور وټاکئ') : tr('انځور وټاکل شو ✓')),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
                if (picked != null && mounted) {
                  setState(() => exploreAdPickedVideoPath = picked.path);
                }
              },
              icon: const Icon(Icons.videocam_outlined),
              label: Text(exploreAdPickedVideoPath == null ? tr('ویډیو وټاکئ') : tr('ویډیو وټاکل شوه ✓')),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr('فعال')),
                Switch(
                  value: exploreAdActive,
                  onChanged: (v) => setState(() => exploreAdActive = v),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: savingExploreAd ? null : () async {
            setState(() => savingExploreAd = true);
            try {
              await widget.api.adminSaveExploreAd({
                'advertiser': exploreAdAdvertiserController.text.trim(),
                'title': exploreAdTitleController.text.trim(),
                'subtitle': exploreAdSubtitleController.text.trim(),
                'link_url': exploreAdLinkController.text.trim(),
                'image_url': exploreAdImgUrlController.text.trim(),
                'video_url': exploreAdVideoUrlController.text.trim(),
                'active': exploreAdActive ? '1' : '0',
              }, imagePath: exploreAdPickedPath, videoPath: exploreAdPickedVideoPath);
              exploreAdAdvertiserController.clear();
              exploreAdTitleController.clear();
              exploreAdSubtitleController.clear();
              exploreAdLinkController.clear();
              exploreAdImgUrlController.clear();
              exploreAdVideoUrlController.clear();
              exploreAdPickedPath = null;
              exploreAdPickedVideoPath = null;
              await load();
              if (mounted) showAppSnackBar(context, tr('د سرچ اعلان خپور شو.'));
            } catch (e) {
              if (mounted) showAppSnackBar(context, '$e');
            } finally {
              if (mounted) setState(() => savingExploreAd = false);
            }
          },
          icon: const Icon(Icons.campaign_outlined),
          label: savingExploreAd
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(tr('اعلان خپور کړئ')),
        ),
        const SizedBox(height: 20),
        Divider(color: _xTimelineDivider(context)),
        const SizedBox(height: 8),
        Text(tr('خپاره شوي اعلانات'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (exploreAds.isEmpty)
          _EmptyPanel(tr('تر اوسه د سرچ کوم اعلان نه دی خپور شوی.'))
        else
          ...exploreAds.map((raw) {
            final ad = obj(raw);
            final id = numOf(ad['id']);
            final active = yes(ad['active']);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: txt(ad['img']).isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image(
                          image: diskCachedImageProvider(widget.api.imageUrl(txt(ad['img']))),
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      )
                    : const Icon(Icons.campaign_outlined),
                title: Text(txt(ad['title'], txt(ad['advertiser']))),
                subtitle: Text('${txt(ad['advertiser'])} • ${active ? tr('فعال') : tr('بند')}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: active,
                      onChanged: (v) async {
                        await widget.api.adminSaveExploreAd({
                          'id': id,
                          'title': txt(ad['title']),
                          'subtitle': txt(ad['subtitle']),
                          'advertiser': txt(ad['advertiser']),
                          'link_url': txt(ad['link_url']),
                          'image_url': txt(ad['img']),
                          'active': v ? '1' : '0',
                        });
                        await load();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                      onPressed: () async {
                        await widget.api.adminDeleteExploreAd(id);
                        await load();
                      },
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _appUpdateBody() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(tr('د اپلیکیشن تازه کول'),
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('اجباري تازه کول فعالول')),
          subtitle: Text(tr('د لږ تر لږه جوړښت څخه زړې نسخې به اپ ته دننه نه پرېږدي.')),
          value: yes(appUpdateSettings['force_update']),
          onChanged: (value) => setState(() => appUpdateSettings['force_update'] = value),
        ),
        TextField(
          controller: minVersionController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr('لږ تر لږه جوړښت نمبر (min_version_code)')),
        ),
        TextField(
          controller: latestVersionController,
          decoration: InputDecoration(labelText: tr('د نوې نسخې نوم')),
        ),
        TextField(
          controller: updateMessageController,
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(labelText: tr('د تازه کولو پیغام')),
        ),
        TextField(
          controller: apkUrlController,
          keyboardType: TextInputType.url,
          textDirection: AppLanguage.direction,
          decoration: InputDecoration(
            labelText: tr('مستقیم نصب فایل ډاونلوډ پته'),
            helperText: tr('لوی نصب فایل د مستقیم HTTPS لینک له لارې ورکړئ.'),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: savingAppUpdate ? null : _saveAppUpdate,
          icon: const Icon(Icons.save_outlined),
          label: savingAppUpdate
              ? const CircularProgressIndicator()
              : Text(tr('امستنې خوندي کړئ')),
        ),
      ],
    );
  }

  Widget _body() {
    if (tab == 'creator_payments') return _creatorPaymentsBody();
    if (tab == 'app_update' && isAdmin) return _appUpdateBody();
    if (tab == 'explore_ads' && isAdmin) return _exploreAdsBody();
    if (tab == 'appeals') {
      if (appeals.isEmpty) return const _EmptyPanel('اوس د بیا غوښتنې پرانیستې موضوع نشته.');
      return ListView.builder(
        itemCount: appeals.length,
        itemBuilder: (context, index) {
          final item = obj(appeals[index]);
          final user = obj(item['user']);
          return Card(
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Directionality(textDirection: TextDirection.ltr, child: Text('${txt(user['name'])} (@${txt(user['handle'])})',
                    style: const TextStyle(fontWeight: FontWeight.bold))),
                  Text(tr('د حساب حالت: ') + accountStatusLabel(item['account_status'])),
                  if (txt(item['moderation_reason']).isNotEmpty)
                    Text(tr('د بندېدو لامل:') + ' ' + txt(item['moderation_reason'])),
                  const SizedBox(height: 8),
                  Text(txt(item['text'])),
                  Text(relativeTime(item['created']),
                    style: Theme.of(context).textTheme.bodySmall),
                  Wrap(children: [
                    TextButton(
                      onPressed: () => _appealAction(item, 'reject'),
                      child: const Text('ردول'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => _appealAction(item, 'approve'),
                      child: const Text('منل او حساب فعالول'),
                    ),
                  ]),
                ],
              ),
            ),
          );
        },
      );
    }
    if (tab == 'reports') {
      final postReports = reports.where((r) {
        final t = txt(obj(r)['target_type']);
        return t == 'post' || t == 'comment' || t == 'message';
      }).toList();
      final profileReports = reports.where((r) => txt(obj(r)['target_type']) == 'account').toList();

      bool matchesCategory(dynamic raw) {
        if (reportSection != 'posts' || reportCategory == 'all') return true;
        final reason = txt(obj(raw)['reason']);
        if (reportCategory == 'profanity_nsfw') {
          return reason == 'profanity' || reason == 'nsfw' || reason == 'child_safety';
        }
        if (reportCategory == 'spam') return reason == 'spam';
        if (reportCategory == 'hate_violence') {
          return reason == 'hate' || reason == 'violence' || reason == 'harassment';
        }
        return reason != 'profanity' && reason != 'nsfw' && reason != 'child_safety' &&
            reason != 'spam' && reason != 'hate' && reason != 'violence' && reason != 'harassment';
      }

      final filtered = (reportSection == 'posts' ? postReports : profileReports)
          .where(matchesCategory)
          .toList();

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'posts',
                  label: Text('${tr('د پوسټونو راپورونه')} (${postReports.length})'),
                  icon: const Icon(Icons.article_outlined, size: 18),
                ),
                ButtonSegment(
                  value: 'profiles',
                  label: Text('${tr('د پروفایلونو راپورونه')} (${profileReports.length})'),
                  icon: const Icon(Icons.person_outline, size: 18),
                ),
              ],
              selected: {reportSection},
              onSelectionChanged: (s) => setState(() => reportSection = s.first),
            ),
          ),
          if (reportSection == 'posts')
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  for (final cat in const [
                    ['all', 'ټول'],
                    ['profanity_nsfw', 'بدې کلمې / فحشا'],
                    ['spam', 'سپم لېنکونه'],
                    ['hate_violence', 'کرکه / تاوتریخوالی'],
                    ['other', 'نور'],
                  ])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(tr(cat[1])),
                        selected: reportCategory == cat[0],
                        onSelected: (_) => setState(() => reportCategory = cat[0]),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: filtered.isEmpty
                ? const _EmptyPanel('په دې برخه کې پرانیستی راپور نشته.')
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = obj(filtered[index]);
                      final target = obj(item['target']);
                      final targetType = txt(item['target_type']);
                      final reportedPostUrl = targetType == 'post' || targetType == 'comment'
                          ? txt(target['target_url'])
                          : '';
                      final reportedProfile = obj(
                        item['reported_profile'] ?? target['profile'],
                      );
                      final reportedProfileUrl = txt(
                        target['profile_url'],
                        txt(reportedProfile['url']),
                      );
                      final impersonatedUser = obj(
                        item['impersonated_user'] ?? target['impersonated_user'],
                      );
                      final impersonatedUrl = txt(impersonatedUser['url']);
                      final reporterValue = item['reporter'] ??
                          item['reported_by'] ??
                          item['reporter_user'] ??
                          item['user'] ??
                          item['actor'];
                      final reporter = obj(reporterValue);
                      final reporterName = txt(
                        item['reporter_name'],
                        txt(reporter['n'], txt(reporter['name'], txt(reporterValue))),
                      );
                      final reporterHandle = txt(
                        item['reporter_handle'],
                        txt(reporter['h'], txt(reporter['handle'])),
                      );
                      final targetImage = txt(target['image']);
                      final targetVideo = txt(target['video']);
                      const targetTypes = <String, String>{
                        'post': 'پوسټ',
                        'account': 'حساب',
                        'comment': 'تبصره',
                        'message': 'پیغام',
                      };
                      return Card(
                        margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('راپور: ') +
                                    tr(targetTypes[targetType] ?? targetType) +
                                    ' • ' + reportReasonLabel(item['reason']),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              if (reporterName.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    tr('راپور ورکوونکی: ') + reporterName +
                                        (reporterHandle.isNotEmpty ? ' (@$reporterHandle)' : ''),
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.45),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Theme.of(context).dividerColor),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (txt(target['name']).isNotEmpty || txt(target['handle']).isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          '${txt(target['name'])} (@${txt(target['handle'])})',
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                        ),
                                      ),
                                    Text(txt(target['text'], txt(target['name'], 'منځپانګه'))),
                                    if (targetImage.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: DiskCachedImage(
                                          widget.api.imageUrl(targetImage),
                                          height: 160,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                        ),
                                      ),
                                    ],
                                    if (targetVideo.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.videocam_outlined, size: 18),
                                            const SizedBox(width: 4),
                                            Text(tr('پوسټ ویډیو لري')),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (reportedPostUrl.isNotEmpty ||
                                  reportedProfileUrl.isNotEmpty ||
                                  impersonatedUrl.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 5),
                                  child: Wrap(
                                    spacing: 5,
                                    runSpacing: 2,
                                    children: [
                                      if (reportedPostUrl.isNotEmpty)
                                        TextButton.icon(
                                          onPressed: () => _openReportUrl(reportedPostUrl),
                                          icon: const Icon(Icons.article_outlined, size: 17),
                                          label: const Text('راپور شوی پوسټ'),
                                        ),
                                      if (reportedProfileUrl.isNotEmpty)
                                        TextButton.icon(
                                          onPressed: () => _openReportUrl(reportedProfileUrl),
                                          icon: const Icon(Icons.person_outline, size: 17),
                                          label: Text(
                                            'راپور شوی پروفایل' +
                                                (txt(reportedProfile['handle']).isNotEmpty
                                                    ? ' @${txt(reportedProfile['handle'])}'
                                                    : ''),
                                          ),
                                        ),
                                      if (impersonatedUrl.isNotEmpty)
                                        TextButton.icon(
                                          onPressed: () => _openReportUrl(impersonatedUrl),
                                          icon: const Icon(Icons.person_search_outlined, size: 17),
                                          label: Text(
                                            'ځان‌ښودل شوی اصلي حساب' +
                                                (txt(impersonatedUser['handle']).isNotEmpty
                                                    ? ' @${txt(impersonatedUser['handle'])}'
                                                    : ''),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              if (txt(item['note']).isNotEmpty) Text(tr('یادونه: ') + txt(item['note'])),
                              Text(relativeTime(item['created']), style: Theme.of(context).textTheme.bodySmall),
                              Wrap(spacing: 5, children: [
                                TextButton(onPressed: () => _reportAction(item, 'dismiss'), child: const Text('ردول')),
                                TextButton(onPressed: () => _reportAction(item, 'warn'), child: const Text('خبرتیا')),
                                if (targetType != 'account')
                                  TextButton(
                                    onPressed: () => _reportAction(item, 'delete'),
                                    child: Text(targetType == 'post' ? 'یوازې پوسټ لرې کول' : 'منځپانګه حذف'),
                                  ),
                                TextButton(onPressed: () => _reportAction(item, 'suspend'), child: const Text('ځنډول')),
                                TextButton(onPressed: () => _reportAction(item, 'ban'), child: const Text('بندول')),
                              ]),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    }
    if (tab == 'users') {
      if (users.isEmpty) return const _EmptyPanel('کارن ونه موندل شو.');
      return ListView.builder(
        itemCount: users.length,
        itemBuilder: (context, index) {
          final item = obj(users[index]);
          final user = obj(item['user']);
          return ListTile(
            leading: _Avatar(api: widget.api, user: user, size: 42),
            title: VerifiedName(
              name: txt(user['n']),
              verified: yes(user['v']),
              verifiedTier: txt(user['verified_tier'], 'blue'),
              miniBadge: txt(user['mini_badge']),
                      miniBadgeLogo: txt(user['organization_logo']),
              isSpokesperson: yes(user['is_spokesperson']),
              organizationName: txt(user['organization_name']),
            ),
            subtitle: Text(
              '@' + txt(user['h']) + ' • ' + roleLabel(item['role']) + ' • ' + accountStatusLabel(item['status']),
              textDirection: TextDirection.ltr,
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (action) => _userAction(item, action),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'suspend', child: Text('ځنډول')),
                const PopupMenuItem(value: 'ban', child: Text('دایمي بندول')),
                const PopupMenuItem(value: 'unban', child: Text('بېرته فعالول')),
                if (isAdmin) ...[
                  const PopupMenuItem(value: 'role_admin', child: Text('عمومي مدیر کول')),
                  const PopupMenuItem(value: 'role_moderator', child: Text('څارونکی کول')),
                  const PopupMenuItem(value: 'role_user', child: Text('عادي کارن ته اړول')),
                  const PopupMenuItem(value: 'tier_blue', child: Text('آبي تایید ورکول')),
                  const PopupMenuItem(value: 'tier_none', child: Text('تایید نښه لرې کول')),
                  const PopupMenuItem(value: 'spokesperson_on', child: Text('د ویاند نښه ورکول')),
                  const PopupMenuItem(value: 'spokesperson_off', child: Text('د ویاند نښه لرې کول')),
                  const PopupMenuItem(value: 'org_link', child: Text('له زرین سازمان سره تړل')),
                  const PopupMenuItem(value: 'org_unlink', child: Text('د سازمان تړاو لرې کول')),
                  const PopupMenuItem(value: 'delete', child: Text('حساب ړنګول')),
                ],
              ],
            ),
          );
        },
      );
    }
    if (tab == 'verification') {
      if (verifications.isEmpty) return const _EmptyPanel('د تایید غوښتنه نشته.');
      return ListView.builder(
        itemCount: verifications.length,
        itemBuilder: (context, index) {
          final item = obj(verifications[index]);
          final user = obj(item['user']);
          return Card(
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(txt(item['full_name']), style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('@${txt(user['handle'])} • ${verificationCategoryLabel(item['category'])}',
                  textDirection: TextDirection.ltr),
                if (txt(item['proof_links']).isNotEmpty) Text(txt(item['proof_links'])),
                if (isAdmin && yes(item['has_private_id']))
                  Align(alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => _showVerificationId(txt(item['id'])),
                      icon: const Icon(Icons.badge_outlined),
                      label: const Text('د پېژندپاڼې سند کتل'),
                    )),
                if (txt(item['details']).isNotEmpty) Text(tr('تفصیلي وضاحت: ') + txt(item['details'])),
                Text(tr('د تایید غوښتل شوې کچه: ') + tr(txt(item['tier'], 'blue'))),
                if (numOf(item['amount_afn']) > 0)
                  Text(tr('د تادیې مبلغ: ') + fa('${numOf(item['amount_afn'])}') + tr(' افغانۍ')),
                Text(tr('د تادیې حالت: ') + tr(txt(item['payment_status'], 'not_required'))),
                if (isAdmin && yes(item['has_payment_receipt']))
                  TextButton.icon(
                    onPressed: () => _showPaymentReceipt(txt(item['id'])),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(tr('د بانکي رسید کتل')),
                  ),
                Text(tr('حالت: ') + verificationStatusLabel(item['status'])),
                if (isAdmin && txt(item['status']) == 'pending')
                  Wrap(children: [
                    TextButton(onPressed: () => _verificationAction(item, 'approve'), child: const Text('منل')),
                    TextButton(onPressed: () => _verificationAction(item, 'reject'), child: const Text('ردول')),
                  ]),
              ]),
            ),
          );
        },
      );
    }
    if (tab == 'deletions') {
      if (deletions.isEmpty) return _EmptyPanel(tr('د حساب د حذف نوې غوښتنه نشته.'));
      return ListView.builder(
        itemCount: deletions.length,
        itemBuilder: (context, index) {
          final item = obj(deletions[index]);
          return Card(
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(item['handle']), style: const TextStyle(fontWeight: FontWeight.bold))),
                Text(tr('د تماس پته: ') + txt(item['contact_email'])),
                Text(tr('برېښنالیک له حساب سره برابر: ') + (yes(item['email_matches']) ? tr('هو') : tr('نه'))),
                if (txt(item['note']).isNotEmpty) Text(tr('یادونه: ') + txt(item['note'])),
                Text(tr('غوښتنه: ') + relativeTime(item['created'])),
                Wrap(spacing: 6, children: [
                  TextButton(onPressed: () => _deletionAction(item, 'contacted'), child: const Text('اړیکه نیول شوې')),
                  TextButton(onPressed: () => _deletionAction(item, 'reject'), child: const Text('ردول')),
                  FilledButton.tonal(onPressed: () => _deletionAction(item, 'complete'), child: const Text('هویت تایید او حذف')),
                ]),
              ]),
            ),
          );
        },
      );
    }
    if (tab == 'sponsored') {
      if (sponsoredAds.isEmpty) return _EmptyPanel(tr('د سپانسر شوي اعلان غوښتنه نشته.'));
      return ListView.builder(
        itemCount: sponsoredAds.length,
        itemBuilder: (context, index) {
          final item = obj(sponsoredAds[index]);
          final user = obj(item['user']);
          return Card(
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Directionality(textDirection: TextDirection.ltr, child: Text(txt(user['name']) + ' (@' + txt(user['handle']) + ')',
                  style: const TextStyle(fontWeight: FontWeight.bold))),
                Text(tr('۵۰۰ افغانۍ / میاشت') + ' • ' + tr(txt(item['status']))),
                Text(txt(item['text'])),
                if (txt(item['link_url']).isNotEmpty)
                  Text(txt(item['link_url']), textDirection: TextDirection.ltr),
                if (isAdmin && yes(item['has_payment_receipt']))
                  TextButton.icon(
                    onPressed: () => _showPaymentReceipt(txt(item['id']), type: 'sponsored'),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(tr('د بانکي رسید کتل')),
                  ),
                Text(relativeTime(item['created']), style: Theme.of(context).textTheme.bodySmall),
                if (txt(item['staff_note']).isNotEmpty) Text(tr('یادونه: ') + txt(item['staff_note'])),
                Wrap(spacing: 6, children: [
                  FilledButton.tonal(onPressed: () => _sponsoredAction(item, 'approve'), child: const Text('تادیه تایید او فعالول')),
                  TextButton(onPressed: () => _sponsoredAction(item, 'pause'), child: Text(tr('درول'))),
                  TextButton(onPressed: () => _sponsoredAction(item, 'reject'), child: const Text('ردول')),
                ]),
              ]),
            ),
          );
        },
      );
    }
    if (tab == 'audit') {
      return ListView.builder(
        itemCount: audit.length,
        itemBuilder: (context, index) {
          final item = obj(audit[index]);
          final actor = obj(item['actor']);
          return ListTile(
            title: Text('${txt(actor['name'])} — ${txt(item['action'])}'),
            subtitle: Text('${txt(item['detail'])} • ${relativeTime(item['created'])}'),
          );
        },
      );
    }
    return const SizedBox.shrink();
  }

  @override
  void dispose() {
    search.dispose();
    minVersionController.dispose();
    latestVersionController.dispose();
    updateMessageController.dispose();
    apkUrlController.dispose();
    super.dispose();
  }
}

class _AdminTab extends StatelessWidget {
  const _AdminTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    child: Text(label, style: TextStyle(
      color: selected ? brand : null,
      fontWeight: selected ? FontWeight.bold : FontWeight.normal,
    )),
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Text(text, textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).hintColor)),
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_outlined, size: 42),
        const SizedBox(height: 10),
        Text(localizeErrorMessage(message), textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton.tonal(onPressed: retry, child: const Text('بیا هڅه وکړئ')),
      ]),
    ),
  );
}


class ListsPage extends StatefulWidget {
  const ListsPage({super.key, required this.api, required this.me});
  final RasanayApi api;
  final Map<String, dynamic>? me;
  @override
  State<ListsPage> createState() => _ListsPageState();
}
class _ListsPageState extends State<ListsPage> {
  List<dynamic> items = [];
  bool loading = true;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final cached = widget.api.swr['lists'];
    if (cached != null) { items = cached; loading = false; }
    try {
      final values = await widget.api.lists();
      widget.api.swr['lists'] = values;
      if (mounted) setState(() { items = values; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }

  Future<void> edit([Map<String, dynamic>? item]) async {
    final name = TextEditingController(text: txt(item?['name']));
    final description = TextEditingController(text: txt(item?['description']));
    var visibility = txt(item?['visibility'], 'private');
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: Text(item == null ? tr('نوی لېست') : tr('لېست سمول')),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, maxLength: 80, decoration: InputDecoration(labelText: tr('د لېست نوم'))),
          TextField(controller: description, maxLength: 240, maxLines: 2, decoration: InputDecoration(labelText: tr('تشریح'))),
          DropdownButtonFormField<String>(
            value: visibility,
            decoration: InputDecoration(labelText: tr('محرمیت')),
            items: [
              DropdownMenuItem(value: 'public', child: Text(tr('عام'))),
              DropdownMenuItem(value: 'private', child: Text(tr('شخصي'))),
            ],
            onChanged: (v) => update(() { visibility = v ?? 'private'; }),
          ),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغوه'))),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isNotEmpty) {
                Navigator.pop(ctx, [name.text.trim(), description.text.trim(), visibility]);
              }
            },
            child: Text(tr('ساتل')),
          ),
        ],
      )),
    );
    name.dispose(); description.dispose();
    if (result == null) return;
    try {
      if (item == null) {
        await widget.api.createList(name: result[0], description: result[1], visibility: result[2]);
      } else {
        await widget.api.updateList(id: txt(item['id']), name: result[0], description: result[1], visibility: result[2]);
      }
      await load();
    } catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
  }

  Future<void> manageMembers(Map<String, dynamic> item) async {
    final handle = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.viewInsetsOf(ctx).bottom + 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('د لېست غړي'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          TextField(controller: handle, textDirection: AppLanguage.direction,
            decoration: InputDecoration(labelText: tr('د کارن نوم'), hintText: '@username')),
          FilledButton.icon(
            onPressed: () async {
              try {
                await widget.api.addListMember(txt(item['id']), handle.text.trim());
                handle.clear();
                if (ctx.mounted) Navigator.pop(ctx);
                await load();
              } catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
            },
            icon: const Icon(Icons.person_add_alt_1), label: Text(tr('غړی ورزیاتول')),
          ),
          FutureBuilder<List<dynamic>>(
            future: widget.api.listMembers(txt(item['id'])),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(16), child: SizedBox(width: double.infinity, child: LinearProgressIndicator(minHeight: 2)));
              if (snapshot.data!.isEmpty) return Padding(padding: const EdgeInsets.all(16), child: Text(tr('تر اوسه غړی نشته')));
              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 230),
                child: ListView(
                  shrinkWrap: true,
                  children: snapshot.data!.map((value) {
                    final member = obj(value);
                    return ListTile(
                      title: Text(txt(member['name'])),
                      subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(member['handle']))),
                      trailing: IconButton(
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: () async {
                          await widget.api.removeListMember(txt(item['id']), txt(member['id']));
                          if (ctx.mounted) Navigator.pop(ctx);
                          await load();
                        },
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ]),
      )),
    );
    handle.dispose();
  }

  Future<void> _selectAction(String action, Map<String, dynamic> item) async {
    try {
      if (action == 'pin') {
        await widget.api.pinList(txt(item['id']), !yes(item['is_pinned']));
        await load();
      } else if (action == 'members') {
        await manageMembers(item);
      } else if (action == 'edit') {
        await edit(item);
      } else if (action == 'delete') {
        final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: Text(tr('لېست ړنګول؟')),
          content: Text(tr('دا لېست او د هغه غړي ړنګ شي؟')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('لغوه'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ړنګول'))),
          ],
        ));
        if (ok == true) { await widget.api.deleteList(txt(item['id'])); await load(); }
      }
    } catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      title: Text(tr('لېستونه')),
      actions: [
      IconButton(onPressed: edit, tooltip: tr('نوی لېست'), icon: const Icon(Icons.add)),
    ]),
    body: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
      : error != null ? _ErrorPanel(message: error!, retry: load)
      : items.isEmpty ? _EmptyPanel(tr('تر اوسه لېست نشته.'))
      : RefreshIndicator(
        onRefresh: load,
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = obj(items[i]);
            final pinned = yes(item['is_pinned']);
            return Container(
              decoration: BoxDecoration(
                color: _xTimelineBackground(context),
                border: Border(bottom: BorderSide(color: _xTimelineDivider(context), width: .6)),
              ),
              child: ListTile(
                dense: false,
                leading: Icon(pinned ? Icons.push_pin_outlined : Icons.list_alt, color: pinned ? brand : null),
                title: Text(txt(item['name'])),
                subtitle: Text(txt(item['description']) + '\n' + shortCount(item['member_count']) + ' ' + tr('غړي')),
                isThreeLine: true,
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => ListTimelinePage(api: widget.api, list: item),
                )),
                trailing: PopupMenuButton<String>(
                  onSelected: (value) => _selectAction(value, item),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'pin', child: Text(pinned ? tr('له سر څخه لرې کول') : tr('پین کول'))),
                    PopupMenuItem(value: 'members', child: Text(tr('غړي اداره کول'))),
                    PopupMenuItem(value: 'edit', child: Text(tr('سمول'))),
                    PopupMenuItem(value: 'delete', child: Text(tr('ړنګول'))),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: edit, icon: const Icon(Icons.add), label: Text(tr('نوی لېست')),
    ),
  );
}

class ListTimelinePage extends StatefulWidget {
  const ListTimelinePage({super.key, required this.api, required this.list});
  final RasanayApi api;
  final Map<String, dynamic> list;
  @override
  State<ListTimelinePage> createState() => _ListTimelinePageState();
}
class _ListTimelinePageState extends State<ListTimelinePage> {
  List<dynamic> posts = [];
  bool loading = true;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final value = await widget.api.listTimeline(txt(widget.list['id']));
      if (mounted) setState(() { posts = RasanayApi.list(value['items']); loading = false; error = null; });
    } catch (e) { if (mounted) setState(() { error = '$e'; loading = false; }); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _xTimelineBackground(context),
    appBar: AppBar(
      backgroundColor: _xTimelineBackground(context),
      title: Text(txt(widget.list['name'], tr('لېست'))),
    ),
    body: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
      : error != null ? _ErrorPanel(message: error!, retry: load)
      : posts.isEmpty ? _EmptyPanel(tr('په دې لېست کې پوسټ نشته.'))
      : RefreshIndicator(
        onRefresh: load,
        child: ListView.builder(
          padding: const EdgeInsets.all(10),
          itemCount: posts.length,
          itemBuilder: (context, i) {
            final post = obj(posts[i]); final user = obj(post['user']);
            return Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: _xTimelineBackground(context),
                border: Border(bottom: BorderSide(color: _xTimelineDivider(context), width: .6)),
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Directionality(textDirection: TextDirection.ltr, child: Text(txt(user['n']) + '  @' + txt(user['h']),
                  style: const TextStyle(fontWeight: FontWeight.bold))),
                const SizedBox(height: 7),
                Text(txt(post['text']), style: const TextStyle(height: 1.7)),
              ]),
            );
          },
        ),
      ),
  );
}

class CommunitiesPage extends StatefulWidget {
  const CommunitiesPage({super.key, required this.api, required this.me});
  final RasanayApi api;
  final Map<String, dynamic>? me;
  @override
  State<CommunitiesPage> createState() => _CommunitiesPageState();
}
class _CommunitiesPageState extends State<CommunitiesPage> {
  List<dynamic> items = [];
  bool loading = true;
  String? error;
  final search = TextEditingController();
  String query = '';
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    final cached = widget.api.swr['communities:$query'];
    if (cached != null) { items = cached; loading = false; }
    try {
      final values = await widget.api.communities(query: query);
      widget.api.swr['communities:$query'] = values;
      if (mounted) setState(() { items = values; loading = false; error = null; });
    } catch (e) { if (mounted) setState(() { error = '$e'; loading = false; }); }
  }
  Future<void> create() async {
    final name = TextEditingController(), description = TextEditingController(), rules = TextEditingController();
    final avatar = TextEditingController(), banner = TextEditingController();
    final result = await showDialog<List<String>>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('نوی انجمن جوړول')),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, maxLength: 80, decoration: InputDecoration(labelText: tr('د انجمن نوم'))),
        TextField(controller: description, maxLength: 400, maxLines: 2, decoration: InputDecoration(labelText: tr('تشریح'))),
        TextField(controller: rules, maxLength: 3000, maxLines: 3, decoration: InputDecoration(labelText: tr('د انجمن اصول'))),
        TextField(controller: avatar, maxLength: 500, textDirection: AppLanguage.direction, decoration: InputDecoration(labelText: tr('د انجمن د انځور پته'))),
        TextField(controller: banner, maxLength: 500, textDirection: AppLanguage.direction, decoration: InputDecoration(labelText: tr('د انجمن د سرليک انځور پته'))),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغوه'))),
        FilledButton(onPressed: () {
          if (name.text.trim().isNotEmpty) Navigator.pop(ctx, [name.text.trim(), description.text.trim(), rules.text.trim(), avatar.text.trim(), banner.text.trim()]);
        }, child: Text(tr('جوړول'))),
      ],
    ));
    name.dispose(); description.dispose(); rules.dispose(); avatar.dispose(); banner.dispose();
    if (result == null) return;
    try {
      final created = await widget.api.createCommunity(name: result[0], description: result[1], rules: result[2], avatar: result[3], banner: result[4]);
      await load();
      if (mounted) await Navigator.push(context, MaterialPageRoute(
        builder: (_) => CommunityDetailPage(api: widget.api, communityId: txt(created['id']), me: widget.me),
      ));
    } catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('انجمنونه')), actions: [
      IconButton(onPressed: create, tooltip: tr('نوی انجمن'), icon: const Icon(Icons.add)),
    ]),
    body: Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          controller: search,
          onSubmitted: (value) { query = value.trim(); load(); },
          decoration: InputDecoration(
            hintText: tr('انجمنونه ولټوئ'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(onPressed: () { search.clear(); query = ''; load(); }, icon: const Icon(Icons.clear)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
          ),
        ),
      ),
      Expanded(child: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
        : error != null ? _ErrorPanel(message: error!, retry: load)
        : items.isEmpty ? _EmptyPanel(tr('تر اوسه انجمن نشته.'))
        : RefreshIndicator(
          onRefresh: load,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final community = obj(items[i]);
              return Card(child: ListTile(
                leading: CircleAvatar(
                  backgroundImage: txt(community['avatar']).isNotEmpty ? diskCachedImageProvider(txt(community['avatar'])) : null,
                  child: txt(community['avatar']).isEmpty ? const Icon(Icons.groups_outlined) : null,
                ),
                title: Text(txt(community['name'])),
                subtitle: Text(txt(community['description']) + '\n' + shortCount(community['member_count']) + ' ' + tr('غړي')),
                isThreeLine: true,
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => CommunityDetailPage(api: widget.api, communityId: txt(community['id']), me: widget.me),
                )).then((_) => load()),
              ));
            },
          ),
        ),
      ),
    ]),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: create, icon: const Icon(Icons.add), label: Text(tr('نوی انجمن')),
    ),
  );
  @override
  void dispose() { search.dispose(); super.dispose(); }
}

class CommunityDetailPage extends StatefulWidget {
  const CommunityDetailPage({super.key, required this.api, required this.communityId, required this.me});
  final RasanayApi api;
  final String communityId;
  final Map<String, dynamic>? me;
  @override
  State<CommunityDetailPage> createState() => _CommunityDetailPageState();
}
class _CommunityDetailPageState extends State<CommunityDetailPage> {
  final text = TextEditingController();
  Map<String, dynamic> community = {};
  List<dynamic> posts = [];
  bool loading = true, sending = false;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      final result = await widget.api.communityTimeline(widget.communityId);
      if (mounted) setState(() {
        community = obj(result['community']); posts = RasanayApi.list(result['items']);
        loading = false; error = null;
      });
    } catch (e) { if (mounted) setState(() { error = '$e'; loading = false; }); }
  }
  Future<void> joinLeave() async {
    try {
      if (yes(community['joined'])) await widget.api.leaveCommunity(widget.communityId);
      else await widget.api.joinCommunity(widget.communityId);
      await load();
    } catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
  }
  Future<void> publish() async {
    if (text.text.trim().isEmpty || sending) return;
    setState(() => sending = true);
    try { await widget.api.communityPost(widget.communityId, text.text.trim()); text.clear(); await load(); }
    catch (e) { if (mounted) showAppSnackBar(context, '$e'); }
    finally { if (mounted) setState(() => sending = false); }
  }
  bool get _isManager => ['owner','moderator'].contains(txt(community['my_role']));
  bool get _isOwner => txt(community['my_role']) == 'owner';

  Future<void> _editRules() async {
    final controller = TextEditingController(text: txt(community['rules']));
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('د انجمن اصول سمول'),
        content: TextField(controller: controller, maxLines: 7, maxLength: 3000,
          decoration: InputDecoration(hintText: tr('د انجمن اصول ولیکئ'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('خوندي کول')),
        ],
      ),
    );
    if (result == true) {
      try {
        await widget.api.updateCommunityRules(widget.communityId, controller.text.trim());
        await load();
      } catch (e) {
        if (mounted) showAppSnackBar(context, '$e');
      }
    }
    controller.dispose();
  }

  Future<void> _manageCommunity() async {
    if (!_isManager) return;
    List<dynamic> members = [];
    List<dynamic> requests = [];
    List<dynamic> bannedMembers = [];
    try {
      members = await widget.api.communityMembers(widget.communityId);
      requests = await widget.api.communityJoinRequests(widget.communityId);
      bannedMembers = await widget.api.communityBannedMembers(widget.communityId);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) {
          Future<void> refresh() async {
            try {
              members = await widget.api.communityMembers(widget.communityId);
              requests = await widget.api.communityJoinRequests(widget.communityId);
              bannedMembers = await widget.api.communityBannedMembers(widget.communityId);
              await load();
              updateSheet(() {});
            } catch (e) {
              if (mounted) showAppSnackBar(context, '$e');
            }
          }
          Future<void> review(Map<String, dynamic> person, String decision) async {
            try {
              await widget.api.reviewCommunityJoinRequest(widget.communityId, txt(person['id']), decision);
              await refresh();
            } catch (e) {
              if (mounted) showAppSnackBar(context, '$e');
            }
          }
          Future<void> memberAction(Map<String, dynamic> person, String action) async {
            try {
              final userId = txt(person['id']);
              if (action == 'ban') {
                await widget.api.banCommunityMember(widget.communityId, userId);
              } else if (action == 'moderator' || action == 'member') {
                await widget.api.setCommunityRole(widget.communityId, userId, action);
              }
              await refresh();
            } catch (e) {
              if (mounted) showAppSnackBar(context, '$e');
            }
          }
          return SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .82,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              const Text('د انجمن مدیریت', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              if (_isOwner)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('د ګډون غوښتنې تاییدول'),
                  subtitle: const Text('غړي به د مدیر له تایید وروسته شاملېږي.'),
                  value: yes(community['join_approval']),
                  onChanged: (enabled) async {
                    try {
                      await widget.api.setCommunityJoinApproval(widget.communityId, enabled);
                      await load();
                      updateSheet(() {});
                    } catch (e) {
                      if (mounted) showAppSnackBar(context, '$e');
                    }
                  },
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.rule_outlined),
                title: const Text('د انجمن اصول بدلول'),
                onTap: () { Navigator.pop(sheetContext); _editRules(); },
              ),
              const Divider(),
              Text(tr('د ګډون غوښتنې (') + requests.length.toString() + ')',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              if (requests.isEmpty) const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('اوس مهال د ګډون نوې غوښتنه نشته.'),
              ),
              ...requests.map((raw) {
                final person = obj(raw);
                return ListTile(
                  dense: true,
                  leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                  title: Text(txt(person['n'])),
                  subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(person['h']))),
                  trailing: Wrap(spacing: 0, children: [
                    IconButton(tooltip: tr('منل'), onPressed: () => review(person, 'approve'),
                      icon: const Icon(Icons.check_circle_outline, color: Colors.green)),
                    IconButton(tooltip: tr('ردول'), onPressed: () => review(person, 'reject'),
                      icon: const Icon(Icons.cancel_outlined, color: Colors.red)),
                  ]),
                );
              }),
              const Divider(),
              Text(tr('منع شوي غړي (') + bannedMembers.length.toString() + ')',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              if (bannedMembers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('منع شوی غړی نشته.'),
                ),
              ...bannedMembers.map((raw) {
                final person = obj(raw);
                return ListTile(
                  dense: true,
                  leading: const CircleAvatar(child: Icon(Icons.person_off_outlined)),
                  title: Text(txt(person['n'])),
                  subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(person['h']) +
                    (txt(person['reason']).isEmpty ? '' : ' · ' + txt(person['reason'])))),
                  trailing: TextButton(
                    onPressed: () async {
                      try {
                        await widget.api.unbanCommunityMember(widget.communityId, txt(person['id']));
                        await refresh();
                      } catch (e) {
                        if (mounted) showAppSnackBar(context, '$e');
                      }
                    },
                    child: const Text('بندیز لرې کول'),
                  ),
                );
              }),
              const Divider(),
              Text(tr('غړي (') + members.length.toString() + ')',
                style: const TextStyle(fontWeight: FontWeight.bold)),
              ...members.map((raw) {
                final person = obj(raw);
                final id = txt(person['id']);
                final role = txt(person['role']);
                final canChange = id != txt(widget.me?['id']) && role != 'owner' &&
                    (_isOwner || role != 'moderator');
                return ListTile(
                  dense: true,
                  leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                  title: Text(txt(person['n'])),
                  subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(person['h']) + ' · ' + role)),
                  trailing: canChange ? PopupMenuButton<String>(
                    tooltip: tr('د غړي اداره'),
                    onSelected: (action) => memberAction(person, action),
                    itemBuilder: (_) => [
                      if (_isOwner && role != 'moderator')
                        const PopupMenuItem(value: 'moderator', child: Text('مدیر ټاکل')),
                      if (_isOwner && role == 'moderator')
                        const PopupMenuItem(value: 'member', child: Text('عادي غړی کول')),
                      const PopupMenuItem(value: 'ban', child: Text('غړی منع کول')),
                    ],
                  ) : Text(role, style: Theme.of(context).textTheme.bodySmall),
                );
              }),
            ]),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(txt(community['name'], tr('انجمن'))),
      actions: [
        if (_isManager)
          IconButton(tooltip: tr('د انجمن مدیریت'), onPressed: _manageCommunity,
            icon: const Icon(Icons.admin_panel_settings_outlined)),
      ],
    ),
    body: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
      : error != null ? _ErrorPanel(message: error!, retry: load)
      : Column(children: [
        if (txt(community['banner']).isNotEmpty)
          DiskCachedImage(txt(community['banner']), width: double.infinity, height: 140, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (txt(community['avatar']).isNotEmpty)
              CircleAvatar(radius: 27, backgroundImage: diskCachedImageProvider(txt(community['avatar']))),
            Text(txt(community['description']), style: const TextStyle(height: 1.6)),
            if (txt(community['rules']).isNotEmpty) Text(tr('د انجمن اصول') + ': ' + txt(community['rules'])),
            Row(children: [
              Text(shortCount(community['member_count']) + ' ' + tr('غړي')),
              const Spacer(),
              OutlinedButton(
                onPressed: joinLeave,
                child: Text(yes(community['joined'])
                    ? tr('انجمن پرېښودل')
                    : yes(community['join_requested'])
                        ? tr('غوښتنه د تایید په تمه ده')
                        : tr('ګډون کول')),
              ),
            ]),
            if (yes(community['joined'])) Row(children: [
              Expanded(child: TextField(controller: text, minLines: 1, maxLines: 3,
                decoration: InputDecoration(hintText: tr('په انجمن کې پوسټ ولیکئ')))),
              IconButton(onPressed: sending ? null : publish, icon: const Icon(Icons.send, color: brand)),
            ]),
          ]),
        ),
        const Divider(height: 1),
        Expanded(child: posts.isEmpty ? _EmptyPanel(tr('په دې انجمن کې لا پوسټ نشته.'))
          : RefreshIndicator(
            onRefresh: load,
            child: ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: posts.length,
              itemBuilder: (context, i) {
                final post = obj(posts[i]); final user = obj(post['user']);
                final isMine = txt(user['id']) == txt(widget.me?['id']);
                return Card(child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Directionality(textDirection: TextDirection.ltr, child: Text(txt(user['n']) + '  @' + txt(user['h']),
                        style: const TextStyle(fontWeight: FontWeight.bold)))),
                      if (_isManager || isMine)
                        PopupMenuButton<String>(
                          onSelected: (action) async {
                            try {
                              if (action == 'pin' || action == 'unpin') {
                                await widget.api.pinCommunityPost(widget.communityId,
                                  txt(post['id']), action == 'pin');
                              } else if (action == 'delete') {
                                await widget.api.deleteCommunityPost(widget.communityId, txt(post['id']));
                              }
                              await load();
                            } catch (e) {
                              if (mounted) showAppSnackBar(context, '$e');
                            }
                          },
                          itemBuilder: (_) => [
                            if (_isManager)
                              PopupMenuItem(value: yes(post['community_pinned']) ? 'unpin' : 'pin',
                                child: Text(yes(post['community_pinned']) ? 'سنجاق لرې کول' : 'پوسټ سنجاقول')),
                            if (_isManager || isMine)
                              const PopupMenuItem(value: 'delete', child: Text('پوسټ حذف کول')),
                          ],
                        ),
                    ]),
                    if (yes(post['community_pinned']))
                      const Padding(padding: EdgeInsets.only(top: 5),
                        child: Text('سنجاق شوی پوسټ', style: TextStyle(color: brand, fontSize: 12))),
                    const SizedBox(height: 7), Text(txt(post['text']), style: const TextStyle(height: 1.7)),
                  ]),
                ));
              },
            ),
          ),
        ),
      ]),
  );
  @override
  void dispose() { text.dispose(); super.dispose(); }
}

Route<T> _spacePageRoute<T>(Widget page) => PageRouteBuilder<T>(
  opaque: false,
  barrierColor: null,
  pageBuilder: (_, __, ___) => page,
  transitionsBuilder: (_, animation, __, child) =>
      FadeTransition(opacity: animation, child: child),
);

class LiveSessionPage extends StatefulWidget {
  const LiveSessionPage({super.key, required this.api, required this.sessionId, required this.me, this.isHost = false});
  final RasanayApi api;
  final String sessionId;
  final Map<String, dynamic> me;
  final bool isHost;
  @override
  State<LiveSessionPage> createState() => _LiveSessionPageState();
}
class _LiveSessionPageState extends State<LiveSessionPage> {
  Map<String, dynamic> session = {};
  bool loading = true, busy = false, micEnabled = false, cameraEnabled = false;
  bool mediaBusy = false;
  bool _micBusy = false;
  bool _cameraBusy = false;
  bool _allowSpacePop = false;
  bool _sessionCloseHandled = false;
  bool? _connectedCanPublish;
  bool _spaceCollapsed = false;
  String? _lastSpaceReaction;
  final Map<String, String> _spaceReactions = <String, String>{};
  int _spaceReactionCount = 0;
  Timer? _spacePoll;
  bool _spacePollBusy = false;
  lk.Room? room;
  String? connectingToken;
  String? mediaMessage;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final value = await widget.api.liveSessionDetail(widget.sessionId);
      if (!mounted) return;
      setState(() { session = value; loading = false; error = null; });
      if (txt(value['status']) != 'ended') {
        final interval = txt(value['type']) == 'audio'
            ? const Duration(seconds: 5)
            : const Duration(seconds: 12);
        if (_spacePoll == null) {
          _spacePoll = Timer.periodic(interval, (_) {
            if (!mounted || loading || busy || _spacePollBusy) return;
            _spacePollBusy = true;
            unawaited(() async {
              try { await load(); } finally { _spacePollBusy = false; }
            }());
          });
        }
      }
      if (txt(value['status']) == 'ended') {
        _spacePoll?.cancel();
        await _disconnectLiveKit();
        return;
      }
      final host = widget.isHost || numOf(value['host_user_id']) == numOf(widget.me['id']);
      final currentRole = txt(value['my_space_role'], 'listener');
      final canPublish = host || currentRole == 'cohost' || currentRole == 'speaker';
      if (room != null && _connectedCanPublish != canPublish) {
        await _disconnectLiveKit();
      }
      if (yes(value['joined']) && yes(value['livekit_configured']) && txt(value['token']).isNotEmpty) {
        unawaited(_connectLiveKit(value, canPublish, txt(value['type']) == 'video'));
      } else if (!yes(value['livekit_configured'])) {
        setState(() => mediaMessage = txt(value['livekit_message']));
      }
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }

  Future<void> _connectLiveKit(Map<String, dynamic> credentials, bool canPublish, bool video) async {
    final token = txt(credentials['token']);
    if (room != null || mediaBusy || token.isEmpty || connectingToken == token) return;
    connectingToken = token;
    if (mounted) setState(() { mediaBusy = true; mediaMessage = null; });
    lk.Room? nextRoom;
    final isHost = widget.isHost ||
        numOf(session['host_user_id']) == numOf(widget.me['id']);
    try {
      // Speakers and co-hosts receive publish rights, but their mic/camera stay
      // off until they explicitly turn them on from the room controls.
      if (isHost) {
        if (!await AppPermissionService.request(context, Permission.microphone)) {
          throw const ApiException('د ژوندۍ ناستې لپاره د مایکروفون اجازه اړینه ده.');
        }
        if (video && !await AppPermissionService.request(context, Permission.camera)) {
          throw const ApiException('د ژوندۍ ویډیو لپاره د کمرې اجازه اړینه ده.');
        }
      }
      nextRoom = lk.Room(
        roomOptions: const lk.RoomOptions(adaptiveStream: true, dynacast: true),
      );
      nextRoom.addListener(_roomChanged);
      await nextRoom.connect(txt(credentials['livekit_url']), token);
      if (isHost) {
        final localParticipant = nextRoom.localParticipant;
        if (localParticipant == null) {
          throw const ApiException('له LiveKit خونې سره ونښلېد؛ بیا هڅه وکړئ.');
        }
        await localParticipant.setMicrophoneEnabled(true);
        if (video) await localParticipant.setCameraEnabled(true);
        await widget.api.setLiveSessionMic(widget.sessionId, true);
      }
      if (!mounted) {
        nextRoom.removeListener(_roomChanged);
        await nextRoom.disconnect();
        return;
      }
      setState(() {
        room = nextRoom;
        _connectedCanPublish = canPublish;
        micEnabled = canPublish;
        cameraEnabled = canPublish && video;
        mediaBusy = false;
        mediaMessage = null;
      });
    } catch (e) {
      nextRoom?.removeListener(_roomChanged);
      try { await nextRoom?.disconnect(); } catch (_) {}
      if (mounted) setState(() { mediaBusy = false; mediaMessage = '$e'; });
      connectingToken = null;
    }
  }

  void _roomChanged() { if (mounted) setState(() {}); }

  Future<void> _toggleMicrophone() async {
    final current = room;
    if (current == null || _micBusy || mediaBusy) return;
    final localParticipant = current.localParticipant;
    if (localParticipant == null) return;
    final next = !micEnabled;
    setState(() => _micBusy = true);
    try {
      if (next) {
        if (!await AppPermissionService.request(context, Permission.microphone)) {
          throw const ApiException('د خبرو خونه لپاره د مایکروفون اجازه اړینه ده.');
        }
      }
      if (!mounted) return;
      setState(() => micEnabled = next);
      await localParticipant.setMicrophoneEnabled(next);
      await widget.api.setLiveSessionMic(widget.sessionId, next);
    } catch (e) {
      try { await localParticipant.setMicrophoneEnabled(!next); } catch (_) {}
      if (mounted) {
        setState(() => micEnabled = !next);
        showAppSnackBar(context, '$e');
      }
    } finally {
      if (mounted) setState(() => _micBusy = false);
    }
  }

  Future<void> _toggleCamera() async {
    final current = room;
    if (current == null || _cameraBusy || mediaBusy) return;
    final localParticipant = current.localParticipant;
    if (localParticipant == null) return;
    final next = !cameraEnabled;
    setState(() => _cameraBusy = true);
    try {
      if (next && !await AppPermissionService.request(context, Permission.camera)) {
        throw const ApiException('د ژوندۍ ویډیو لپاره د کمرې اجازه اړینه ده.');
      }
      if (!mounted) return;
      await localParticipant.setCameraEnabled(next);
      if (mounted) setState(() => cameraEnabled = next);
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => _cameraBusy = false);
    }
  }

  Future<void> _disconnectLiveKit() async {
    final current = room;
    room = null;
    final wasMicEnabled = micEnabled;
    if (current != null) {
      current.removeListener(_roomChanged);
      try { await current.disconnect(); } catch (_) {}
    }
    _connectedCanPublish = null;
    if (wasMicEnabled) {
      try { await widget.api.setLiveSessionMic(widget.sessionId, false); } catch (_) {}
    }
    if (mounted) setState(() { micEnabled = false; cameraEnabled = false; });
  }

  Widget _remoteVideo() {
    final current = room;
    if (current != null) {
      final localParticipant = current.localParticipant;
      if (localParticipant != null) {
        for (final publication in localParticipant.videoTrackPublications) {
          final track = publication.track;
          if (!publication.muted && track != null) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: lk.VideoTrackRenderer(track),
            );
          }
        }
      }
      for (final participant in current.remoteParticipants.values) {
        for (final publication in participant.videoTrackPublications) {
          final track = publication.track;
          if (publication.subscribed && !publication.muted && track != null) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: lk.VideoTrackRenderer(track),
            );
          }
        }
      }
    }
    return Container(
      height: 220,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(Icons.videocam_outlined, size: 52),
    );
  }

  Map<String, dynamic>? get _mySpaceMember {
    for (final raw in RasanayApi.list(session['members'])) {
      final member = obj(raw);
      if (yes(member['is_me']) || txt(member['id']) == txt(widget.me['id'])) {
        return member;
      }
    }
    return null;
  }

  Future<void> _requestSpaceMic() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('د مایک غوښتنه'),
        content: const Text('ایا غواړئ کوربه ته د وینا اجازه غوښتنه ولېږئ؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('لغوه')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('غوښتنه لېږل')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.api.requestLiveSessionMic(widget.sessionId);
      if (!mounted) return;
      showAppSnackBar(context, 'د مایک غوښتنه کوربه ته ولېږل شوه.');
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _setSpaceRole(Map<String, dynamic> member, String role) async {
    try {
      await widget.api.setLiveSessionRole(
        widget.sessionId,
        txt(member['id']),
        role,
      );
      if (!mounted) return;
      showAppSnackBar(
        context,
        role == 'speaker'
            ? 'ګډونوال ویناوال شو؛ اوس مایک خلاصولای شي.'
            : role == 'cohost'
                ? 'ګډونوال همکار وټاکل شو.'
                : 'د وینا اجازه بېرته واخیستل شوه.',
      );
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _shareSpace() async {
    try {
      await Share.share('د نوا خبرې خونه: ${txt(session['title'])}');
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> _showSpaceParticipants() async {
    final searchController = TextEditingController();
    var filter = 'all';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF100E18),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) {
          final allMembers = RasanayApi.list(session['members']).map(obj).toList();
          final query = searchController.text.trim().toLowerCase();
          final visible = allMembers.where((member) {
            final role = txt(member['space_role'], 'listener');
            final matchesRole = filter == 'all' ||
                (filter == 'host' && role == 'host') ||
                (filter == 'speaker' && ['speaker','cohost'].contains(role)) ||
                (filter == 'listener' && role == 'listener');
            final matchesSearch = query.isEmpty ||
                txt(member['n']).toLowerCase().contains(query) ||
                txt(member['h']).toLowerCase().contains(query);
            return matchesRole && matchesSearch;
          }).toList();
          final canManage = numOf(session['host_user_id']) == numOf(widget.me['id']) ||
              txt(session['my_space_role']) == 'cohost';
          return SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .86,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(children: [
                Container(width: 38, height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8))),
                const SizedBox(height: 15),
                Row(children: [
                  Expanded(child: Text(tr('مېلمانه / ګډونوال (') + allMembers.length.toString() + ')',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800))),
                  IconButton(onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close, color: Colors.white70)),
                ]),
                const SizedBox(height: 10),
                TextField(
                  controller: searchController,
                  onChanged: (_) => updateSheet(() {}),
                  decoration: InputDecoration(
                    hintText: tr('ګډونوال ولټوئ'),
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: const Color(0xFF1D1927),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    ('all','ټول'),
                    ('host','کوربانه'),
                    ('speaker','ویناوال'),
                    ('listener','اورېدونکي'),
                  ].map((choice) => Padding(
                    padding: const EdgeInsetsDirectional.only(end: 7),
                    child: ChoiceChip(
                      label: Text(choice.$2),
                      selected: filter == choice.$1,
                      onSelected: (_) => updateSheet(() => filter = choice.$1),
                    ),
                  )).toList()),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: visible.isEmpty
                      ? const Center(child: Text('ګډونوال ونه موندل شول.', style: TextStyle(color: Colors.white60)))
                      : SingleChildScrollView(
                          child: Column(
                            children: [
                              SpaceParticipantsGrid(api: widget.api, participants: visible),
                              if (canManage) ...visible.where((member) =>
                                  txt(member['id']) != txt(widget.me['id']) &&
                                  txt(member['id']) != txt(session['host_user_id'])).map((member) {
                                final role = txt(member['space_role'], 'listener');
                                final muted = yes(member['mic_muted']);
                                return Card(
                                  color: const Color(0xFF1D1927),
                                  child: ListTile(
                                    title: Text(txt(member['n']),
                                      style: const TextStyle(color: Colors.white)),
                                    subtitle: Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(member['h']) + ' · ' + role,
                                      style: const TextStyle(color: Colors.white60))),
                                    trailing: PopupMenuButton<String>(
                                      iconColor: Colors.white,
                                      tooltip: tr('د ګډونوال اداره'),
                                      onSelected: (action) async {
                                        try {
                                          await widget.api.moderateSpaceMember(
                                            widget.sessionId, txt(member['id']), action);
                                          await load();
                                          updateSheet(() {});
                                        } catch (e) {
                                          if (mounted) showAppSnackBar(context, '$e');
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        if (role != 'speaker')
                                          const PopupMenuItem(value: 'speaker', child: Text('ویناوال ټاکل')),
                                        if (role != 'listener')
                                          const PopupMenuItem(value: 'listener', child: Text('اورېدونکی کول')),
                                        if (numOf(session['host_user_id']) == numOf(widget.me['id']) && role != 'cohost')
                                          const PopupMenuItem(value: 'cohost', child: Text('شریک کوربه ټاکل')),
                                        PopupMenuItem(value: muted ? 'unmute' : 'mute',
                                          child: Text(muted ? 'د مایک بندیز لرې کول' : 'مایک بندول')),
                                        const PopupMenuItem(value: 'remove',
                                          child: Text('له خونې ایستل')),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                ),
              ]),
            ),
          );
        },
      ),
    );
    searchController.dispose();
  }

  Future<void> _showSpaceReactions() async {
    const reactions = ['❤️', '😂', '👏', '🔥', '🎉', '👍', '💯', '😮'];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF100E18),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: reactions.map((reaction) => InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: () async {
                Navigator.pop(sheetContext);
                try {
                  await widget.api.spaceReaction(widget.sessionId, reaction);
                  if (mounted) setState(() {
                    _lastSpaceReaction = reaction;
                    _spaceReactionCount++;
                    _spaceReactions[txt(widget.me['id'])] = reaction;
                  });
                  await load();
                } catch (e) {
                  if (mounted) showAppSnackBar(context, '$e');
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Text(reaction, style: const TextStyle(fontSize: 30)),
              ),
            )).toList(),
          ),
        ),
      ),
    );
  }

  Widget _spaceRoomBody(bool host, bool joined, bool canSpeak) {
    final members = RasanayApi.list(session['members']);
    final participantCards = members.map((raw) {
      final member = obj(raw);
      if (yes(member['is_me'])) {
        return <String, dynamic>{
          ...member,
          'speaking': micEnabled,
          'reaction': _spaceReactions[txt(member['id'])],
        };
      }
      if (_spaceReactions.containsKey(txt(member['id']))) {
        return <String, dynamic>{...member, 'reaction': _spaceReactions[txt(member['id'])]};
      }
      return member;
    }).toList();
    final requested = yes(_mySpaceMember?['mic_requested']);
    final title = txt(session['title'], 'د خبرو خونه');
    final recentReactions = RasanayApi.list(session['reactions']);
    final closeButton = TextButton(
      onPressed: busy ? null : () => runAction(host ? 'end' : 'leave'),
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFFDA3548),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      ),
      child: Text(host ? 'بندول' : 'وتل', style: const TextStyle(fontWeight: FontWeight.w800)),
    );

    if (_spaceCollapsed) {
      return SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Material(
              color: const Color(0xFF241A40),
              elevation: 8,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 7, 7),
                child: Row(children: [
                  const Icon(Icons.graphic_eq, color: Color(0xFFB99AFF)),
                  const SizedBox(width: 9),
                  Expanded(child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      Text(tr('ژوندۍ • ') + shortCount(session['member_count']) + ' ' + tr('اورېدونکي'),
                        style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  )),
                  IconButton(
                    tooltip: tr('خبرو خونه بېرته پرانیستل'),
                    onPressed: () => setState(() => _spaceCollapsed = false),
                    icon: const Icon(Icons.keyboard_arrow_up, color: Colors.white),
                  ),
                  IconButton(
                    tooltip: tr(host ? 'بندول' : 'وتل'),
                    onPressed: busy ? null : () => runAction(host ? 'end' : 'leave'),
                    icon: const Icon(Icons.close_rounded, color: Color(0xFFFF6B76)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(child: Column(children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 10, 8),
        child: Row(children: [
          IconButton(
            tooltip: tr('کوچنی کول'),
            onPressed: () => setState(() => _spaceCollapsed = true),
            icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 30),
          ),
          Expanded(child: Text('ژوندۍ خبرې',
            style: TextStyle(color: Colors.white.withOpacity(.78), fontWeight: FontWeight.w700))),
          IconButton(tooltip: tr('شریکول'), onPressed: _shareSpace,
            icon: const Icon(Icons.ios_share_rounded, color: Colors.white)),
          PopupMenuButton<String>(
            color: const Color(0xFF211D2C),
            iconColor: Colors.white,
            onSelected: (value) {
              if (value == 'participants') _showSpaceParticipants();
              if (value == 'reactions') _showSpaceReactions();
              if (value == 'share') _shareSpace();
              if (value == 'settings') {
                showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  backgroundColor: const Color(0xFF100E18),
                  builder: (sheetContext) => SafeArea(child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('د خبرو خونه تنظیمات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                      ListTile(
                        textColor: Colors.white,
                        iconColor: Colors.white70,
                        leading: const Icon(Icons.mic_none),
                        title: const Text('د مایک تنظیمات'),
                        onTap: () { Navigator.pop(sheetContext); _showSpaceParticipants(); },
                      ),
                    ]),
                  )),
                );
              }
              if (value == 'rules') {
                showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  backgroundColor: const Color(0xFF100E18),
                  builder: (_) => const SafeArea(child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('له نورو ګډونوالو سره په درناوي خبرې وکړئ؛ له کرکې، سپکاوي او ځورونې ډډه وکړئ.',
                      style: TextStyle(color: Colors.white, height: 1.6)),
                  )),
                );
              }
              if (value == 'report') {
                showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('د خبرو خونه راپور'),
                    content: const Text('د دې خبرو خونه په اړه راپور لېږل غواړئ؟'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('لغوه')),
                      FilledButton(onPressed: () {
                        Navigator.pop(dialogContext);
                        showAppSnackBar(context, 'د راپور لپاره د مرستې له برخې کار واخلئ.');
                      }, child: const Text('سمه ده')),
                    ],
                  ),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'settings', child: Text('تنظیمات')),
              PopupMenuItem(value: 'rules', child: Text('اصول')),
              PopupMenuItem(value: 'report', child: Text('د خبرو خونه راپور')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'participants', child: Text('ګډونوال')),
              PopupMenuItem(value: 'reactions', child: Text('غبرګونونه')),
              PopupMenuItem(value: 'share', child: Text('شریکول')),
            ],
          ),
          closeButton,
        ]),
      ),
      Expanded(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${shortCount(session['member_count'])} اورېدونکي',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withOpacity(.68), fontSize: 13)),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 24, height: 1.3, fontWeight: FontWeight.w900)),
          if (recentReactions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 5),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: recentReactions.take(12).map((raw) {
                  final reaction = obj(raw);
                  return Chip(
                    label: Text(txt(reaction['emoji']) + ' ' + txt(reaction['name'])),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 9),
          Directionality(textDirection: TextDirection.ltr, child: Text('@${txt(session['host_handle'])}', textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withOpacity(.55), fontSize: 12))),
          const SizedBox(height: 26),
          SpaceParticipantsGrid(
            api: widget.api,
            participants: participantCards,
            onRoleSelected: host
                ? (member, role) => unawaited(_setSpaceRole(member, role))
                : null,
          ),
          if (mediaBusy) const Padding(
            padding: EdgeInsets.all(12), child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)),
          ),
          if (mediaMessage != null && mediaMessage!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(mediaMessage!, textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFF9B9B))),
            ),
          if (_lastSpaceReaction != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Center(child: Text(_lastSpaceReaction!, style: const TextStyle(fontSize: 38))),
            ),
          if (_spaceReactionCount > 0)
            Center(child: Text(shortCount(_spaceReactionCount) + ' ' + tr('غبرګونونه'),
              style: const TextStyle(color: Colors.white60, fontSize: 11))),
        ]),
      )),
      Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
        decoration: const BoxDecoration(
          color: Color(0xFF12101A),
          border: Border(top: BorderSide(color: Color(0xFF282431))),
        ),
        child: Row(children: [
          if (!joined)
            Expanded(child: FilledButton(
              onPressed: busy ? null : () => runAction('join'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF7856FF),
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
              child: const Text('اورېدل پیل کړئ', style: TextStyle(fontWeight: FontWeight.w800)),
            ))
          else if (canSpeak)
            Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
              IconButton.filled(
                onPressed: room == null || mediaBusy || _micBusy ? null : _toggleMicrophone,
                style: IconButton.styleFrom(
                  backgroundColor: micEnabled ? const Color(0xFF7856FF) : const Color(0xFF393443),
                  foregroundColor: Colors.white,
                  fixedSize: const Size(58, 58),
                ),
                icon: Icon(micEnabled ? Icons.mic : Icons.mic_off, size: 26),
              ),
              const SizedBox(height: 3),
              Text(
                _micBusy ? 'مایک بدلېږي...' : (micEnabled ? 'مایک بندول' : 'مایک پرانیستل'),
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ]))
          else
            Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
              FilledButton.icon(
                onPressed: requested || busy ? null : _requestSpaceMic,
                style: FilledButton.styleFrom(
                  backgroundColor: requested ? const Color(0xFF218A59) : const Color(0xFF7856FF),
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                icon: Icon(requested ? Icons.check_circle : Icons.mic_none),
                label: Text(requested ? 'غوښتنه ولېږل شوه' : 'مایک وغواړئ'),
              ),
              const SizedBox(height: 2),
              const Text('اورېدونکی', style: TextStyle(color: Colors.white54, fontSize: 10)),
            ])),
          const SizedBox(width: 8),
          _SpaceBottomAction(icon: Icons.groups_2_outlined, label: 'ګډونوال', onTap: _showSpaceParticipants),
          const SizedBox(width: 7),
          _SpaceBottomAction(icon: Icons.add_reaction_outlined, label: 'غبرګون', onTap: _showSpaceReactions),
        ]),
      ),
    ]));
  }

  Future<void> runAction(String action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (action == 'end') {
        await widget.api.endLiveSession(widget.sessionId);
        _sessionCloseHandled = true;
        await _disconnectLiveKit();
      } else if (action == 'leave') {
        await widget.api.leaveLiveSession(widget.sessionId);
        _sessionCloseHandled = true;
        await _disconnectLiveKit();
      } else {
        await widget.api.joinLiveSession(widget.sessionId);
      }
      if (!mounted) return;
      if (action == 'end' || action == 'leave') {
        _spacePoll?.cancel();
        setState(() => _allowSpacePop = true);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) Navigator.of(context).pop();
        return;
      }
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final audio = txt(session['type']) == 'audio';
    final host = widget.isHost || numOf(session['host_user_id']) == numOf(widget.me['id']);
    final joined = yes(session['joined']);
    final role = txt(session['my_space_role'], 'listener');
    final canSpeak = host || role == 'cohost' || role == 'speaker';
    final micRequested = yes(_mySpaceMember?['mic_requested']);
    final canPopSpace = !audio || !joined || txt(session['status']) == 'ended' || _allowSpacePop;
    if (audio && joined && _spaceCollapsed && txt(session['status']) != 'ended') {
      return PopScope<void>(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && !busy) unawaited(runAction(host ? 'end' : 'leave'));
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 12,
              right: 12,
              bottom: MediaQuery.paddingOf(context).bottom + 76,
              child: Material(
                color: const Color(0xFF241A40),
                elevation: 8,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 7, 7),
                  child: Row(children: [
                    const Icon(Icons.graphic_eq, color: Color(0xFFB99AFF)),
                    const SizedBox(width: 9),
                    Expanded(child: InkWell(
                      onTap: () => setState(() => _spaceCollapsed = false),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(txt(session['title'], 'د خبرو خونه'),
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                          Text(tr('ژوندۍ • ') + shortCount(session['member_count']) + ' ' + tr('اورېدونکي'),
                            style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    )),
                    IconButton(
                      tooltip: tr('بېرته خونې ته'),
                      onPressed: () => setState(() => _spaceCollapsed = false),
                      icon: const Icon(Icons.keyboard_arrow_up, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: tr(host ? 'بندول' : 'وتل'),
                      onPressed: busy ? null : () => runAction(host ? 'end' : 'leave'),
                      icon: const Icon(Icons.close_rounded, color: Color(0xFFFF6B76)),
                    ),
                  ]),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return PopScope<void>(
      canPop: canPopSpace,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || canPopSpace || busy) return;
        unawaited(runAction(host ? 'end' : 'leave'));
      },
      child: Scaffold(
      backgroundColor: audio ? const Color(0xFF0B0911) : null,
      appBar: audio ? null : AppBar(title: Text(tr('ژوندۍ خپرونه'))),
      body: loading ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
        : error != null ? _ErrorPanel(message: error!, retry: load)
        : audio ? _spaceRoomBody(host, joined, canSpeak)
        : ListView(padding: const EdgeInsets.all(18), children: [
          const SizedBox(height: 18),
          Icon(audio ? Icons.graphic_eq : Icons.videocam_outlined, size: 60, color: brand),
          const SizedBox(height: 12),
          Text(txt(session['title']), textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Directionality(textDirection: TextDirection.ltr, child: Text('@' + txt(session['host_handle']), textAlign: TextAlign.center)),
          Text(shortCount(session['member_count']) + ' ' + tr('ګډونوال'), textAlign: TextAlign.center),
          const SizedBox(height: 18),
          if (!audio) _remoteVideo(),
          if (mediaBusy) const Center(child: Padding(
            padding: EdgeInsets.all(12), child: LinearProgressIndicator(minHeight: 2),
          )),
          if (mediaMessage != null && mediaMessage!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(mediaMessage!, textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (room != null && canSpeak) ...[
            Wrap(alignment: WrapAlignment.center, spacing: 10, children: [
              FilledButton.tonalIcon(
                onPressed: _micBusy ? null : _toggleMicrophone,
                icon: Icon(micEnabled ? Icons.mic : Icons.mic_off),
                label: Text(micEnabled ? tr('مایکروفون بندول') : tr('مایکروفون پرانیستل')),
              ),
              if (!audio) FilledButton.tonalIcon(
                onPressed: _cameraBusy ? null : _toggleCamera,
                icon: Icon(cameraEnabled ? Icons.videocam_outlined : Icons.videocam_off),
                label: Text(cameraEnabled ? tr('کمره بندول') : tr('کمره پرانیستل')),
              ),
            ]),
          ],
          if (joined && !canSpeak)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton.icon(
                onPressed: micRequested ? null : _requestSpaceMic,
                icon: Icon(micRequested ? Icons.check_circle_outline : Icons.mic_none),
                label: Text(micRequested ? 'د مایک غوښتنه لېږل شوې' : 'د وینا لپاره مایک وغواړئ'),
              ),
            ),
          if (joined)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: _showSpaceParticipants,
                icon: const Icon(Icons.groups_2_outlined),
                label: const Text('ګډونوال او رولونه'),
              ),
            ),
          const SizedBox(height: 18),
          if (txt(session['status']) == 'ended')
            _EmptyPanel(tr('دا ژوندۍ ناسته پای ته رسېدلې ده.'))
          else if (host)
            FilledButton.icon(onPressed: busy ? null : () => runAction('end'),
              icon: const Icon(Icons.stop_circle), label: Text(tr('خپرونه ختمول')))
          else if (joined)
            OutlinedButton.icon(onPressed: busy ? null : () => runAction('leave'),
              icon: const Icon(Icons.logout_outlined), label: Text(tr('ناسته پرېښودل')))
          else FilledButton.icon(onPressed: busy ? null : () => runAction('join'),
            icon: const Icon(Icons.login), label: Text(tr('ګډون کول'))),
          OutlinedButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: Text(tr('تازه کول'))),
        ]),
      ),
    );
  }

  @override
  void dispose() {
    _spacePoll?.cancel();
    final current = room;
    final isHost = widget.isHost ||
        numOf(session['host_user_id']) == numOf(widget.me['id']);
    final isLive = txt(session['status'], 'live') != 'ended';
    final sessionId = widget.sessionId;
    if (current != null) {
      current.removeListener(_roomChanged);
      unawaited(() async {
        try { await current.disconnect(); } catch (_) {}
      }());
    }
    if (isLive && isHost && !_sessionCloseHandled) {
      unawaited(() async {
        try { await widget.api.endLiveSession(sessionId); } catch (_) {}
      }());
    } else if (isLive && yes(session['joined']) && !_sessionCloseHandled) {
      unawaited(() async {
        try { await widget.api.leaveLiveSession(sessionId); } catch (_) {}
      }());
    }
    super.dispose();
  }
}



class CreateSpacePage extends StatefulWidget {
  const CreateSpacePage({super.key, required this.api, required this.user});
  final RasanayApi api;
  final Map<String, dynamic> user;
  @override
  State<CreateSpacePage> createState() => _CreateSpacePageState();
}

class _CreateSpacePageState extends State<CreateSpacePage> {
  final topic = TextEditingController();
  bool busy = false;
  String? error;

  Future<void> start() async {
    final value = topic.text.trim();
    if (value.isEmpty) {
      setState(() => error = 'د خبرو خونې موضوع ولیکئ.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      final created = await widget.api.startLiveSession(
        type: 'audio',
        title: value.length > 120 ? value.substring(0, 120) : value,
      );
      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) setState(() { error = '$e'; busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0B0911),
    body: SafeArea(child: Column(children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 14, 12),
        child: Row(children: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            child: const Text('لغوه'),
          ),
          const Spacer(),
          const Text('د خبرو خونې جوړول',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
          const Spacer(),
          const SizedBox(width: 48),
        ]),
      ),
      const Divider(height: 1, color: Color(0xFF282431)),
      Expanded(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('په کوم اړه خبرې کول غواړئ؟',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22)),
          const SizedBox(height: 18),
          TextField(
            controller: topic,
            minLines: 3,
            maxLines: 5,
            maxLength: 120,
            style: const TextStyle(color: Colors.white, fontSize: 19),
            decoration: InputDecoration(
              hintText: tr('د خبرو خونه موضوع ولیکئ...'),
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: const Color(0xFF17141F),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Color(0xFF342E41))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Color(0xFF7856FF), width: 1.5)),
            ),
          ),
          if (error != null)
            Padding(padding: const EdgeInsets.only(top: 10),
              child: Text(error!, style: const TextStyle(color: Color(0xFFFF9292)))),
        ]),
      )),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: SizedBox(
          width: double.infinity, height: 54,
          child: FilledButton(
            onPressed: busy ? null : start,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF7856FF),
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            child: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('همدا اوس پیل کړئ', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ),
        ),
      ),
    ])),
  );

  @override
  void dispose() { topic.dispose(); super.dispose(); }
}

Future<Map<String, dynamic>?> showSpacePreJoin(
  BuildContext context, {
  required RasanayApi api,
  required Map<String, dynamic> session,
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF100E18),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
    ),
    builder: (_) => SpacePreJoinSheet(api: api, session: session),
  );
}

class SpacePreJoinSheet extends StatefulWidget {
  const SpacePreJoinSheet({super.key, required this.api, required this.session});
  final RasanayApi api;
  final Map<String, dynamic> session;
  @override
  State<SpacePreJoinSheet> createState() => _SpacePreJoinSheetState();
}

class _SpacePreJoinSheetState extends State<SpacePreJoinSheet> {
  Map<String, dynamic> detail = {};
  bool loading = true, anonymous = false;
  bool starting = false;
  String? error;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final value = await widget.api.liveSessionDetail(txt(widget.session['id']));
      if (mounted) setState(() { detail = value; loading = false; error = null; });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = '$e'; });
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .84,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(17, 13, 17, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 38, height: 4,
          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)))),
        const SizedBox(height: 15),
        Row(children: [
          const Icon(Icons.graphic_eq, color: Color(0xFFA78BFA)),
          const SizedBox(width: 9),
          const Expanded(child: Text('د خبرو خونه',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17))),
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white70)),
        ]),
        Text(txt(widget.session['title'], 'ژوندۍ خبرې'),
          maxLines: 2, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 7),
        Text('${txt(widget.session['host_name'], txt(widget.session['host_handle']))} • ${shortCount(detail['member_count'] ?? widget.session['member_count'])} ګډونوال',
          style: const TextStyle(color: Colors.white60, fontSize: 12)),
        const SizedBox(height: 17),
        if (loading)
          const Expanded(child: Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2)))
        else if (error != null)
          Expanded(child: Center(child: Text(error!, style: const TextStyle(color: Color(0xFFFF9292)))))
        else
          Expanded(child: SingleChildScrollView(child: SpaceParticipantsGrid(
            api: widget.api,
            participants: RasanayApi.list(detail['members']),
          ))),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          activeColor: const Color(0xFFA78BFA),
          value: anonymous,
          onChanged: loading || starting ? null : (value) => setState(() => anonymous = value),
          title: const Text('په پټه اورېدل',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          subtitle: const Text('ستاسې نوم به د خبرو خونه د ګډونوالو په لېست کې پټ وي.',
            style: TextStyle(color: Colors.white54, fontSize: 11)),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity, height: 53,
          child: FilledButton(
            onPressed: loading || starting || error != null ? null : () {
              setState(() => starting = true);
              Navigator.pop(context, {'anonymous': anonymous});
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF7856FF),
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            child: const Text('اورېدل پیل کړئ',
              style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ),
      ]),
    ),
  );
}

class SpaceParticipantsGrid extends StatelessWidget {
  const SpaceParticipantsGrid({
    super.key,
    required this.api,
    required this.participants,
    this.onRoleSelected,
  });
  final RasanayApi api;
  final List<dynamic> participants;
  final void Function(Map<String, dynamic> member, String role)? onRoleSelected;

  String _role(String value) {
    switch (value) {
      case 'host': return 'کوربه / Host';
      case 'cohost': return 'همکار';
      case 'speaker': return 'ویناوال';
      default: return 'اورېدونکی';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (participants.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(child: Text('تر اوسه ګډونوال نشته.', style: TextStyle(color: Colors.white54))),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: participants.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 7,
        mainAxisSpacing: 11,
        mainAxisExtent: 142,
      ),
      itemBuilder: (context, index) {
        final user = obj(participants[index]);
        final avatar = txt(user['avatar']);
        final name = txt(user['n'], 'ګډونوال');
        final speaking = yes(user['speaking']);
        final requested = yes(user['mic_requested']);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            CircleAvatar(
              radius: 29,
              backgroundColor: const Color(0xFF302B3D),
              backgroundImage: avatar.isEmpty ? null : diskCachedImageProvider(api.imageUrl(avatar)),
              child: avatar.isEmpty
                  ? Text(name.isEmpty ? '؟' : name.substring(0, 1),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20))
                  : null,
            ),
            PositionedDirectional(
              end: -2, bottom: -1,
              child: Container(
                width: 21, height: 21,
                decoration: BoxDecoration(
                  color: speaking ? const Color(0xFF31C48D) : const Color(0xFF383342),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF100E18), width: 2),
                ),
                child: Icon(speaking ? Icons.graphic_eq : Icons.mic_off, size: 12, color: Colors.white),
              ),
            ),
            if (txt(user['reaction']).isNotEmpty)
              PositionedDirectional(
                top: -3,
                end: -4,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Color(0xFF7856FF), shape: BoxShape.circle),
                  child: Text(txt(user['reaction']), style: const TextStyle(fontSize: 11)),
                ),
              ),
          ]),
          const SizedBox(height: 5),
          VerifiedName(
            name: name,
            verified: yes(user['v']),
            verifiedTier: txt(user['verified_tier'], 'blue'),
            miniBadge: txt(user['mini_badge']),
            miniBadgeLogo: txt(user['organization_logo']),
            isSpokesperson: yes(user['is_spokesperson']),
            organizationName: txt(user['organization_name']),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 10),
          ),
          Text(
            requested ? 'غوښتنه شوې' : _role(txt(user['space_role'])),
            maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
            style: TextStyle(color: requested ? const Color(0xFFA78BFA) : Colors.white54, fontSize: 9),
          ),
          if (onRoleSelected != null && txt(user['space_role']) != 'host')
            SizedBox(
              height: 24,
              child: PopupMenuButton<String>(
                tooltip: tr('د ګډونوال رول بدلول'),
                padding: EdgeInsets.zero,
                onSelected: (role) => onRoleSelected!(user, role),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'speaker', child: Text('ویناوال ټاکل')),
                  PopupMenuItem(value: 'cohost', child: Text('همکار ټاکل')),
                  PopupMenuItem(value: 'listener', child: Text('اورېدونکی کول')),
                ],
                child: const Icon(Icons.more_horiz, size: 19, color: Colors.white54),
              ),
            ),
        ]);
      },
    );
  }
}

class _SpaceBottomAction extends StatelessWidget {
  const _SpaceBottomAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white, size: 23),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ]),
    ),
  );
}

class LiveSessionsPage extends StatefulWidget {
  const LiveSessionsPage({super.key, required this.api, required this.me});
  final RasanayApi api;
  final Map<String, dynamic> me;
  @override
  State<LiveSessionsPage> createState() => _LiveSessionsPageState();
}

class _LiveSessionsPageState extends State<LiveSessionsPage> {
  List<dynamic> sessions = [];
  bool loading = true, creating = false;
  String? error;
  final TextEditingController search = TextEditingController();
  String query = '';

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final values = await widget.api.liveSessions();
      if (mounted) setState(() {
        sessions = values;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }

  Future<void> openSession(Map<String, dynamic> session) async {
    final id = txt(session['id']);
    try {
      if (txt(session['type']) == 'audio') {
        final options = await showSpacePreJoin(context, api: widget.api, session: session);
        if (options == null || !mounted) return;
        await widget.api.joinLiveSession(id, anonymous: yes(options['anonymous']));
      } else if (!yes(session['joined'])) {
        await widget.api.joinLiveSession(id);
      }
      if (!mounted) return;
      await Navigator.push(context, _spacePageRoute<void>(
        LiveSessionPage(api: widget.api, sessionId: id, me: widget.me),
      ));
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    }
  }

  Future<void> createSpace() async {
    if (creating) return;
    setState(() => creating = true);
    try {
      final created = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(builder: (_) => CreateSpacePage(api: widget.api, user: widget.me)),
      );
      if (!mounted || created == null) return;
      await Navigator.push(context, _spacePageRoute<void>(
        LiveSessionPage(
          api: widget.api,
          sessionId: txt(created['id']),
          me: widget.me,
          isHost: true,
        ),
      ));
      await load();
    } catch (e) {
      if (mounted) showAppSnackBar(context, '$e');
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = sessions.map(obj).where((session) {
      final q = query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return txt(session['title']).toLowerCase().contains(q) ||
          txt(session['host_name']).toLowerCase().contains(q) ||
          txt(session['host_handle']).toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: _xTimelineBackground(context),
      appBar: AppBar(
        backgroundColor: _xTimelineBackground(context),
        surfaceTintColor: Colors.transparent,
        title: const Text('د خبرو خونې'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: TextField(
            controller: search,
            onChanged: (value) => setState(() => query = value),
            decoration: InputDecoration(
              hintText: tr('ژوندۍ خونې ولټوئ'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                onPressed: () { search.clear(); setState(() => query = ''); },
                icon: const Icon(Icons.close),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsetsDirectional.fromSTEB(16, 8, 16, 7),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('اوس روان دي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          ),
        ),
        Expanded(
          child: loading
              ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
              : error != null
                  ? _ErrorPanel(message: error!, retry: load)
                  : visible.isEmpty
                      ? _EmptyPanel(query.isEmpty ? 'اوس مهال ژوندۍ خونه نشته.' : 'د لټون پایله ونه موندل شوه.')
                      : RefreshIndicator(
                          onRefresh: load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                            itemCount: visible.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final session = visible[index];
                              final audio = txt(session['type']) == 'audio';
                              final hostName = txt(session['host_name'], txt(session['host_handle']));
                              final avatar = txt(session['host_avatar']);
                              return Material(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () => openSession(session),
                                  child: Ink(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFF5227B7), Color(0xFF315CA8)],
                                        begin: AlignmentDirectional.topStart,
                                        end: AlignmentDirectional.bottomEnd,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Row(children: [
                                        CircleAvatar(
                                          radius: 27,
                                          backgroundColor: Colors.white24,
                                          backgroundImage: avatar.isNotEmpty
                                              ? diskCachedImageProvider(widget.api.imageUrl(avatar))
                                              : null,
                                          child: avatar.isEmpty
                                              ? const Icon(Icons.person_outline, color: Colors.white)
                                              : null,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(20)),
                                                child: const Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                                              ),
                                              const SizedBox(width: 8),
                                              Icon(audio ? Icons.graphic_eq : Icons.videocam_outlined, size: 15, color: Colors.white70),
                                              const SizedBox(width: 4),
                                              Text('${shortCount(session['member_count'])} اورېدونکي',
                                                style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                            ]),
                                            const SizedBox(height: 6),
                                            Text(txt(session['title'], 'ژوندۍ ناسته'),
                                              maxLines: 2, overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                                            const SizedBox(height: 4),
                                            Text(hostName, maxLines: 1, overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                          ],
                                        )),
                                        PopupMenuButton<String>(
                                          iconColor: Colors.white,
                                          color: const Color(0xFF211D2C),
                                          onSelected: (value) {
                                            if (value == 'share') {
                                              Share.share('د نوا ژوندۍ خونه: ${txt(session['title'])}');
                                            } else if (value == 'refresh') {
                                              load();
                                            } else if (value == 'open') {
                                              openSession(session);
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(value: 'open', child: Text('پرانیستل')),
                                            PopupMenuItem(value: 'share', child: Text('شریکول')),
                                            PopupMenuItem(value: 'refresh', child: Text('تازه کول')),
                                          ],
                                        ),
                                      ]),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ]),
      floatingActionButton: FloatingActionButton(
        onPressed: creating ? null : createSpace,
        backgroundColor: const Color(0xFF7856FF),
        foregroundColor: Colors.white,
        tooltip: tr('د خبرو خونه جوړول'),
        child: creating
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.mic_rounded),
      ),
    );
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}


class OfflineVideosPage extends StatefulWidget {
  const OfflineVideosPage({super.key});
  @override
  State<OfflineVideosPage> createState() => _OfflineVideosPageState();
}

class _OfflineVideosPageState extends State<OfflineVideosPage> {
  List<String> files = <String>[];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('offline_videos_list') ?? <String>[];
    final existing = <String>[];
    for (final p in saved) {
      if (await File(p).exists()) existing.add(p);
    }
    if (existing.length != saved.length) {
      await prefs.setStringList('offline_videos_list', existing);
    }
    if (mounted) setState(() { files = existing; loading = false; });
  }

  Future<void> _remove(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    final next = files.where((x) => x != path).toList();
    await prefs.setStringList('offline_videos_list', next);
    if (mounted) {
      setState(() => files = next);
      showAppSnackBar(context, 'آفلاین ویډیو حذف شوه');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('آفلاین ویډیوګانې')),
      body: loading
          ? const Align(alignment: Alignment.topCenter, child: LinearProgressIndicator(minHeight: 2))
          : files.isEmpty
              ? const Center(child: Text('لا هېڅ آفلاین ویډیو نه ده خوندي شوې.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: files.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final path = files[i];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          VideoPostPlayer(filePath: path),
                          ListTile(
                            title: Text(path.split('/').last, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                              onPressed: () => unawaited(_remove(path)),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
