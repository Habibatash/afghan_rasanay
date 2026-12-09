# افغان رسنۍ — د موبایل اصلي اپ

دا Repository د افغان رسنۍ د Flutter Native Android او iPhone اپ سرچینه ده. دا د ویب‌سایټ WebView پوښ نه دی.

## د اپ پېژندنه
- نوم: افغان رسنۍ
- Android package / iOS bundle ID: `com.afghanrasanay.app`
- Backend API: `https://afghanrasanay.kesug.com/api.php`
- د Flutter سرچینه او پښتو لارښود: د `mobile/` فولډر کې

## د Android ازموینه
۱. د GitHub د `Actions` ټب خلاص کړئ.
۲. د `Afghan Rasanay Mobile Builds` workflow وروستی Run خلاص کړئ.
۳. د بریالي Run په پای کې د `afghan-rasanay-android-debug` Artifact ښکته کړئ.
۴. ZIP خلاص او `app-debug.apk` په Android موبایل کې نصب کړئ.

## د iPhone جوړول
په workflow کې `Run workflow` ووهئ او `build_ios` فعال کړئ. جوړېدونکی iOS فایل unsigned دی؛ د TestFlight یا App Store لپاره Apple Developer حساب، Certificate او Provisioning Profile ته اړتیا ده.

## امنیت
`config.php`، د Database/SMTP رمزونه، Android keystore، Apple certificates او provisioning profiles مه Commit کوئ. د Android رسمي Release AAB یوازې وروسته له دې جوړېږي چې د لاسلیک کیلي د GitHub Actions Secrets کې خوندي تنظیم شي.

د پوره پښتو Build او نصب لارښود: [mobile/README_PASHTU.md](mobile/README_PASHTU.md)
