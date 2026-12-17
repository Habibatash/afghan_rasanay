# PART 2 — د کار پرمختګ (PR branch: `fix/focused-mobile-items`)

> د چک‌لېست بنسټ د همدې PR branch په موجود کوډ دی؛ د `main` بدلونونه دلته د بشپړ شوي کار په توګه نه شمېرل کېږي. هر مورد یوازې هغه وخت `[x]` کېږي چې ټولې غوښتل شوې برخې یې بشپړې او وازمویل شي.

## 7. Languages & Action Feedback
- [x] `ps`, `fa`, `en` selectable دي؛ ژبه RTL/LTR بدلوي او د Settings له Save څخه سرور ته ذخیره کېږي؛ د UI د ثابتو متنونو پاتې ژباړې بشپړې شوې؛ د ټولو غوښتل شویو action-feedback کلیدونو لپاره د `fa` او `en` unit test شته.
- تایید: د `app_utils.dart` translation maps، `showAppSnackBar` helper او `app_utils_test.dart` کې د ژبو/عملونو ازموینې.

## 8. @username & Badges
- [x] د Drawer، PostCard او ProfilePage @username د نوم لاندې RTL-safe aligned دی؛ VerifiedName.fromUser د blue/gold/gray، staff/org mini-logo او ویاند نښې په کارن‌نومونو کې ښيي؛ Compose، Edit، Quote او PHP API د ۲۸۰/۴۰۰۰ حد کاروي.
- تایید: Compose/Edit/Quote د ګډ `verifiedPostLimit` تابع کاروي؛ API د `postLimit()` له لارې حد په سرور کې بیا تطبیقوي. FCM، ۶۰ ثانیې ویډیو او Force Update په API کې ساتل شوي دي.

## 9. ComposePage & Boost
- [x] ComposePage کې SafeArea، یو AppBar publish pill، Image.memory thumbnails د × remove سره، author header او د ۲۸۰/۴۰۰۰ counter شته. Boost یوازې د PostCard د `⋮` menu کې پاتې شو؛ د پوسټ تر متن لاندې ActionChip لرې شو.

## 10. Multi-Account
- [x] د هر حساب جلا cookie directory، خوندي saved-account list، او د «بل حساب ورزیات کړئ» له لارې AuthPage ته انتقال، بې له دې چې موجوده session له منځه ولاړ شي.
- تایید شوی: `RasanayApi.create(accountKey: ...)` جلا cookie folder جوړوي؛ SavedAccountStore خوندي لیست ساتي؛ AccountSwitcherSheet د AuthPage callback فعالوي او AppShell یوازې د بریالي authentication وروسته حساب ثبتوي.

## 11. Smooth Feed & Badges
- [x] Feed د `cacheExtent`، `RepaintBoundary` او له build بهر decoded image cache کاروي؛ refresh موجود پوسټونه/خبرتیاوې/لټون پایلې نه پاکوي او top-only progress ښيي؛ `newCount` یوازې مثبت وي او د refresh/صفر count پر مهال پاکېږي؛ NavigationBar د خبرتیا/پیغام پرانیستلو سره badge صفر کوي؛ unread خبرتیاوې د X په شان رنګ او نقطه لري.
- تایید: Feed، Notifications، Explore او Admin refresh غیرتخریبي شول؛ Chats او Bookmarks لا له وړاندې د RefreshIndicator سره خپل محتوا ساتي.

## 12. X-Style Settings, Account & Profile
- [x] SettingsPage پنځه X-style ډلې لري: Your account، Security & account access، Privacy & safety، Notifications، Accessibility/display/languages؛ Theme، درې ژبې، درې تقویمونه او live calendar preview لري. AccountSettingsPage کې username، verified email، DOB، هېواد، Change/Forgot Password، Export او Delete شته. Profile AppBar د نوم لاندې د پوسټونو شمېر ښيي؛ cover/avatar overlap، Joined، AboutAccountPage او د EditProfile camera overlays/DOB picker شته.
- تایید: د Gregorian/Jalali/Hijri بدلونونو لپاره د تقویم جلا unit test ورزیات شو.

---

## د Non-Regression بیاکتنه او CI

- [x] د PR د وروستیو کمېټونو او د PART 1 بنسټیز فایلونو پرتله وشوه؛ د PART 2 له پیل مخکې د برانچ څخه ورکې شوې FCM، Reels/ویډیو UI، Force Update UI او Migration 01–08 بېرته ورزیات شول.
- [x] د Android FCM initialization، per-account token binding، notification-open routing او WorkManager fallback یوځای شول؛ د هر حساب جلا cookie scope وساتل شو.
- [x] د API client لپاره cursor-aware notification polling، reels او uploadVideo میتودونه یو-یو تعریف لري؛ د ۶۰ ثانیو سروري حد او د Force Update endpoint ساتل شوي دي.
- [x] د Backend ګډ ZIP په GitHub Actions کې جوړ شو؛ پکې api.php، index.html، backend/schema.sql، database_migrations/*.sql او PHPMailer شامل دي؛ config.php او google-services.json نه دي شامل.
- [x] PHP 8.4 syntax check او د PHPMailer PHP lint بریالي شول.
- [x] د وروستي SHA `cd9aedb8cbd406930f4e2f99b433d816a92631a4` په Actions Run کې د `flutter analyze` او `flutter test` مرحله بریالۍ شوه.
- [ ] د وروستي SHA `cd9aedb8cbd406930f4e2f99b433d816a92631a4` د Android APK او unsigned iOS ZIP وروستۍ پایله لا د Actions د بشپړېدو په تمه ده؛ APK تر بریالي Upload مخکې نه شي اعلانېدای.

**وروستی حالت:** د PART 2 شپږ موارد (۷–۱۲) په `fix/focused-mobile-items` کې commit شوي. د PART 1 اړتیاوې او مخکیني FCM، ویډیو/Reels او Force Update فیچرونه د API/Flutter کوډ کې ساتل شوي؛ د وروستي Android/iOS Build وروستۍ نتیجه پورته د CI په برخه کې ثبتېږي.

## v32 — HTTP 500 audit (branch fix/focused-mobile-items)

Backend (`api.php`)
- Root cause of the recurring `د سرور ستونزه ده`: `ensureCommentEngagementTables`, `enrichCommentsEngagement`, `ensureExploreAdsTable`,
  `ensureAppFontTable` and `getAppFontsMap` were declared *inside* the route `switch` (after a case that always exits), so PHP never defined them.
  They are now top-level functions.
- Zero manual SQL: `ensureCoreSchema()` creates/migrates every table and column the app uses (including the badge columns
  `verified_tier`, `badge_source`, … that no migration file defined). It is version-gated (`CORE_SCHEMA_VERSION`, table `app_schema_state`),
  works on MySQL and MariaDB (`safeAddColumn`, `safeCreateTable` with/without ENGINE), and is re-run automatically when a request hits a
  missing table/column (GET requests are replayed once; others get a 503 "try again").
- Top-level `set_exception_handler` + shutdown handler return JSON instead of an empty 500; DB error text is never sent to clients.
- Explore ads: uploaded images go through `saveUploadedImageFile()` (was passing `$_FILES` to `saveImg()`), multipart bodies bypass the 5 MB JSON cap,
  Google Drive links are converted to direct links, ad media is returned as absolute URLs.
- `markMessagesRead` had no handler (404). It now stores `users.messages_seen_at`; `unreadCounts` ignores older messages (no read receipts are sent).
- `notifs` highlights used a non-existent `posts.community_id`; now filtered through `community_posts`.
- Video posts: `insertVideoPost()` degrades gracefully if optional columns are missing; follow-up notifications cannot fail a saved post.

Mobile
- Video: inline feed players pre-initialise on Wi-Fi when built; double-back window is 2 s.
- `tr()` falls back to English (not Pashto) for ar/ur; added ar/ur strings for in-app notification verbs and labels; new unit test for push/in-app notification strings.
- Removed stale `mobile/lib/pubspec.yaml` (outdated copy; the real one is `mobile/pubspec.yaml`).

NOT verified in the authoring environment (no PHP/Flutter available): run `php -l api.php`, `flutter pub get`, `flutter analyze`, `flutter test`.

## v33 — Independent Full-Architecture Audit (branch fix/focused-mobile-items)

Audit verified (zero issues found):
- `api.php`: 142 functions, 0 duplicates, 0 functions declared inside `switch ($route)`.
- Route alignment: 0 GET routes missing, 0 POST routes missing, 0 POST routes missing from `$POSTS`, 0 overlapping GET/POST names.
- `mobile/lib/app_utils.dart`: 0 duplicate keys in `_translations` (492), `_extraTranslations` (621), `_arUrTranslations` (356), and 0 cross-map overlap.
- `mobile/lib/`: 0 `api.mediaUrl` calls, `_post()` and `send([dynamic body])` with `FormData` Content-Type guard present, `LiveSessionPage(sessionId: ...)` consistent everywhere, `nawa_intro.mp4` removed.
- No `config.php` or `.mp4` files in either archive.

Fixes applied in v33:
- `api.php` (`adminSaveExploreAd`): Editing an existing Explore ad now preserves the existing `image_path` when only a new video is uploaded (and preserves `video_path` when only a new image is uploaded).
- Removed obsolete unused `mobile/lib/push_notifications.dart` (263 lines, zero references; superseded by `notifications_service.dart` + `firebase_push_service.dart`).

Still needs runtime verification (no PHP/Flutter in sandbox):
- `php -l api.php`
- `flutter pub get`, `flutter analyze --no-fatal-infos --no-fatal-warnings`, `flutter test`, and Android APK build via GitHub Actions.
