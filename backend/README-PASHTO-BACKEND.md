# د افغان رسنۍ Backend — لومړی او دویم پړاو

## د فایلونو نصب
1. لومړی د htdocs فایلونو او MySQL Database بشپړ backup واخلئ.
2. د ZIP د Root api.php د htdocs اوسني api.php پر ځای پورته کړئ.
3. vendor/PHPMailer/ د htdocs په vendor/PHPMailer/ کې پورته کړئ.
4. config.example.php یوازې د نمونې په توګه وګورئ؛ اصلي config.php مه بدلوئ. SMTP او FCM ثابتونه په اصلي config.php کې په خوندي ډول تنظیم کړئ.
5. د Migration فایلونه یوازې په phpMyAdmin کې د Backup وروسته، او یوازې هغه وخت اجرا کړئ چې مخکې نه وي اجرا شوي.

## Migration ترتیب
مخکېني مهاجرتونه او د لومړۍ برخې:
- 06_appeals_dob_verification_details.sql
- 07_account_metadata_calendar.sql
- 08_sponsored_ads.sql

د دویم پړاو لپاره:
- 09_push_devices.sql

Migration 09 یو ځل اجرا کړئ. که جدول مخکې موجود وي، بیا یې مه چلوئ.

## FCM/Push تنظیم
د Firebase Console کې د Android اپ پېژندنه com.afghanrasanay.app او iOS Bundle ID com.afghanrasanay.app ثبت کړئ. Cloud Messaging فعاله کړئ. د iOS لپاره د Apple Developer له حسابه APNs authentication key Firebase Console ته پورته کړئ او Push Notifications/Remote Notifications capability فعال کړئ.

په شخصي config.php کې دا ثابتونه تنظیم کړئ:
```php
define('FCM_PROJECT_ID', 'your-firebase-project-id');
define('FCM_SERVICE_ACCOUNT_JSON', '...'); // د Service Account بشپړ JSON
define('PUSH_TOKEN_ENCRYPTION_KEY', '...'); // د openssl rand -hex 32 له لارې جلا secret
```
د Service Account لپاره یوازې د Firebase Cloud Messaging لېږلو اجازه وټاکئ. د private key JSON هېڅکله GitHub، عام فایل، یا Chat ته مه پورته کوئ. PHP باید cURL او OpenSSL ولري؛ د FCM د لېږلو ناکامي د پوسټ/پیغام اصلي API عملیات نه دروي.

د موبایل Build لپاره د GitHub Repository → Settings → Secrets and variables → Actions کې دا Secrets ثبت کړئ:
- FIREBASE_API_KEY
- FIREBASE_APP_ID
- FIREBASE_MESSAGING_SENDER_ID
- FIREBASE_PROJECT_ID
- FIREBASE_STORAGE_BUCKET (اختیاري)

دا د Firebase app configuration ارزښتونه دي. د Google Service Account private key یوازې په سرور config.php کې ساتل کېږي، نه په موبایل Build secrets کې.

کله چې Firebase app config او د سرور Service Account برابر شي، اپ FCM token په خوندي توګه ثبتوي، سرور د پیغام/خبرتیا پر وخت FCM HTTP v1 لېږي، او foreground کې اپ local notification ښکاره کوي. که FCM تنظیم نه وي، Android ۱۵ دقیقې WorkManager polling fallback لا فعال پاتې کېږي. iOS FCM د APNs key او Apple provisioning/capability ته اړتیا لري.

## د څو حسابونو خونديتوب
د موبایل هر حساب جلا session cookie jar لري. د دویم پړاو له نصب وروسته session cookies په Android Keystore/iOS Keychain-backed FlutterSecureStorage کې ساتل کېږي. زاړه FileStorage cookies د لومړي ځل لپاره خوندي storage ته انتقالېږي او زاړه plaintext files له بریالي انتقال وروسته حذفېږي. د FCM یو device token یوازې د اوسني فعال حساب سره تړل کېږي؛ په ډیټابېس کې token د AES-256-GCM ciphertext په بڼه ساتل کېږي او یوازې SHA-256 hash د lookup لپاره کارېږي. د PUSH_TOKEN_ENCRYPTION_KEY لپاره د openssl rand -hex 32 په وسیله جلا ۶۴-hex secret جوړ کړئ او یوازې یې په اصلي config.php کې وساتئ. د حساب د بدلولو پر مهال د token مالک هم بدلول کېږي او د logout پر مهال د همدې وسیلې ثبت لرې کېږي.

## محدودیتونه
- FCM فوري push یوازې هغه وخت کار کوي چې Firebase project، FCM API او APNs (iOS) سم تنظیم وي.
- د Android د Force Stop وروسته Android شالید کارونه تر بیا پرانیستلو محدودوي؛ دا د OS د پالیسۍ برخه ده.
- د MySQL مهاجرتونو د اجرا لپاره ژوندی ډیټابېس او Backup اړین دي؛ یوازې د SQL فایلونو syntax کتنه د migration د واقعي اجرا ثبوت نه دی.