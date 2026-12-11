# د افغان رسنۍ — د Web/Backend لومړۍ برخه

دا سند د `api.php`، `index.html` او Migration 10 د تطبیق لنډیز دی. د بشپړ نصب وړ Web/Backend بسته د دې خبرو له فایل ضمیمې څخه ترلاسه کړئ.

## د Email کوډونه
`sendSignupCode`، `sendEmailCode` او `forgotPassword` د یو شان authenticated PHPMailer SMTP لېږونکي له لارې کوډ استوي. د SMTP ناکامي د HTTP 503 او پاک شوي خطا پیغام سره بېرته ستنېږي؛ د SMTP پاسورډ په ځواب کې نه ښودل کېږي.

## Video او Reels
د سرور اعظمي موده `MAX_VIDEO_SECONDS = 60` ده. یوازې MP4/MOV، د سرور د MP4/MOV metadata له لارې د مودې تصدیق، او د `reels` لوستلو API شته. د Migration 10 کالمونه د ویډیو مسیر او موده ساتي.

## Admin Reports
د راپور ریکارډ د هدف پوسټ متن، د هدف پروفایل او پوسټ مستقیم URL، او که د جعلي حساب راپور وي د نقل شوي کارن پروفایل URL برابروي.

## Web parity
Web UI کې Blue/Gold/Gray، سازمان/کارکوونکي/ویاند badges، څو حسابونه او جلا ناستې، د پروفایل د cover/avatar/about، پنځه Settings برخې، Forgot Password، د خپل پوسټ ⋮-مینو Boost (۵۰۰ افغانۍ/میاشت)، Video/Reels، یوازې د Feed سر ته تازه کول، او پراخ Admin Panel شامل دي.

## د Migration ترتیب
1. د Database Backup واخلئ.
2. Migration 01 تر 09 (یوازې هغه چې مخکې نه وي اجرا شوي) د پروژې د موجود ترتیب مطابق یو ځل اجرا کړئ.
3. `database_migrations/10_web_video_calendar.sql` یو ځل اجرا کړئ.
4. `SCHEMA_REFERENCE_ONLY.sql` مه اجرا کوئ؛ دا یوازې مرجع ده.

## د ازموینې حدود
PHP syntax، JavaScript syntax، Static feature checks او ZIP integrity په محلي بسته کې تایید شوي. ژوندی SMTP، د MySQL migration تطبیق او InfinityFree deployment په دې چاپېریال کې نه دي ازمویل شوي.
