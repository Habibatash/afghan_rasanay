# افغان رسنۍ — د اصلي موبایل اپ لارښود

دا پروژه د Flutter Native اپ ده؛ یوازې WebView نه ده. خپل موبایلي سکرینونه لري او د موجود ویب‌سایټ PHP/MySQL API کاروي. د اپ په پرانیستلو سره که حساب ته ننوتلی نه یې، نېغ د ننوتلو/نوم‌لیکنې پرده ښکاري؛ کور، کشف، خبرتیاوې او پیغامونه د ننوتلو وروسته پرانیستل کېږي.

## د اپ پېژندنه

- نوم: افغان رسنۍ
- Android package / iOS bundle ID: `com.afghanrasanay.app`
- API: `https://afghanrasanay.kesug.com/api.php`
- تخنیک: Flutter
- ژبې: پښتو RTL، دري RTL او انګلیسي LTR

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
- د حساب تایید غوښتنه، د معلوماتو Export او د حساب حذفول

## امنیت او Backend

اپ د ویب‌سایټ موجود حسابونه او ډیټابېس کاروي؛ جلا Database نه جوړوي. د PHP HttpOnly session cookie د موبایل په cookie jar کې ساتل کېږي. هر POST د سرور له لارې د CSRF نښه اخلي. د ننوتلو ټوکن په localStorage یا SharedPreferences کې نه ساتل کېږي.

د API URL د اړتیا په صورت کې د Build پر مهال بدلولی شئ:

```bash
flutter build apk --dart-define=API_BASE_URL=https://YOUR-DOMAIN/api.php
```

د ویب‌سایټ `config.php`، د Database پټنوم، ایمیل SMTP رمزونه او د Android لاسلیک کیلي دې Repository ته مه پورته کوئ.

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

## د ازموینې محدودیت

په دې کاري چاپېریال کې Flutter SDK، Android SDK او Xcode نصب نه دي. له همدې امله محلي APK یا iOS App نه دی جوړ شوی. GitHub Actions به د Dart format، Flutter analyze، ازموینې او Build پایله ورکړي. تر هغه چې workflow شین نه وي، اپ بشپړ جوړ شوی مه ګڼئ.
