import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghan_rasanay_app/app_utils.dart';
import 'package:afghan_rasanay_app/api_client.dart';
import 'package:afghan_rasanay_app/main.dart' show VideoPostPlayer;

void main() {
  test('feed video players are muted by default', () {
    const player = VideoPostPlayer(
      url: 'https://res.cloudinary.com/demo/video/upload/v1/clip.mp4',
    );
    expect(player.mutedByDefault, isTrue);
  });

  tearDown(() {
    AppLanguage.set('ps');
    AppCalendar.set('gregorian');
    AppLanguage.selectedBeforeLogin = false;
  });

  test('Cloudflare rate-limit text is never shown raw in Pashto', () {
    AppLanguage.set('ps');
    expect(
      localizeErrorMessage('You are being rate-limited'),
      'غوښتنې ډېرې شوې، مهرباني وکړئ څو ثانیې وروسته بیا هڅه وکړئ.',
    );
    expect(
      localizeErrorMessage('HTTP 429 Too Many Requests'),
      'غوښتنې ډېرې شوې، مهرباني وکړئ څو ثانیې وروسته بیا هڅه وکړئ.',
    );
    expect(
      localizeErrorMessage('<html><body>You are being rate-limited</body></html>'),
      'غوښتنې ډېرې شوې، مهرباني وکړئ څو ثانیې وروسته بیا هڅه وکړئ.',
    );
  });
  test('video aspect ratios clamp extreme and invalid dimensions', () {
    expect(clampNawaVideoAspectRatio(16 / 9), closeTo(16 / 9, 0.0001));
    expect(clampNawaVideoAspectRatio(0.25), 0.5);
    expect(clampNawaVideoAspectRatio(3.5), 2.0);
    expect(clampNawaVideoAspectRatio(double.nan), closeTo(16 / 9, 0.0001));
  });

  test('Android 3-button navigation bar style uses translucent theme-aware colors', () {
    final light = nawaSystemUiOverlayStyle(Brightness.light);
    final dark = nawaSystemUiOverlayStyle(Brightness.dark);
    expect(light.systemNavigationBarColor, const Color(0xBFFFFFFF));
    expect(light.systemNavigationBarIconBrightness, Brightness.dark);
    expect(dark.systemNavigationBarColor, const Color(0xBF0B0E11));
    expect(dark.systemNavigationBarIconBrightness, Brightness.light);
    expect(light.systemNavigationBarContrastEnforced, isFalse);
    expect(dark.systemNavigationBarContrastEnforced, isFalse);
  });

  test('personalized Reels rank watched authors and topics above generic recency', () {
    final now = DateTime(2026, 3, 21, 12);
    final ranked = rankNawaReels(
      <Map<String, dynamic>>[
        {
          'id': 'recent-generic',
          'user': {'id': 'other'},
          'topic': 'news',
          'text': 'New story',
          't': now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
          'views': 50000,
          'likes': 200,
        },
        {
          'id': 'favorite-affinity',
          'user': {'id': 'fav-author'},
          'topic': 'cricket',
          'text': 'Highlights #cricket',
          't': now.subtract(const Duration(days: 5)).millisecondsSinceEpoch,
          'views': 20,
        },
      ],
      watchedEntries: [
        {
          'id': 'watched-one',
          'post': {
            'user': {'id': 'fav-author'},
            'topic': 'cricket',
            'text': 'I watch #cricket',
          },
        },
      ],
      likedEntries: [
        {
          'id': 'liked-one',
          'post': {
            'user': {'id': 'fav-author'},
            'topic': 'cricket',
            'text': 'More #cricket',
          },
        },
      ],
      now: now,
    );
    expect(ranked.first['id'], 'favorite-affinity');
  });

  test('Reels fallback ranks by recency and engagement with no history', () {
    final now = DateTime(2026, 3, 21, 12);
    final ranked = rankNawaReels(
      [
        {
          'id': 'older',
          't': now.subtract(const Duration(days: 3)).millisecondsSinceEpoch,
          'views': 2,
        },
        {
          'id': 'newer',
          't': now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
          'views': 50,
        },
      ],
      now: now,
    );
    expect(ranked.first['id'], 'newer');
  });

  test('feed video tiles cap portrait height and normalize landscape', () {
    expect(nawaFeedVideoAspectRatio(9 / 16), 0.75);
    expect(nawaFeedVideoAspectRatio(4 / 5), closeTo(0.8, 0.0001));
    expect(nawaFeedVideoAspectRatio(1), 1.0);
    expect(nawaFeedVideoAspectRatio(16 / 9), closeTo(16 / 9, 0.0001));
    expect(nawaFeedVideoAspectRatio(double.nan), closeTo(16 / 9, 0.0001));
  });

  test('video duration validation preserves source duration without a 2:20 cap', () {
    const duration = Duration(minutes: 3, seconds: 5);
    expect(nawaVideoDurationWithinLimit(duration, 600), isTrue);
    expect(nawaVideoDurationWithinLimit(duration, 180), isFalse);
    expect(nawaVideoDurationWithinLimit(Duration.zero, 600), isFalse);
  });

  test('ImageKit video playback and posters are optimized for mobile', () {
    final source = Uri.parse(
      'https://ik.imagekit.io/demo/sample-video.mp4?token=public&tr=w-1080,q-90',
    );
    final mobile = optimizedNawaVideoPlayback(source, mobileData: true);
    final wifi = optimizedNawaVideoPlayback(source);
    expect(mobile.queryParameters['token'], 'public');
    expect(mobile.queryParameters['tr'], 'w-480,q-50,vc-h264,f-mp4');
    expect(wifi.queryParameters['tr'], 'w-720,q-50,vc-h264,f-mp4');
    final poster = Uri.parse(imagekitVideoPoster(source.toString())!);
    expect(poster.path, '/demo/sample-video.mp4/ik-thumbnail.jpg');
    expect(poster.queryParameters['tr'], 'so-0,w-720');
  });

  test('profile media posters use explicit fields and fast Cloudinary JPEGs', () {
    const video =
        'https://res.cloudinary.com/demo/video/upload/v1700000000/team/clip.mp4';
    expect(
      cloudinaryPoster(video),
      'https://res.cloudinary.com/demo/video/upload/so_0,f_jpg,q_auto,w_720/v1700000000/team/clip.jpg',
    );
    expect(
      videoPosterSource({
        'poster': 'https://cdn.example.test/poster.jpg',
        'thumbnail_url': 'https://cdn.example.test/thumb.jpg',
      }),
      'https://cdn.example.test/poster.jpg',
    );
    expect(
      videoPosterSource({'thumbnail_url': 'https://cdn.example.test/thumb.jpg'}),
      'https://cdn.example.test/thumb.jpg',
    );
    expect(
      videoPosterSource({'video_poster_url': 'https://cdn.example.test/frame.jpg'}),
      'https://cdn.example.test/frame.jpg',
    );
    expect(videoPosterSource({'video': 'https://cdn.example.test/video.mp4'}), isNull);
  });

  test('Cloudinary playback normalizes transformed URLs for the native video player', () {
    const raw =
        'https://res.cloudinary.com/demo/video/upload/v1700000000/team/clip.mp4';
    expect(
      cloudinaryPlayback(Uri.parse(raw)).toString(),
      'https://res.cloudinary.com/demo/video/upload/c_limit,w_720,q_auto:eco,vc_h264,f_mp4/v1700000000/team/clip.mp4',
    );

    const unversioned =
        'https://res.cloudinary.com/demo/video/upload/team/clip.mp4';
    expect(
      cloudinaryPlayback(Uri.parse(unversioned)).toString(),
      'https://res.cloudinary.com/demo/video/upload/c_limit,w_720,q_auto:eco,vc_h264,f_mp4/team/clip.mp4',
    );

    const phpOptimized =
        'https://res.cloudinary.com/demo/video/upload/c_limit,w_720,q_auto:eco,f_auto/v1700000000/team/clip.mp4?source=feed';
    expect(
      cloudinaryPlayback(Uri.parse(phpOptimized), mobileData: true).toString(),
      'https://res.cloudinary.com/demo/video/upload/c_limit,w_480,q_auto:eco,vc_h264,f_mp4/v1700000000/team/clip.mp4?source=feed',
    );

    const external = 'https://cdn.example.test/videos/clip.mp4';
    expect(cloudinaryPlayback(Uri.parse(external)).toString(), external);
  });

  test('video paths resolve to the complete website URL', () {
    expect(
      RasanayApi.resolveVideoUrl('uploads/videos/clip.mp4'),
      'https://nawaaf.com/uploads/videos/clip.mp4',
    );
    expect(
      RasanayApi.resolveVideoUrl('/uploads/videos/clip.mp4'),
      'https://nawaaf.com/uploads/videos/clip.mp4',
    );
    const absolute = 'https://cdn.example.test/videos/clip.mp4';
    expect(RasanayApi.resolveVideoUrl(absolute), absolute);
    expect(RasanayApi.resolveVideoUrl(''), '');
  });

  test('Nawa Innovations are writable by every active account, not only Gold/Gray', () {
    final standard = AppEntitlements.fromUser({
      'id': '77',
      'h': 'ordinary_user',
      'role': 'user',
      'account_status': 'active',
      'verified_tier': 'none',
      'entitlements': {
        'can_manage_nawa_innovations': 0,
        'can_download_video': 0,
      },
    });
    expect(standard.canManageNawaInnovations, isTrue);
    expect(standard.canDownloadVideo, isFalse);

    final suspended = AppEntitlements.fromUser({
      'id': '78',
      'h': 'limited_user',
      'role': 'user',
      'account_status': 'suspended',
    });
    expect(suspended.canManageNawaInnovations, isFalse);

    final restricted = AppEntitlements.fromUser({
      'id': '79',
      'h': 'restricted_user',
      'role': 'user',
      'account_status': 'active',
      '_restricted': true,
    });
    expect(restricted.canManageNawaInnovations, isFalse);
    expect(AppEntitlements.fromUser(null).canManageNawaInnovations, isFalse);
  });

  test('all three app languages stay selectable and set correct direction', () {
    AppLanguage.set('ps');
    expect(AppLanguage.current, 'ps');
    expect(AppLanguage.direction, TextDirection.rtl);

    AppLanguage.set('fa', userInitiated: true);
    expect(AppLanguage.current, 'fa');
    expect(AppLanguage.direction, TextDirection.rtl);
    expect(AppLanguage.selectedBeforeLogin, isTrue);

    AppLanguage.set('en');
    expect(AppLanguage.current, 'en');
    expect(AppLanguage.direction, TextDirection.ltr);
    expect(tr('پوسټ'), 'Post');
  });

  test('toast labels stay synced with Pashto, Dari/Persian and English', () {
    AppLanguage.set('ps');
    expect(localizeToastText('ستا پوسټ خپور شو'), 'ستا پوسټ خپور شو');
    expect(localizeToastText('View post'), 'پوسټ وګورئ');

    AppLanguage.set('fa');
    expect(localizeToastText('ستا پوسټ خپور شو'), 'پست شما ارسال شد');
    expect(localizeToastText('Your reply was sent'), 'پاسخ شما ارسال شد');
    expect(localizeToastText('View post'), 'مشاهده پست');
    expect(localizeToastText('Add to folder'), 'افزودن به پوشه');

    AppLanguage.set('prs');
    expect(AppLanguage.current, 'fa');
    expect(localizeToastText('Reposted'), 'پست بازنشر شد');

    AppLanguage.set('en');
    expect(localizeToastText('ستا پوسټ خپور شو'), 'Your post was sent');
    expect(localizeToastText('View post'), 'View post');
  });

  test('relative timestamps use locale-specific day units and compact sub-day formats', () {
    final now = DateTime(2026, 12, 21, 12);
    DateTime ago(Duration duration) => now.subtract(duration);

    AppLanguage.set('en');
    expect(formatCompactRelativeTime(ago(const Duration(seconds: 20)), now: now), '20s');
    expect(formatCompactRelativeTime(ago(const Duration(minutes: 5)), now: now), '5m');
    expect(formatCompactRelativeTime(ago(const Duration(hours: 3)), now: now), '3h');
    expect(formatCompactRelativeTime(ago(const Duration(days: 2)), now: now), '2d');
    expect(formatCompactRelativeTime(ago(const Duration(days: 7)), now: now), '1w');
    expect(formatCompactRelativeTime(ago(const Duration(days: 40)), now: now), '5w');
    expect(formatCompactRelativeTime(ago(const Duration(days: 70)), now: now), '10w');

    AppLanguage.set('ps');
    expect(formatCompactRelativeTime(ago(const Duration(seconds: 20)), now: now), '۲۰ ث');
    expect(formatCompactRelativeTime(ago(const Duration(minutes: 5)), now: now), '\u2066۵\u2069 د');
    expect(formatCompactRelativeTime(ago(const Duration(hours: 3)), now: now), '\u2066۳\u2069 س');
    expect(formatCompactRelativeTime(ago(const Duration(days: 1)), now: now), '۱ ورځ');
    expect(formatCompactRelativeTime(ago(const Duration(days: 2)), now: now), '۲ ورځې');
    expect(
      formatCompactRelativeTime(ago(const Duration(days: 7)), now: now),
      '\u2066۱\u2069 اونۍ',
    );
    expect(
      formatCompactRelativeTime(ago(const Duration(days: 70)), now: now),
      '\u2066۱۰\u2069 اونۍ',
    );

    AppLanguage.set('fa');
    expect(formatCompactRelativeTime(ago(const Duration(seconds: 20)), now: now), '۲۰ ث');
    expect(formatCompactRelativeTime(ago(const Duration(minutes: 5)), now: now), '\u2066۵\u2069 د');
    expect(formatCompactRelativeTime(ago(const Duration(hours: 3)), now: now), '\u2066۳\u2069 س');
    expect(formatCompactRelativeTime(ago(const Duration(days: 1)), now: now), '۱ روز');
    expect(formatCompactRelativeTime(ago(const Duration(days: 2)), now: now), '۲ روز');
    expect(
      formatCompactRelativeTime(ago(const Duration(days: 7)), now: now),
      '\u2066۱\u2069 هفته',
    );
    expect(
      formatCompactRelativeTime(ago(const Duration(days: 70)), now: now),
      '\u2066۱۰\u2069 هفته',
    );
  });
  test('notification opt-in prompt strings are localized exactly in Pashto and English', () {
    const prompts = {
      'خبرتیاوې فعالې کړئ': 'Enable Notifications',
      'ایا غواړئ د پیغامونو، لایکونو او ځوابونو خبرتیاوې ترلاسه کړئ؟':
          'Would you like to receive notifications for messages, likes, and replies?',
      'فعاله یې کړئ': 'Enable',
      'وروسته': 'Later',
    };
    AppLanguage.set('ps');
    for (final entry in prompts.entries) {
      expect(tr(entry.key), entry.key);
    }
    AppLanguage.set('en');
    for (final entry in prompts.entries) {
      expect(tr(entry.key), entry.value);
    }
    for (final language in ['fa', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final key in prompts.keys) {
        expect(tr(key), isNot(key), reason: '$language translation missing: $key');
      }
    }
  });

  test('all three calendar systems return dates', () {
    final date = DateTime.utc(2026, 3, 21);
    AppLanguage.set('en');
    for (final calendar in ['gregorian', 'shamsi', 'qamari']) {
      final value = formatCalendarDate(date, calendar: calendar);
      expect(value, isNotEmpty);
      expect(value, isNot(contains('معلومات نه دي ورکړل شوي')));
    }
  });

  test('Gregorian, Shamsi and Qamari selectors perform separate date conversions', () {
    final date = DateTime.utc(2026, 3, 21);
    AppLanguage.set('en');
    final values = [
      formatCalendarDate(date, calendar: 'gregorian'),
      formatCalendarDate(date, calendar: 'shamsi'),
      formatCalendarDate(date, calendar: 'qamari'),
    ];
    expect(values.toSet().length, 3);
  });

  test('settings and sponsored admin strings are translated in all languages', () {
    const keys = [
      'بڼه او ژبه',
      'محرمیت او خوندیتوب',
      'شمسي هجري',
      'د موبایل له مخې',
      'شخصي حساب',
      'خبرتیاوې',
      'د خبرتیا اجازه ورکړئ',
      'زما معلومات ښکته کول',
      'سپانسر شوی اعلان',
      '۱۰۰۰ افغانۍ / میاشت',
      'د حساب د حذف نوې غوښتنه نشته.',
      '۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)',
      'د بانک د تادیې رسید اپلوډ کړئ (حتمي)',
      'رسید ټاکل شوی؛ بدلول',
      'سپانسر شوی',
      'سپانسر کول',
      'افغانستان',
    ];

    for (final language in ['ps', 'fa', 'en', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key).trim(), isNotEmpty, reason: '$language translation missing: $key');
      }
    }
    AppLanguage.set('en');
    expect(tr('سپانسر شوی'), 'Ad');
    expect(tr('۱۰۰۰ افغانۍ / میاشت'), 'AFN 1,000 / month');
  });

  test('Nawa shared feature labels are localized in all five languages', () {
    const labels = [
      'د نوا ځانګړنې د ټولو فعالو حسابونو لپاره دي.',
      'ټول فعال حسابونه ځوابونه لېږلای شي.',
      'ټول فعال حسابونه بیتونه زیاتولای شي.',
      'ټول فعال حسابونه کارتونه جوړولای او اداره کولای شي.',
    ];
    for (final language in ['ps', 'fa', 'en', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final label in labels) {
        expect(tr(label).trim(), isNotEmpty, reason: '$language translation missing: $label');
        if (language != 'ps') {
          expect(tr(label), isNot(label), reason: '$language should translate this Nawa label');
        }
      }
    }
    AppLanguage.set('ps');
  });

  test('Phase 1 pricing and Boost receipt labels are localized in all five languages', () {
    const keys = [
      '۱۰۰۰ افغانۍ / میاشت',
      '۱۲۰۰۰ افغانۍ / کال',
      '۵۰۰ افغانۍ / میاشت',
      '۶۰۰۰ افغانۍ / کال',
      '۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)',
      'د پوسټ وده — ۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)',
      'د بانک د تادیې رسید اپلوډ کړئ (حتمي)',
      'رسید ټاکل شوی؛ بدلول',
      'طلایي — ۱۰۰۰ افغانۍ / میاشت یا ۱۲۰۰۰ / کال',
      'خړه — ۵۰۰ افغانۍ / میاشت یا ۶۰۰۰ / کال',
    ];
    for (final language in ['ps', 'fa', 'en', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key).trim(), isNotEmpty, reason: '$language translation missing: $key');
      }
      if (language != 'ps') {
        expect(
          tr('د بانک د تادیې رسید اپلوډ کړئ (حتمي)'),
          isNot('د بانک د تادیې رسید اپلوډ کړئ (حتمي)'),
          reason: '$language should not expose the untranslated Pashto receipt label',
        );
        expect(
          tr('رسید ټاکل شوی؛ بدلول'),
          isNot('رسید ټاکل شوی؛ بدلول'),
          reason: '$language should not expose the untranslated Pashto selected-receipt label',
        );
      }
    }
    AppLanguage.set('en');
  });

  test('all remaining visible labels and action feedback are translated in fa and en', () {
    const keys = [
      'اعلان به د مدیر له تایید او د بانک له لاسي تصدیق وروسته فعال شي.',
      'حساب: 94180038',
      'د ادارې تایید ته لېږل',
      'د حساب لرونکی: HABIBULLAH',
      'د پوسټ Boost — ۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)',
      'د کارت د ختمېدو نېټه نه غواړي.',
      'نوی کابل بانک',
      'هدفمنه سیمه',
      'هېر شوی پټنوم؟',
      'کارت: 9004 0809 4180 0382',
      'د بانک رسید اپلوډ کړئ',
      'د Gold/Gray نښې لپاره د هویت سند هم اپلوډ کړئ.',
      'پوسټ خپور شو.',
      'پوسټ بیا خپور شو.',
      'بیاپوسټ بېرته واخیستل شو.',
      'پوسټ شریک شو.',
      'د پوسټ لینک کاپي شو.',
      'پوسټ سم شو.',
      'پوسټ ړنګ شو.',
      'پوسټ پین شو.',
      'له پروفایل څخه پین لرې شو.',
      'پوسټ خوندي شو.',
      'له خوندي شوو لرې شو.',
      'راپور ولېږل شو.',
      'حساب خاموش شو.',
      'حساب بلاک شو.',
      'امستنې خوندي شوې.',
      'رېلز',
      'تر اوسه لنډې ویډیوګانې نشته.',
      'ویډیو لرې کړئ، بیا انځورونه وټاکئ.',
      'د ویډیو لپاره لومړی انځورونه لرې کړئ.',
      'ویډیو باید تر ۵۰ MB کوچنۍ وي.',
      'د ویډیو اعظمي موده ۶۰ ثانیې ده.',
      'د پوسټ متن له ټاکلي حد څخه اوږد دی.',
      'ویډیو زیاتول',
      'ویډیو لرې کول',
      'دا ویډیو نه شي پرانیستل کېدای.',
      'د اپلیکیشن تازه کول',
      'اجباري تازه کول فعالول',
      'د لږ تر لږه Build څخه زړې نسخې به اپ ته دننه نه پرېږدي.',
      'لږ تر لږه Build نمبر (min_version_code)',
      'د نوې نسخې نوم',
      'د تازه کولو پیغام',
      'مستقیم APK ډاونلوډ URL',
      'لوی APK د مستقیم HTTPS لینک له لارې ورکړئ.',
      'امستنې خوندي کړئ',
      'د اپ د تازه کولو امستنې خوندي شوې.',
    ];

    for (final language in ['fa', 'en']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(
          tr(key).trim(),
          isNot(key),
          reason: '$language translation missing: $key',
        );
      }
    }
  });

  test('previously missing dynamic UI labels are translated in both fa and en', () {
    const keys = [
      'یوازې MP4 او MOV ویډیوګانې منل کېږي.',
      'پوسټونه تازه نه شول: ',
      'د تایید کچه: ',
      ' افغانۍ',
      'د تادیې رسید ټاکل شوی؛ بدلول',
    ];
    for (final language in ['fa', 'en']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key), isNot(key), reason: '$language translation missing: $key');
      }
    }
    AppLanguage.set('fa');
    expect(tr('نسخه'), 'نسخه');
    AppLanguage.set('en');
    expect(tr('نسخه'), 'Version');
  });

  test('verified and staff accounts receive 25000 characters, others 280', () {
    expect(verifiedPostLimit(null), 280);
    expect(verifiedPostLimit(<String, dynamic>{'v': false}), 280);
    expect(verifiedPostLimit(<String, dynamic>{'v': true}), 25000);
    expect(verifiedPostLimit(<String, dynamic>{'verified': 1}), 25000);
    expect(verifiedPostLimit(<String, dynamic>{'role': 'moderator'}), 25000);
    expect(verifiedPostLimit(<String, dynamic>{'role': 'admin'}), 25000);
  });

  test('number digits respect the selected UI language', () {
    AppLanguage.set('ps');
    expect(localizeDigits('4000'), '۴۰۰۰');
    AppLanguage.set('fa');
    expect(localizeDigits('280'), '۲۸۰');
    AppLanguage.set('en');
    expect(localizeDigits('4000'), '4000');
  });

  test('notification verbs and push action labels are translated in fa, en, ar and ur', () {
    const keys = [
      'ځواب',
      'بیا پوسټ',
      'خوښول',
      'تعقیب کړئ',
      'ستاسې پوسټ یې خوښ کړ',
      'ستاسې پوسټ یې بیا خپور کړ',
      'ستاسې پوسټ ته یې ځواب ورکړ',
      'تاسې یې تعقیب کړل',
      'ستاسې د تعقیب غوښتنه ومنل شوه',
      'تاسې یې یاد کړي یاست',
      'او',
      'نور',
      'یو کارن',
    ];
    for (final language in ['fa', 'en', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key).trim(), isNotEmpty, reason: '$language translation empty: $key');
        expect(tr(key), isNot(key), reason: '$language translation missing: $key');
      }
    }
    AppLanguage.set('ps');
    for (final key in keys) {
      expect(tr(key), key);
    }
  });
  test('organization benefits, admin queues and Mention Boost labels are localized in all five languages', () {
    const keys = [
      'د سازمان ګټې او ونډې',
      'ورځنۍ ونډه',
      'میاشتنۍ ونډه',
      'کلنۍ ونډه',
      'د سازمان د اعلان کریډیټ',
      'د کریډیټ د پای نېټه',
      'د سازمان د کارن نوم غوښتنه',
      'د ځان‌ښودنې راپور',
      'د سازمان په نوم سپانسر کول',
      'د هویت تایید اختیاري کول',
      'د هویت تایید په جلا توګه اختیاري دی؛ د نښې غوښتنه په خپله د دې اجازه نه ده.',
      'د سازماني ګټو مدیریت',
      'د هویت بیاکتنه',
      'د ځان‌ښودنې راپورونه',
      'د کارن نوم غوښتنې',
      'ګټې خوندي کړئ',
      'ګټې لغوه کړئ',
      'اعظمي وابسته غړي',
      'د ملاتړ کچه',
      'د څارنې کچه',
    ];
    for (final language in ['ps', 'fa', 'en', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key).trim(), isNotEmpty, reason: '$language translation empty: $key');
        if (language != 'ps') {
          expect(tr(key), isNot(key), reason: '$language translation missing: $key');
        }
      }
    }
    AppLanguage.set('en');
    expect(tr('د سازمان په نوم سپانسر کول'), 'Organization Mention Boost');
    expect(tr('د سازمان ګټې او ونډې'), 'Organization benefits & quotas');
  });

  test('organization affiliation history and public affiliates labels are localized in all five languages', () {
    const keys = [
      'عمومي کتنه',
      'د تړاو تاریخچه',
      'وابسته غړي',
      'د سازمان تایید شوي فعال وابسته غړي نشته.',
      'د تړاو تاریخچه نشته.',
      'بلنه ولېږل شوه',
      'بلنه ومنل شوه',
      'بلنه رد شوه',
      'بلنه لغوه شوه',
      'د بلنې موده پای ته ورسېده',
      'له سازمانه لرې شو',
      'له سازمانه ووت',
      'د سازمان رول بدل شو',
      'غړی',
      'مدیر',
      'د ترسره کوونکي',
    ];

    for (final language in ['ps', 'fa', 'en', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key).trim(), isNotEmpty, reason: '$language translation empty: $key');
        if (language != 'ps') {
          expect(tr(key), isNot(key), reason: '$language translation missing: $key');
        }
      }
    }

    AppLanguage.set('en');
    expect(tr('د تړاو تاریخچه'), 'Affiliation history');
    expect(tr('وابسته غړي'), 'Affiliates');
    expect(tr('بلنه ومنل شوه'), 'Invitation accepted');
  });

  test('unified entitlements parse server flags and preserve safe legacy defaults', () {
    final gold = AppEntitlements.fromUser({
      'role': 'user',
      'entitlements': {
        'verified_tier': 'gold',
        'is_staff': 0,
        'can_long_post': 1,
        'max_post_characters': 25000,
        'can_upload_long_video': 1,
        'max_video_seconds': 600,
        'can_download_video': 1,
        'can_manage_nawa_innovations': 1,
        'reduced_ads': 1,
      },
    });
    expect(gold.verifiedTier, 'gold');
    expect(gold.isStaff, isFalse);
    expect(gold.canLongPost, isTrue);
    expect(gold.maxPostCharacters, 25000);
    expect(gold.canUploadLongVideo, isTrue);
    expect(gold.maxVideoSeconds, 600);
    expect(gold.canDownloadVideo, isTrue);
    expect(gold.canManageNawaInnovations, isTrue);
    expect(gold.reducedAds, isTrue);
    expect(verifiedPostLimit({'entitlements': {'max_post_characters': 25000}}), 25000);

    final blue = AppEntitlements.fromUser({
      'verified_tier': 'blue',
      'entitlements': {
        'verified_tier': 'blue',
        'can_long_post': 1,
        'max_post_characters': 25000,
        'can_upload_long_video': 1,
        'max_video_seconds': 600,
        'can_download_video': 0,
        'can_manage_nawa_innovations': 1,
        'reduced_ads': 0,
      },
    });
    expect(blue.canLongPost, isTrue);
    expect(blue.canDownloadVideo, isFalse);
    expect(blue.canManageNawaInnovations, isTrue);
    expect(blue.reducedAds, isFalse);
    expect(AppEntitlements.fromUser({'verified_tier': 'gray'}).canManageNawaInnovations, isTrue);
    final reReview = AppEntitlements.fromUser({
      'verified_tier': 'gold',
      'verification_review_status': 'pending_re_review',
    });
    expect(reReview.canManageNawaInnovations, isTrue);
    expect(reReview.reducedAds, isFalse);

    final legacyStaff = AppEntitlements.fromUser({'role': 'admin'});
    expect(legacyStaff.isStaff, isTrue);
    expect(legacyStaff.canLongPost, isTrue);
    expect(legacyStaff.canDownloadVideo, isTrue);
    expect(legacyStaff.reducedAds, isTrue);
    expect(legacyStaff.canManageNawaInnovations, isTrue);

    final ordinary = AppEntitlements.fromUser(null);
    expect(ordinary.maxPostCharacters, 280);
    expect(AppEntitlements.fromUser({'account_status': 'active'}).canManageNawaInnovations, isTrue);
    expect(ordinary.maxVideoSeconds, 60);
    expect(ordinary.reducedAds, isFalse);
  });

  test('creator readiness never grants monetization without verified adult and active status', () {
    final ready = CreatorReadiness.fromMap({
      'age_known': 1,
      'age_18_plus': 1,
      'account_active': 1,
      'metrics_ready': 1,
      'creator_monetization_ready': 1,
      'followers': 500,
      'posts_30d': 5,
      'views_30d': 10000,
    });
    expect(ready.ageKnown, isTrue);
    expect(ready.age18Plus, isTrue);
    expect(ready.accountActive, isTrue);
    expect(ready.metricsReady, isTrue);
    expect(ready.creatorMonetizationReady, isTrue);
    expect(ready.followers, 500);

    final minor = CreatorReadiness.fromMap({
      'age_known': 1,
      'age_18_plus': 0,
      'creator_monetization_ready': 1,
      'account_active': 1,
      'metrics_ready': 1,
    });
    expect(minor.ageKnown, isTrue);
    expect(minor.age18Plus, isFalse);
    expect(minor.creatorMonetizationReady, isFalse);

    final unknownAge = CreatorReadiness.fromMap({
      'age_known': 0,
      'age_18_plus': 1,
      'creator_monetization_ready': 1,
      'account_active': 1,
    });
    expect(unknownAge.ageKnown, isFalse);
    expect(unknownAge.age18Plus, isFalse);
    expect(unknownAge.creatorMonetizationReady, isFalse);

    final suspended = CreatorReadiness.fromMap({
      'age_known': 1,
      'age_18_plus': 1,
      'account_active': 0,
      'metrics_ready': 1,
      'creator_monetization_ready': 1,
    });
    expect(suspended.creatorMonetizationReady, isFalse);

    final belowMetrics = CreatorReadiness.fromMap({
      'age_known': 1,
      'age_18_plus': 1,
      'account_active': 1,
      'metrics_ready': 0,
      'creator_monetization_ready': 1,
    });
    expect(belowMetrics.creatorMonetizationReady, isFalse);
  });

  test('badge comparison and creator readiness strings are localized in all five languages', () {
    const keys = [
      'د نښو ګټې پرتله کړئ',
      'د نښو د ګټو پرتله',
      'ځانګړنه',
      'آبي',
      'طلایي',
      'خړه',
      'تر ۲۵،۰۰۰ تورو پوسټونه',
      'تر ۱۰ دقیقو ویډیو',
      'د ویډیو ډاونلوډ',
      'کم اعلانونه',
      'د نوا ځانګړنو جوړول',
      'هو',
      'نه',
      'د جوړوونکي عاید یوازې د ۱۸ کلونو او پورته عمر لپاره دی.',
      'د زېږېدو نېټه نه ده ثبت شوې؛ د عمر شرط نه شي تاییدېدای.',
      'د عاید شرایط لا نه دي پوره',
    ];
    for (final language in ['ps', 'fa', 'en', 'ar', 'ur']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key).trim(), isNotEmpty, reason: '$language translation empty: $key');
        if (language != 'ps') {
          expect(tr(key), isNot(key), reason: '$language translation missing: $key');
        }
      }
    }
    AppLanguage.set('en');
    expect(tr('د نښو ګټې پرتله کړئ'), 'Compare badge benefits');
    expect(tr('کم اعلانونه'), 'Reduced ads');
  });

}
