# افغان رسنۍ — د اصلي موبایل اپ لارښود

دا پروژه د Flutter Native اپ ده؛ یوازې WebView نه ده. خپل موبایلي سکرینونه لري او د موجود ویب‌سایټ PHP/MySQL API کاروي. د اپ په پرانیستلو سره که حساب ته ننوتلی نه یې، نېغ د ننوتلو/نوم‌لیکنې پرده ښکاري؛ کور، کشف، خبرتیاوې او پیغامونه د ننوتلو وروسته پرانیستل کېږي.

## د اپ پېژندنه

- نوم: افغان رسنۍ
- Android package / iOS bundle ID: `com.afghanrasanay.app`
- API: `https://afghanrasanay.kesug.com/api.php`
- تخنیک: Flutter
- د ژبې بشپړ ملاتړ: پښتو، دري او انګلیسي؛ پښتو/دري RTL او انګلیسي LTR
- د کلیزې درې بڼې: لمریز هجري، میلادي او قمري هجري

## په اپ کې شته برخې

- د ننوتلو، نوم‌لیکنې او د برېښنالیک کوډ تایید
- د پټنوم هېر شوی او د پټنوم بیا ټاکل
- د ننوتلو تر مخه یوازې د حساب پرانیستلو پرده؛ عامه فیډ ته بې له ننوتلو لاسرسی نشته
- د حساب لرونکو لپاره «ستاسو لپاره» او «تعقیبوونکي» فیډ
- پوسټ، تر څلورو انځورونو پورې اپلوډ او د انځور کمول
- لایک، بیاپوسټ، اقتباس، Bookmark او د پوسټ سمون/ړنګول
- تبصرې او د پوسټ تفصیل
- پروفایل، تعقیبول او د شخصي حساب Follow غوښتنې
- د خلکو، پوسټونو او هشتګونو لټون
- خبرتیاوې او شخصي پیغامونه
- امستنې، محرمیت، فعالې ناستې، بلاک/خاموشول
- د حساب تایید غوښتنه، تفصیلي وضاحت او د ادارې ځواب
- د ثبت پر مهال د زېږون نېټه او لږ تر لږه ۱۶ کلن شرط
- د محدود شوي حساب لپاره د بیاکتنې/Appeal غوښتنه او د اډمین ارزونه
- د حساب د جوړېدو نېټه، د تایید حالت/نېټه او د کارن نوم د بدلونونو شمېر
- د خوندي شوي څو حسابونو ترمنځ اوښتل، له هر حساب سره جلا سروري ناسته
- د Android او iPhone اصلي FCM/APNs Push خبرتیاوې؛ د خبرتیا پر ټک د اړوند پوسټ، پروفایل یا خبرو اترو پرانیستل.
- د FCM د تنظیم د نشتون یا ثبت د لنډمهاله ناکامۍ پر مهال د Android لپاره د WorkManager ۱۵ دقیقې fallback؛ DMs د Notifications ټب ته نه داخلوي.

## د سرور د Database مهاجرتونه

د تازه PHP API لپاره د لاندې مهاجرتونو اړتیا د پخوانیو اجرا شویو migration فایلونو له مخې وګورئ؛ هر فایل یوازې یو ځل، د backup وروسته اجرا کېږي:

- `database_migrations/06_appeals_dob_verification_details.sql`
- `database_migrations/07_account_metadata_calendar.sql`
- `database_migrations/08_sponsored_ads.sql`
- `database_migrations/09_push_devices.sql` (د FCM وسیلو د ثبت جدول؛ token په AES-256-GCM کوډ شوي ساتي)

یوازې هغه مهاجرت اجرا کړئ چې په Database کې مخکې نه وي اجرا شوی. د 06 او 07 مهاجرتونه د پخوانیو Appeal/Account معلوماتو لپاره دي؛ 08 د Sponsored Ads جدول جوړوي؛ 09 د Push وسیلو ثبتوي. د 09 تر اجرا مخکې د Database Backup واخلئ. نوی `api.php` د موجود ویب‌سایټ د `config.php` او پخوانیو uploads ځای نه نیسي.

## اصلي Push خبرتیاوې او د Android fallback

اپ لومړی د Firebase Cloud Messaging (FCM) له لارې اصلي Android/iOS Push کاروي. د FCM token د کارن له ننوتلو وروسته د همدې وسیلې له پېژند سره سرور ته ثبتېږي؛ په Android کې که Firebase تنظیم نه وي یا token ثبت نه شي، `flutter_local_notifications` او `workmanager` د ۱۵ دقیقې fallback په توګه د فعال حساب له `notificationPoll` مسیر څخه خبرتیاوې اخلي. د هر حساب CookieJar جلا او په Android Keystore/iOS Keychain خوندي زېرمه کې ساتل کېږي. پیغامونه د Notifications ټب او د هغه Badge ته نه داخلیږي؛ یوازې د Chats شمېر او د Status Bar خبرتیا تازه کوي. د پیغام لپاره د لېږونکي نوم، د پیغام اصلي Preview او د پروفایل انځور ښودل کېږي. د هر حساب د مخکې لیدل شويو خبرتیاوو پېژندونه جلا ساتل کېږي.

- د Android `POST_NOTIFICATIONS` اجازه د ننوتلو پر مهال غوښتل کېږي؛ د ورکولو لپاره یې کارن باید اجازه ومني.
- WorkManager د لږ تر لږه ۱۵ دقیقو دوره کاروي؛ Android د بیټرۍ، شبکې او سیسټم د مهال‌وېش له مخې خبرتیا ځنډولای شي.
- د Android له Settings څخه د اپ Force Stop کول د شالید کار تر هغې دروي چې اپ بیا پرانیستل شي.
- که Firebase/FCM تنظیم نه وي، Android fallback کار کوي؛ iOS Push د APNs Key او د Firebase Console اړوند تنظیماتو ته اړتیا لري.
- که د کارن د Messages Notifications امستنه بنده وي، د Status Bar شخصي پیغامونه هم نه ښکاره کېږي.
- د دې شالید خبرتیاوو لپاره جلا Database migration نشته؛ د حساب د معلوماتو لپاره د 07 کلیزې مهاجرت یوازې یو ځل اجرا کېږي.

## امنیت او Backend

اپ د ویب‌سایټ موجود حسابونه او ډیټابېس کاروي؛ جلا Database نه جوړوي. د هر حساب PHP HttpOnly session cookie په جلا `flutter_secure_storage` زېرمه کې ساتل کېږي؛ Android یې Android Keystore او iOS یې Keychain ته سپاري. د پخواني FileStorage cookie فایلونه یوازې د بریالي انتقال وروسته حذفېږي. هر POST د سرور له لارې د CSRF نښه اخلي. د ننوتلو پټنومونه نه ساتل کېږي.

د API URL د اړتیا په صورت کې د Build پر مهال بدلولی شئ:

```bash
flutter build apk --dart-define=API_BASE_URL=https://YOUR-DOMAIN/api.php
```

د ویب‌سایټ `config.php`، د Database پټنوم، ایمیل SMTP رمزونه او د Android لاسلیک کیلي دې Repository ته مه پورته کوئ.

## د FCM/Push د فعالولو خوندي تنظیم

د GitHub Actions → Repository Secrets کې د Firebase د اپ عام configuration ارزښتونه ثبت کړئ:
- `FIREBASE_API_KEY`
- `FIREBASE_APP_ID`
- `FIREBASE_MESSAGING_SENDER_ID`
- `FIREBASE_PROJECT_ID`
- `FIREBASE_STORAGE_BUCKET` (اختیاري)

د Google Service Account **شخصي key** د GitHub موبایل Build Secrets ته مه اچوئ. هغه یوازې د سرور د اصلي خصوصي `config.php` کې وساتئ او دا ثابتونه تنظیم کړئ:
- `FCM_PROJECT_ID`
- `FCM_SERVICE_ACCOUNT_JSON`
- `PUSH_TOKEN_ENCRYPTION_KEY` — د `openssl rand -hex 32` له لارې جلا ۶۴-hex secret جوړ کړئ.

سرور FCM tokenونه د AES-256-GCM ciphertext په بڼه ذخیره کوي؛ د خام token متن په ډیټابېس کې نه ساتي. د iPhone لپاره د Apple Developer APNs Authentication Key د Firebase Console ته پورته کول، APNs وړتیا او مناسب Provisioning اړین دي. تر دې تنظیماتو مخکې CI یوازې د کوډ Compile/Build تاییدوي، نه د حقیقي Push رسېدنه.

## GitHub Actions — Android APK

۱. د Repository `Actions` ټب خلاص کړئ.
۲. `Afghan Rasanay Mobile Builds` workflow وټاکئ.
۳. `Run workflow` ووهئ؛ د Android د ازموینې Build په اوتومات ډول اجرا کېږي.
۴. د شین نښان تر بشپړېدو وروسته Run خلاص کړئ.
۵. د `Artifacts` برخه کې `afghan-rasanay-android-debug` ښکته کړئ.
۶. ZIP خلاص کړئ او `app-debug.apk` په خپل Android موبایل کې نصب کړئ.

د Android debug APK یوازې د ازموینې لپاره دی. د Google Play لپاره باید خپل Upload Key جوړ او د GitHub Actions Secrets کې خوندي تنظیم کړئ؛ تر هغه وخته workflow د Play Store لپاره Release AAB نه جوړوي.

## د Android د رسمي لاسلیک کیلي

د Java `keytool` په وسیله د Upload Key جوړولو مثال:

```bash
keytool -genkeypair -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias afghan-rasanay
```

دا فایل په دوو خوندي ځایونو کې Backup کړئ. هېڅکله یې GitHub ته د عادي فایل په توګه مه پورته کوئ. د فایل Base64 متن او اړوند پټنومونه د Repository → Settings → Secrets and variables → Actions کې د لاندې نومونو سره وساتئ:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

کله چې دا Secrets موجود وي، workflow به لاسلیک شوی APK او AAB هم جوړ کړي. د کیلي له لاسه ورکول د راتلونکو اپډېټونو د خپرولو ستونزه جوړوي.

## iPhone / iOS

د workflow په `Run workflow` کې `build_ios` فعال کړئ. GitHub د macOS Runner له لارې د iOS بې‌لاسلیکه `Runner.app` جوړوي. دا فایل په عادي iPhone کې مستقیم نه نصبېږي. د TestFlight یا App Store لپاره Apple Developer حساب، Certificate، Provisioning Profile او د Xcode لاسلیک اړین دي.

## د کاروونکي له خوا اړین ازموینې

- په Android موبایل کې APK نصب او له موجود حساب سره ننوتل.
- نوی حساب جوړول او د ایمیل تایید کوډ ازمویل.
- پوسټ، عکس، لایک، بیاپوسټ، Bookmark او تبصره ازمویل.
- د دوو حسابونو ترمنځ تعقیب، خبرتیاوې او پیغامونه ازمویل.
- په ۳۶۰px موبایل کې RTL، رڼا/تیاره بڼه او اپ شا تڼۍ ازمویل.

## د Build او نصب یادونه

Android Debug APK او رسمي Release APK/AAB د GitHub Actions له لارې جوړېږي. Release APK د Android لپاره نصبېدونکی signed فایل دی؛ AAB د Google Play Console لپاره دی. د iPhone unsigned ZIP یوازې د Xcode/App Store لاسلیک شوي فایل بدیل نه دی او په عادي ډول مستقیم په iPhone کې نه نصبېږي.

## د Google Play رسمي Release Key

د پورته شوې کیلي فایل د PKCS#12 بڼه لري (د JKS بڼه نه ده). نو په GitHub Actions کې به د `upload-keystore.p12` په نوم وکارول شي او Workflow یې `storeType = pkcs12` سره پرانیزي.

### ۱) د کیلي Alias په خپل موبایل کې معلومول

۱. د Termux رسمي اپ د F-Droid له پاڼې نصب کړئ: https://f-droid.org/packages/com.termux/
۲. Termux خلاص کړئ او دا ولیکئ:

```bash
termux-setup-storage
pkg update
pkg install openjdk-21
```

۳. د `afghan-rasanay-upload-keystore.p12` فایل د موبایل Download فولډر ته ښکته کړئ.
۴. دا کمانډ وچلوئ:

```bash
keytool -list -v -storetype PKCS12 -keystore ~/storage/downloads/afghan-rasanay-upload-keystore.p12
```

۵. خپل د keystore پټنوم په Termux کې ولیکئ؛ پټنوم دلته یا په GitHub کوډ کې مه لیکئ.
۶. د پایلې له منځه یوازې `Alias name`، `Entry type`، `Public Key Algorithm` او `Key Size` وګورئ. د Play upload key باید RSA 2048-bit یا تر هغه لوړ وي. د Entry type باید `PrivateKeyEntry` وي.

### ۲) د GitHub Actions خوندي Secrets

۱. Repository خلاص کړئ: https://github.com/Habibatash/afghan_rasanay
۲. `Settings → Secrets and variables → Actions` ته لاړ شئ.
۳. `New repository secret` ووهئ او لاندې څلور Secretونه جلا جلا جوړ کړئ:

| Secret نوم | ارزښت |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | د `afghan-rasanay-upload-keystore-base64.txt` ټول یو-کرښیز متن |
| `ANDROID_KEYSTORE_PASSWORD` | د PKCS#12 فایل پټنوم |
| `ANDROID_KEY_ALIAS` | اختیاري؛ Workflow یې پخپله لټوي |
| `ANDROID_KEY_PASSWORD` | اختیاري؛ که د کیلي پټنوم له Store پټنومه جلا وي |

د Play لاسلیک لپاره یوازې لومړي دوه Secretونه حتمي دي. Workflow د `keytool` له لارې Alias او د `PrivateKeyEntry` شتون پخپله ګوري. که د کیلي پټنوم له PKCS#12 فایل پټنومه جلا وي، درېیم اړین اختیاري Secret `ANDROID_KEY_PASSWORD` هم ثبت کړئ؛ که Alias اتومات پیدا نه شو، `ANDROID_KEY_ALIAS` هم ثبت کړئ.

په ډېرو عادي PKCS#12 فایلونو کې د keystore او شخصي کیلي پټنوم یو شان وي؛ Workflow همدا ډیفالټ کاروي.

**مهم:** د `.p12` فایل، Base64 متن، پټنومونه او Secretونه هېڅکله په GitHub Repository کې د عادي فایل په توګه مه Commit کوئ. یوازې د Actions Secrets برخه وکاروئ. د کیلي دوه خوندي Backupونه په جلا ځایونو کې وساتئ.

### ۳) د AAB جوړول او Play App Signing

کله چې څلور Secrets سم ثبت شي، په `main` کې د موبایل فایلونو د بدلون یا د `Actions → Afghan Rasanay Mobile Builds → Run workflow` له لارې نوی Build وچلوئ. Workflow لومړی د PKCS#12 پټنوم او Alias ګوري؛ بیا Release APK او `app-release.aab` جوړوي.

نوی اپ د Google Play د ۲۰۲۶ شرط لپاره `targetSdk = 36` (Android 16) کاروي. د Play Console لومړی Upload د `app-release.aab` فایل وي. د نوي اپ لپاره د Play App Signing فعالول غوره کړئ، څو Google د کاروونکو لپاره وروستۍ نسخه په خپل app-signing key لاسلیک کړي؛ ستاسو شخصي کیلي upload key پاتې کېږي.

د GitHub Secrets ارزښتونه هېڅکله د ChatGPT پیغام، Screenshot، Issue یا عام Repository له لارې مه شریکوئ.
