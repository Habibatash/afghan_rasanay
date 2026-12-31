import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material show Text;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';

import 'disk_image_cache.dart';

final ValueNotifier<int> nawaVisiblePollCardCount = ValueNotifier<int>(0);

class AppCalendar {
  AppCalendar._();
  static final ValueNotifier<String> notifier =
      ValueNotifier<String>('gregorian');
  static String get current => notifier.value;
  static void set(String value) {
    notifier.value = const {'shamsi', 'gregorian', 'qamari'}.contains(value)
        ? value
        : 'gregorian';
  }
}

class AppLanguage {
  AppLanguage._();
  static final ValueNotifier<String> notifier = ValueNotifier<String>('ps');
  static bool selectedBeforeLogin = false;
  static String get current => notifier.value;
  static TextDirection get direction =>
      current == 'en' ? TextDirection.ltr : TextDirection.rtl;

  static void set(String language, {bool userInitiated = false}) {
    final normalized = language == 'prs' ? 'fa' : language;
    notifier.value = const {'ps', 'fa', 'en', 'ar', 'ur'}.contains(normalized) ? normalized : 'ps';
    if (userInitiated) selectedBeforeLogin = true;
  }
}

const Map<String, Map<String, String>> _translations = {
  'Theme': {'ps': 'د رنګ بڼه', 'fa': 'حالت رنگ', 'en': 'Theme', 'ar': 'المظهر', 'ur': 'تھیم'},
  'Light': {'ps': 'روښانه', 'fa': 'روشن', 'en': 'Light', 'ar': 'فاتح', 'ur': 'لائٹ'},
  'Dim': {'ps': 'خړ تیاره (Dim)', 'fa': 'تیره ملایم (Dim)', 'en': 'Dim', 'ar': 'داكن خافت', 'ur': 'مدھم'},
  'Lights Out': {'ps': 'بشپړ تور (OLED)', 'fa': 'سیاه کامل (OLED)', 'en': 'Lights Out (OLED)', 'ar': 'أسود كامل (OLED)', 'ur': 'مکمل سیاہ (OLED)'},
  'Auto (system)': {'ps': 'د وسیلې له مخې', 'fa': 'بر اساس دستگاه', 'en': 'Auto (system)', 'ar': 'حسب الجهاز', 'ur': 'سسٹم کے مطابق'},
  'Community Notes': {'ps': 'د ټولنې یادونې', 'fa': 'یادداشت‌های جامعه', 'en': 'Community Notes', 'ar': 'ملاحظات المجتمع', 'ur': 'کمیونٹی نوٹس'},
  'کسان ټګ کړئ': {'ps': 'کسان ټګ کړئ', 'fa': 'افراد را برچسب بزنید', 'en': 'Tag people', 'ar': 'وضع علامة على الأشخاص', 'ur': 'لوگوں کو ٹیگ کریں'},
  'ټګ شوي کسان': {'ps': 'ټګ شوي کسان', 'fa': 'افراد برچسب‌خورده', 'en': 'Tagged people', 'ar': 'الأشخاص المشار إليهم', 'ur': 'ٹیگ کیے گئے لوگ'},

  'Readers added context': {'ps': 'لوستونکو اضافي معلومات ورزیات کړي', 'fa': 'خوانندگان اطلاعات تکمیلی افزوده‌اند', 'en': 'Readers added context', 'ar': 'أضاف القراء سياقاً إضافياً', 'ur': 'قارئین نے اضافی سیاق و سباق شامل کیا'},
  'Community notes help add context to a post. Include links or sources in your note.': {'ps': 'یادونې د پوسټ په اړه نور وضاحت برابروي؛ په خپل متن کې سرچینې او لینکونه هم ولیکئ.', 'fa': 'یادداشت‌ها به روشن‌شدن زمینهٔ پست کمک می‌کنند؛ منابع و پیوندها را نیز ذکر کنید.', 'en': 'Community notes add context to a post. Include sources and links in your note.', 'ar': 'تضيف الملاحظات سياقاً للمنشور؛ أدرج المصادر والروابط في ملاحظتك.', 'ur': 'کمیونٹی نوٹس پوسٹ کا سیاق واضح کرتے ہیں؛ اپنے نوٹ میں ذرائع اور روابط شامل کریں۔'},
  'No notes yet.': {'ps': 'تر اوسه یادونه نشته.', 'fa': 'هنوز یادداشتی ثبت نشده است.', 'en': 'No notes yet.', 'ar': 'لا توجد ملاحظات بعد.', 'ur': 'ابھی کوئی نوٹ موجود نہیں۔'},
  'No jobs yet': {'ps': 'لا دنده نشته.', 'fa': 'هنوز هیچ شغلی وجود ندارد.', 'en': 'No jobs yet', 'ar': 'لا توجد وظائف بعد.', 'ur': 'ابھی کوئی ملازمت نہیں ہے۔'},
  'Write a Community Note with a source': {'ps': 'یادونه ولیکئ او سرچینه هم ورسره ورکړئ…', 'fa': 'یادداشت را همراه با منبع بنویسید…', 'en': 'Write a Community Note and include a source…', 'ar': 'اكتب ملاحظة مجتمعية وأرفق مصدراً…', 'ur': 'کمیونٹی نوٹ لکھیں اور ماخذ بھی شامل کریں…'},
  'Helpful': {'ps': 'ګټور', 'fa': 'مفید', 'en': 'Helpful', 'ar': 'مفيد', 'ur': 'مفید'},
  'Not helpful': {'ps': 'غیرګټور', 'fa': 'غیرمفید', 'en': 'Not helpful', 'ar': 'غير مفيد', 'ur': 'غیر مفید'},
  'Submit note': {'ps': 'یادونه ولېږئ', 'fa': 'ارسال یادداشت', 'en': 'Submit note', 'ar': 'إرسال الملاحظة', 'ur': 'نوٹ جمع کریں'},
  'This note must be at least 10 characters.': {'ps': 'یادونه باید لږ تر لږه ۱۰ توري ولري.', 'fa': 'یادداشت باید دست‌کم ۱۰ نویسه داشته باشد.', 'en': 'A note must be at least 10 characters.', 'ar': 'يجب ألا تقل الملاحظة عن 10 أحرف.', 'ur': 'نوٹ کم از کم 10 حروف کا ہونا چاہیے۔'},
  "دنده خپره کړئ": {"en":"Post a job","fa":"انتشار فرصت شغلی","ar":"نشر وظيفة","ur":"ملازمت پوسٹ کریں"},
  "د دندې عنوان": {"en":"Job title","fa":"عنوان شغل","ar":"المسمى الوظيفي","ur":"ملازمت کا عنوان"},
  "د دندې تشریح": {"en":"Job description","fa":"شرح شغل","ar":"وصف الوظيفة","ur":"ملازمت کی تفصیل"},
  "د کار ډول": {"en":"Employment type","fa":"نوع همکاری","ar":"نوع العمل","ur":"ملازمت کی قسم"},
  "بشپړ وخت": {"en":"Full time","fa":"تمام‌وقت","ar":"دوام كامل","ur":"کل وقتی"},
  "نیمه ورځ": {"en":"Part time","fa":"پاره‌وقت","ar":"دوام جزئي","ur":"جز وقتی"},
  "قراردادي": {"en":"Contract","fa":"قراردادی","ar":"عقد","ur":"معاہدہ"},
  "انټرنشپ": {"en":"Internship","fa":"کارآموزی","ar":"تدريب","ur":"انٹرن شپ"},
  "لرې کار": {"en":"Remote","fa":"دورکاری","ar":"عن بُعد","ur":"ریموٹ"},
  "د غوښتنلیک لینک (اختیاري)": {"en":"Application URL (optional)","fa":"پیوند درخواست (اختیاری)","ar":"رابط التقديم (اختياري)","ur":"درخواست کا لنک (اختیاری)"},
  "دنده خپره شوه": {"en":"Job posted","fa":"فرصت شغلی منتشر شد","ar":"تم نشر الوظيفة","ur":"ملازمت پوسٹ ہوگئی"},
  "دنده حذف کړئ؟": {"en":"Delete job?","fa":"فرصت شغلی حذف شود؟","ar":"حذف الوظيفة؟","ur":"ملازمت حذف کریں؟"},
  "هر څوک ځواب ورکولی شي": {"en":"Everyone","fa":"همه","ar":"الجميع","ur":"ہر کوئی"},
  "هغه حسابونه چې تعقیبوم": {"en":"Accounts you follow","fa":"حساب‌هایی که دنبال می‌کنید","ar":"الحسابات التي تتابعها","ur":"وہ اکاؤنٹس جنہیں آپ فالو کرتے ہیں"},
  "یوازې یاد شوي حسابونه": {"en":"Mentioned only","fa":"فقط افراد اشاره‌شده","ar":"المشار إليهم فقط","ur":"صرف مینشن کیے گئے"},
  "د ځواب اجازه": {"en":"Reply controls","fa":"محدودیت پاسخ","ar":"ضوابط الرد","ur":"جواب کے اختیارات"},
  "خبرونه او عامه معلومات": {"en":"News & public information","fa":"خبرها و اطلاعات عمومی","ar":"الأخبار والمعلومات العامة","ur":"خبریں اور عوامی معلومات"},
  "زده کړه او ټکنالوژي": {"en":"Learning & technology","fa":"آموزش و فناوری","ar":"التعلم والتقنية","ur":"تعلیم اور ٹیکنالوجی"},
  "ورزش": {"en":"Sports","fa":"ورزش","ar":"الرياضة","ur":"کھیل"},
  "ادب او کلتور": {"en":"Literature & culture","fa":"ادب و فرهنگ","ar":"الأدب والثقافة","ur":"ادب اور ثقافت"},
  "د پیل تعقیب لېست": {"en":"Starter Pack","fa":"بسته شروع","ar":"حزمة البداية","ur":"اسٹارٹر پیک"},
  "د پیل تعقیب لېستونه": {"en":"Starter Packs","fa":"بسته‌های شروع","ar":"حزم البداية","ur":"اسٹارٹر پیک"},
  "ټول تعقیب کړئ": {"en":"Follow all","fa":"دنبال‌کردن همه","ar":"متابعة الكل","ur":"سب کو فالو کریں"},
  "حسابونه تعقیب شول": {"en":"accounts followed","fa":"حساب دنبال شد","ar":"حسابات تمت متابعتها","ur":"اکاؤنٹس فالو ہوئے"},
  "وړاندیز شوي حسابونه": {"en":"suggested accounts","fa":"حساب پیشنهادی","ar":"حسابات مقترحة","ur":"تجویز کردہ اکاؤنٹس"},
  "پټ شوي پوسټونه ښکاره کول": {"en":"Reveal hidden posts","fa":"نمایش پست‌های پنهان‌شده","ar":"إظهار المنشورات المخفية","ur":"پوشیدہ پوسٹس دکھائیں"},
  "پټ پوسټونه بېرته پټ کړئ": {"en":"Hide muted posts again","fa":"پنهان‌کردن دوباره پست‌ها","ar":"إخفاء المنشورات المكتومة مجددًا","ur":"خاموش پوسٹس دوبارہ چھپائیں"},
  "د AI لخوا جوړ شوی": {"en":"AI-generated","fa":"تولیدشده با هوش مصنوعی","ar":"مولّد بالذكاء الاصطناعي","ur":"مصنوعی ذہانت سے تیار کردہ"},
  "د اصلي جوړوونکي کریډیټ": {"en":"Original creator","fa":"سازنده اصلی","ar":"المنشئ الأصلي","ur":"اصل تخلیق کار"},
  "فعال تعقیبوونکي (۲۴ ساعته)": {"en":"Active followers (24h)","fa":"دنبال‌کنندگان فعال (۲۴ ساعت)","ar":"المتابعون النشطون (24 ساعة)","ur":"فعال فالوورز (24 گھنٹے)"},
  "دندې": {"en":"Jobs","fa":"فرصت‌های شغلی","ar":"الوظائف","ur":"ملازمتیں"},
  "د غوښتنلیک لینک پرانیزئ": {"en":"Open application link","fa":"باز کردن پیوند درخواست","ar":"فتح رابط التقديم","ur":"درخواست کا لنک کھولیں"},
  "تایید شوي": {"en":"Verified","fa":"تأییدشده","ar":"موثّقون","ur":"تصدیق شدہ"},
  "یادونې": {"en":"Mentions","fa":"اشاره‌ها","ar":"الإشارات","ur":"تذکرے"},
  "لومړیتوب": {"en":"Priority","fa":"اولویت","ar":"الأولوية","ur":"ترجیح"},
  "دا ځواب پټ شوی دی": {"en":"This reply is hidden.","fa":"این پاسخ پنهان شده است","ar":"هذا الرد مخفي","ur":"یہ جواب پوشیدہ ہے"},
  "ځواب ښکاره کړئ": {"en":"Reveal reply","fa":"نمایش پاسخ","ar":"إظهار الرد","ur":"جواب دکھائیں"},
  "ځواب پټول": {"en":"Hide reply","fa":"پنهان‌کردن پاسخ","ar":"إخفاء الرد","ur":"جواب چھپائیں"},
  'خبرتیاوې او اجازې': {
    'en': 'Notifications & permissions',
    'fa': 'اعلان‌ها و مجوزها',
  },
  'مایکروفون': {
    'en': 'Microphone',
    'fa': 'میکروفون',
  },
  'د خبرتیاوو، کمرې او مایکروفون د اجازو ژوندی حالت.': {
    'en': 'Live status for notifications, camera, and microphone permissions.',
    'fa': 'وضعیت زنده مجوزهای اعلان، دوربین و میکروفون.',
  },
  'اجازه فعاله ده': {
    'en': 'Allowed',
    'fa': 'مجاز',
  },
  'اجازه نشته': {
    'en': 'Not allowed',
    'fa': 'مجاز نیست',
  },
  'حالت معلوم نه شو': {
    'en': 'Status unavailable',
    'fa': 'وضعیت در دسترس نیست',
  },
  'ټولې اجازې فعالې کړئ': {
    'en': 'Enable all permissions',
    'fa': 'فعال‌سازی همه مجوزها',
  },
  'اجازه ورنه کړل شوه.': {
    'en': 'Permission was not granted.',
    'fa': 'مجوز داده نشد.',
  },
  'د اجازې حالت معلوم نه شو.': {
    'en': 'Could not check permission status.',
    'fa': 'بررسی وضعیت مجوز ممکن نشد.',
  },
  'اجازې ته اړتیا ده': {
    'en': 'Permission required',
    'fa': 'مجوز لازم است',
  },
  'دا اجازه بنده ده. د موبایل امستنې پرانیزئ او اجازه فعاله کړئ.': {
    'en': 'This permission is blocked. Open Android app settings and allow it.',
    'fa': 'این مجوز مسدود شده است. تنظیمات برنامه را باز و آن را فعال کنید.',
  },
  'امستنو ته لاړ شئ': {
    'en': 'Open settings',
    'fa': 'رفتن به تنظیمات',
  },
  'خبرتیاوې فعالې کړئ': {
    'en': 'Enable Notifications',
    'fa': 'فعال‌سازی اعلان‌ها',
    'ar': 'تفعيل الإشعارات',
    'ur': 'اطلاعاتی نوٹیفکیشن فعال کریں',
  },
  'ایا غواړئ د پیغامونو، لایکونو او ځوابونو خبرتیاوې ترلاسه کړئ؟': {
    'en': 'Would you like to receive notifications for messages, likes, and replies?',
    'fa': 'آیا می‌خواهید اعلان‌های پیام‌ها، پسندها و پاسخ‌ها را دریافت کنید؟',
    'ar': 'هل ترغب في تلقي إشعارات الرسائل والإعجابات والردود؟',
    'ur': 'کیا آپ پیغامات، لائکس اور جوابات کی اطلاعات موصول کرنا چاہتے ہیں؟',
  },
  'فعاله یې کړئ': {
    'en': 'Enable',
    'fa': 'فعال کردن',
    'ar': 'تفعيل',
    'ur': 'فعال کریں',
  },
  'وروسته': {
    'en': 'Later',
    'fa': 'بعداً',
    'ar': 'لاحقًا',
    'ur': 'بعد میں',
  },
  'خبرتیاوې فعالې شوې.': {
    'en': 'Notifications enabled.',
    'fa': 'اعلان‌ها فعال شدند.',
    'ar': 'تم تفعيل الإشعارات.',
    'ur': 'اطلاعات فعال ہو گئیں۔',
  },
  'خبرتیاوې فعالې نه شوې.': {
    'en': 'Notifications were not enabled.',
    'fa': 'اعلان‌ها فعال نشدند.',
    'ar': 'لم يتم تفعيل الإشعارات.',
    'ur': 'اطلاعات فعال نہیں ہوئیں۔',
  },
  'د ځای نوم ولیکئ': {'en': 'Enter a location name'},
  'پر انځور متن ولیکئ': {'en': 'Enter text on the image'},
  'بدیل متن — د لاسرسي لپاره د انځور تشریح': {'en': 'Alt text — describe the image for accessibility'},
  'انتخاب': {'en': 'Option'},
  'انتخاب لرې کول': {'en': 'Remove option'},
  'د نظرپوښتنې موده': {'en': 'Poll duration'},
  'بل پوسټ اضافه کړئ...': {'en': 'Add another post...'},
  'ویډیو': {'en': 'Video'},
  'خلک ولټوئ': {'en': 'Search people'},
  'د ګروپ نوم': {'en': 'Group name'},
  'د غړو کارن نومونه': {'en': 'Member usernames'},
  '@user1، @user2': {'en': '@user1, @user2'},
  'د غړو کارن نومونه په کامه سره جلا کړئ.': {'en': 'Separate member usernames with commas.'},
  'د هېوادونو لټون': {'en': 'Search countries'},
  'د انجمن اصول ولیکئ': {'en': 'Write community rules'},
  'ګډونوال ولټوئ': {'en': 'Search participants'},
  'د ګډونوال اداره': {'en': 'Manage participant'},
  'خبرو خونه بېرته پرانیستل': {'en': 'Reopen room'},
  'د خبرو خونه موضوع ولیکئ...': {'en': 'Enter a room topic...'},
  'د ګډونوال رول بدلول': {'en': 'Change participant role'},
  'ژوندۍ خونې ولټوئ': {'en': 'Search live rooms'},
  'کلمه باید تر ۸۰ تورو لنډه وي.': {'en': 'A word must be 80 characters or fewer.'},
  'بدلون خوندي نه شو: ': {'en': 'Could not save the change: '},
  'هغه کلمې یا عبارتونه ولیکئ چې نه غواړئ د کور په Feed کې یې پوسټونه ووینئ.': {'en': 'Add words or phrases whose posts you do not want to see in your home feed.'},
  'نوې کلمه یا عبارت': {'en': 'New word or phrase'},
  'کلمه اضافه کړئ': {'en': 'Add word'},
  'تر اوسه مو کومه کلمه نه ده خاموشه کړې.': {'en': 'You have not muted any words yet.'},
  'له لېسته لرې کول': {'en': 'Remove from list'},
  'دا لېست یوازې په همدې وسیله او د همدې حساب لپاره خوندي کېږي.': {'en': 'This list is saved only on this device and for this account.'},
  'دا د دواړو لورو د کیلي د پېژند نښې دي. د بل لوري سره یې له بلې خوندي لارې پرتله کړئ.': {'en': 'These are both parties’ key fingerprints. Compare them with the other person using a separate secure channel.'},
  'LIVE': {'ps': 'ژوندۍ', 'en': 'LIVE'},
  'Live': {'ps': 'ژوندۍ', 'en': 'Live'},
  '👥 لوستونکو اضافي معلومات ورزیات کړي': {'en': '👥 Readers added extra context'},
  'نن': {'en': 'Today'},
  'رایې': {'en': 'votes'},
  'پای ته رسېدلې': {'en': 'Closed'},
  'ستاسې رایه ثبت شوه': {'en': 'Your vote was submitted'},
  'د رایې ورکولو لپاره انتخاب وټاکئ': {'en': 'Choose an option to vote'},
  'د ګډون غوښتنې (': {'en': 'Join requests ('},
  'منع شوي غړي (': {'en': 'Banned members ('},
  'غړي (': {'en': 'Members ('},
  'مېلمانه / ګډونوال (': {'en': 'Guests / participants ('},
  'ژوندۍ • ': {'en': 'LIVE • '},
  'اورېدونکي': {'en': 'listeners'},
  'ویډیو د ۲:۲۰ او ۵۰ MB معیار ته چمتو کېږي... ': {'en': 'Preparing video for the 2:20 / 50 MB limit... '},
  'تعقیب کوونکي': {'en': 'Followers'},
  'تعقیب کوم': {'en': 'Follow'},
  'تایید شوي تعقیبوونکي': {'en': 'Verified followers'},
  'ګډ تعقیبوونکي': {'en': 'Followers you know'},
  'ورځې': {'en': 'days'},
  'پېژندپاڼه غوره شوه: ': {'en': 'ID card selected: '},
  'د پېژندپاڼې انځور پورته کړئ (اختیاري)': {'en': 'Upload an ID card image (optional)'},
  'عمودي بڼه': {'en': 'Portrait'},
  'افقي بڼه': {'en': 'Landscape'},
  'ستاسې حساب لنډمهاله ځنډول شوی دی': {'en': 'Your account is temporarily suspended'},
  'تاسې کولی شئ پوسټونه وګورئ، خو پوسټ کول، خوښول، تبصره او پیغام لېږل محدود دي.': {'en': 'You can view posts, but posting, liking, commenting, and messaging are restricted.'},
  'د بیاکتنې غوښتنه': {'en': 'Request a review'},
  'خلک ټګ کړئ': {'en': 'Tag people'},
  'بشپړ شو': {'en': 'Done'},
  'ټګ': {'en': 'Tag'},
  'نوم یا کارن نوم': {'en': 'Name or username'},
  'د ټګ کولو لپاره @ او نوم ولیکئ': {'en': 'Type @ and a name to tag someone'},
  'بېرته ګرځول': {'en': 'Undo'},
  'بیا راوستل': {'en': 'Redo'},
  'ویډیو پوسټ': {'en': 'Video post'},
  'انځوریز پوسټ': {'en': 'Image post'},
  'د نقل قول لپاره یو پوسټ وټاکئ': {'en': 'Select a post to quote'},
  'ستاسو پوسټونه': {'en': 'Your posts'},
  'انځور': {'en': 'Image'},
  'سپړنه': {'en': 'Explore'},
  'ګرم موضوعات': {'en': 'Trending topics'},
  'خبرونه': {'en': 'News'},
  'سپورت': {'en': 'Sports'},
  'سپانسر شوی له خوا د': {'en': 'Sponsored by'},
  'افغانستان خبرونه': {'en': 'Afghanistan news'},
  'کرکټ او سپورت': {'en': 'Cricket and sports'},
  'تخنیک او ساینس': {'en': 'Technology and science'},
  'تخنیک': {'en': 'Technology'},
  'په افغانستان کې ګرم موضوع': {'en': 'Trending in Afghanistan'},
  'نور وښایه': {'en': 'Show more'},
  'مننه، نظر مو ثبت شو.': {'en': 'Thank you. Your feedback has been submitted.'},
  'ځای وټاکئ': {'en': 'Choose a location'},
  'په زړه پورې کیسې او لنډیزونه وښایه': {'en': 'Show interesting stories and summaries'},
  'ځايي منځپانګه وښایه': {'en': 'Show local content'},
  'کله چې فعال وي، تاسو کولای شئ وګورئ چې ستاسو په شاوخوا کې اوس څه روان دي.': {'en': 'When enabled, you can see what is happening around you.'},
  'ځایونه وپلټئ': {'en': 'Explore places'},
  'د غوره خبرونو ویجټ زیات کړئ': {'en': 'Add the top stories widget'},
  'د سپړنې غوره خبرونه په خپله کور پاڼه کې وګورئ.': {'en': 'See top Explore stories on your home page.'},
  'د یوځای کېدو نېټه نشته': {'en': 'Join date unavailable'},
  'تایید شوی ایمیل': {'en': 'Verified email'},
  'تایید شوی ټیلیفون': {'en': 'Verified phone'},
  'د غیرفعالولو تایید': {'en': 'Confirm deactivation'},
  'په انځورونو کې نښه کول (Tagging)': {'en': 'Photo tagging'},
  'په حساب کې د ځای ښودل': {'en': 'Show location on profile'},
  'سیمه / قاره': {'en': 'Region / continent'},
  'د راپور لینک ناسم دی.': {'en': 'The report link is invalid.'},
  'لینک پرانیستل نه شو.': {'en': 'The link could not be opened.'},
  'د سرچ پاڼې اعلان خپرول': {'en': 'Publish a search-page ad'},
  'د اعلانوونکي نوم (مثلاً Webull)': {'en': 'Advertiser name (for example, Webull)'},
  'د اعلان سرلیک': {'en': 'Ad title'},
  'لنډ تفصیل': {'en': 'Short description'},
  'لینک (URL)': {'en': 'Link (URL)'},
  'د انځور لینک (ګوګل / بهرنی - اختیاري)': {'en': 'Image link (Google / external - optional)'},
  'د ویډیو لینک (ګوګل / بهرنی - اختیاري)': {'en': 'Video link (Google / external - optional)'},
  'انځور وټاکئ': {'en': 'Choose image'},
  'انځور وټاکل شو ✓': {'en': 'Image selected ✓'},
  'ویډیو وټاکئ': {'en': 'Choose video'},
  'ویډیو وټاکل شوه ✓': {'en': 'Video selected ✓'},
  'د سرچ اعلان خپور شو.': {'en': 'Search ad published.'},
  'اعلان خپور کړئ': {'en': 'Publish ad'},
  'خپاره شوي اعلانات': {'en': 'Published ads'},
  'تر اوسه د سرچ کوم اعلان نه دی خپور شوی.': {'en': 'No search ads have been published yet.'},
  'د پوسټونو راپورونه': {'en': 'Post reports'},
  'د پروفایلونو راپورونه': {'en': 'Profile reports'},
  'پوسټ ویډیو لري': {'en': 'Post contains a video'},
  'تشریح': {'en': 'Description'},
  'د لېست غړي': {'en': 'List members'},
  'له سر څخه لرې کول': {'en': 'Remove from top'},
  'تر اوسه انجمن نشته.': {'en': 'No communities yet.'},
  'د موبایل تنظیمات': {'en': 'Mobile settings'},
  'العربية': {'en': 'Arabic'},
  '2x · د قفل کولو لپاره لاندې کش کړئ': {'en': '2x · Swipe down to unlock'},
  'ستاسې د خوښې موضوعګانې': {'en': 'Your preferred topics'},
  'تر ۵ پورې موضوعګانې او ژبې وټاکئ ترڅو ستاسې فېډ هماغه ډول برابر شي.': {'en': 'Choose up to 5 topics and languages to personalize your feed.'},
  'د عکس انتخابونه': {'en': 'Photo options'},
  'ذخیره عکس / د وسیلې ګالري ته لېږل': {'en': 'Save image / send to device gallery'},
  'هم‌رسانی': {'en': 'Share'},
  'ټول ټاکل': {'en': 'Select all'},
  'ستاسې متن او ټاکل شوې رسنۍ په همدې وسیله کې خوندي کړو؟': {'en': 'Save your text and selected media on this device?'},
  'نه؛ پرېښودل': {'en': 'No, discard'},
  'مخاطب وټاکئ': {'en': 'Choose a recipient'},
  'اوسمهال ټولنه نشته.': {'en': 'No community is available right now.'},
  'څرخېدل': {'en': 'Rotate'},
  'رسم بېرته': {'en': 'Reset drawing'},
  'فلټرونه': {'en': 'Filters'},
  'سېپیا': {'en': 'Sepia'},
  'روښانتیا': {'en': 'Brightness'},
  'تضاد': {'en': 'Contrast'},
  'هیڅ شی مه له لاسه ورکوئ': {'en': 'Don\'t miss anything'},
  'د یوځای کېدو نېټه': {'en': 'Joined', 'fa': 'تاریخ پیوستن', 'ar': 'تاريخ الانضمام', 'ur': 'شمولیت کی تاریخ'},
  'له جوړوونکي ملاتړ کول': {'en': 'Support the creator'},
  'نورې خبرتیاوې ولټوئ': {'en': 'Find more notifications'},
  'ستاسې د کیلي نښه': {'en': 'Your key fingerprint'},
  'د مقابل لوري د کیلي نښه': {'en': 'Other person\'s key fingerprint'},
  'تر تایید وروسته به نوي پیغامونه کوډ شي؛ زاړه پیغامونه نه کوډ کېږي.': {'en': 'New messages will be encrypted after verification; older messages will not be encrypted.'},
  'غبرګون ❤️': {'en': 'React ❤️'},
  'د هغو کسانو خبرتیاوې بندول چې:': {'en': 'Mute notifications from:'},
  'خړ': {'ps': 'خړ', 'fa': 'خاکستری', 'en': 'Gray', 'ar': 'رمادي', 'ur': 'سرمئی'},
  'Boost': {'ps': 'وده', 'fa': 'بوست', 'en': 'Boost', 'ar': 'تعزيز', 'ur': 'بوسٹ'},
  'پلان وټاکئ': {'ps': 'پلان وټاکئ', 'fa': 'انتخاب طرح', 'en': 'Choose a plan', 'ar': 'اختر خطة', 'ur': 'پلان منتخب کریں'},
  'د پلان ځانګړنې': {'ps': 'د پلان ځانګړنې', 'fa': 'ویژگی‌های طرح', 'en': 'Plan features', 'ar': 'مزايا الخطة', 'ur': 'پلان کی خصوصیات'},
  'د پلان غوښتنه': {'ps': 'د پلان غوښتنه', 'fa': 'درخواست طرح', 'en': 'Request this plan', 'ar': 'طلب هذه الخطة', 'ur': 'اس پلان کی درخواست'},
  'موجوده محلي بیه': {'ps': 'موجوده محلي بیه', 'fa': 'قیمت محلی فعلی', 'en': 'Current local price', 'ar': 'السعر المحلي الحالي', 'ur': 'موجودہ مقامی قیمت'},
  '۰٪ سپما': {'ps': '۰٪ سپما', 'fa': '۰٪ صرفه‌جویی', 'en': '0% savings', 'ar': 'توفير ٠٪', 'ur': '۰٪ بچت'},
  'کلنی پلان نشته': {'ps': 'کلنی پلان نشته', 'fa': 'طرح سالانه ندارد', 'en': 'No annual plan', 'ar': 'لا توجد خطة سنوية', 'ur': 'سالانہ پلان دستیاب نہیں'},
  '۳۰ ورځې': {'ps': '۳۰ ورځې', 'fa': '۳۰ روز', 'en': '30 days', 'ar': '٣٠ يوماً', 'ur': '۳۰ دن'},
  'رسمي سازماني طلایي نښه': {'ps': 'رسمي سازماني طلایي نښه', 'fa': 'نشان طلایی رسمی سازمانی', 'en': 'Official organizational Gold badge', 'ar': 'شارة ذهبية مؤسسية رسمية', 'ur': 'سرکاری تنظیمی گولڈ بیج'},
  'تر ۲۵٬۰۰۰ تورو پوسټونه': {'ps': 'تر ۲۵٬۰۰۰ تورو پوسټونه', 'fa': 'پست تا ۲۵٬۰۰۰ نویسه', 'en': 'Posts up to 25,000 characters', 'ar': 'منشورات حتى ٢٥٬٠٠٠ حرف', 'ur': '۲۵٬۰۰۰ حروف تک پوسٹس'},
  'د ویډیو ډاونلوډ او لږ اعلانونه': {'ps': 'د ویډیو ډاونلوډ او لږ اعلانونه', 'fa': 'دانلود ویدیو و تبلیغات کمتر', 'en': 'Video downloads and fewer ads', 'ar': 'تنزيل الفيديو وإعلانات أقل', 'ur': 'ویڈیو ڈاؤن لوڈ اور کم اشتہارات'},
  'د سازمان وابسته غړي اداره کول': {'ps': 'د سازمان وابسته غړي اداره کول', 'fa': 'مدیریت اعضای وابسته سازمان', 'en': 'Manage affiliated organization members', 'ar': 'إدارة أعضاء المؤسسة المنتسبين', 'ur': 'تنظیم سے وابستہ اراکین کا انتظام'},
  'رسمي دولتي یا څو اړخیزه خړه نښه': {'ps': 'رسمي دولتي یا څو اړخیزه خړه نښه', 'fa': 'نشان خاکستری رسمی دولتی یا چندجانبه', 'en': 'Official government or multilateral Gray badge', 'ar': 'شارة رمادية حكومية أو متعددة الأطراف رسمية', 'ur': 'سرکاری یا کثیرالجہتی گرے بیج'},
  '۳۰ ورځې د پوسټ سپانسر': {'ps': '۳۰ ورځې د پوسټ سپانسر', 'fa': 'حمایت از پست به مدت ۳۰ روز', 'en': 'Promote a post for 30 days', 'ar': 'ترويج منشور لمدة ٣٠ يوماً', 'ur': '۳۰ دن کے لیے پوسٹ کی تشہیر'},
  'د افغانستان مخاطبین': {'ps': 'د افغانستان مخاطبین', 'fa': 'مخاطبان افغانستان', 'en': 'Audience in Afghanistan', 'ar': 'الجمهور في أفغانستان', 'ur': 'افغانستان کے سامعین'},
  'بانکي رسید او د ادارې لاسي تایید': {'ps': 'بانکي رسید او د ادارې لاسي تایید', 'fa': 'رسید بانکی و تأیید دستی اداره', 'en': 'Bank receipt and manual admin approval', 'ar': 'إيصال مصرفي وموافقة إدارية يدوية', 'ur': 'بینک رسید اور منتظم کی دستی منظوری'},
  'وړیا آبي نښه د ادارې له ارزونې وروسته': {'ps': 'وړیا آبي نښه د ادارې له ارزونې وروسته', 'fa': 'نشان آبی رایگان پس از بررسی اداره', 'en': 'Free Blue badge after admin review', 'ar': 'شارة زرقاء مجانية بعد مراجعة الإدارة', 'ur': 'انتظامیہ کے جائزے کے بعد مفت بلیو بیج'},
  'د پوسټ Boost د هر پوسټ له مېنو څخه غوښتل کېږي؛ رسید اپلوډ او د ادارې لاسي تایید اړین دي.': {'ps': 'د پوسټ Boost د هر پوسټ له مېنو څخه غوښتل کېږي؛ رسید اپلوډ او د ادارې لاسي تایید اړین دي.', 'fa': 'درخواست Boost هر پست از منوی همان پست انجام می‌شود؛ بارگذاری رسید و تأیید دستی اداره لازم است.', 'en': 'Request post Boost from that post’s menu; upload a receipt for manual admin approval.', 'ar': 'يُطلب تعزيز المنشور من قائمته؛ يلزم رفع الإيصال وموافقة الإدارة يدوياً.', 'ur': 'پوسٹ کے مینو سے Boost کی درخواست دیں؛ رسید اپ لوڈ کریں، منظوری منتظم دستی طور پر دے گا۔'},
  'د سیمې معلومات د حساب په ثبت شوو هېواد/سیمې معلوماتو ولاړ دي؛ ژوندی GPS یا دقیق کورنی ادرس نه ښيي.': {'ps': 'د سیمې معلومات د حساب په ثبت شوو هېواد/سیمې معلوماتو ولاړ دي؛ ژوندی GPS یا دقیق کورنی ادرس نه ښيي.', 'fa': 'اطلاعات منطقه بر اساس کشور یا منطقه ثبت‌شده در حساب است؛ موقعیت زنده GPS یا نشانی دقیق خانه نیست.', 'en': 'The region comes from the country or region saved on the account. It is not live GPS or an exact home address.', 'ar': 'تُحدَّد المنطقة من البلد أو المنطقة المحفوظة في الحساب، وليست موقع GPS مباشراً أو عنوان منزل دقيقاً.', 'ur': 'علاقہ اکاؤنٹ میں محفوظ ملک یا علاقے کی معلومات سے لیا جاتا ہے؛ یہ لائیو GPS یا گھر کا درست پتہ نہیں۔'},
  'Connected via': {'ps': 'وصل شوی د', 'fa': 'متصل از طریق', 'en': 'Connected via', 'ar': 'متصل عبر', 'ur': 'منسلک بذریعہ'},
  'Android': {'ps': 'Android', 'fa': 'اندروید', 'en': 'Android', 'ar': 'أندرويد', 'ur': 'اینڈرائیڈ'},
  'Web': {'ps': 'Web', 'fa': 'وب', 'en': 'Web', 'ar': 'الويب', 'ur': 'ویب'},
  'ناڅرګند': {'ps': 'ناڅرګند', 'fa': 'نامشخص', 'en': 'Unknown', 'ar': 'غير معروف', 'ur': 'نامعلوم'},
  'له سازمان سره تړلی حساب': {'ps': 'له سازمان سره تړلی حساب', 'fa': 'حساب وابسته به سازمان', 'en': 'Affiliated with organization', 'ar': 'مرتبط بالمؤسسة', 'ur': 'ادارے سے وابستہ اکاؤنٹ'},
  'خړ تایید': {'ps': 'خړ تایید', 'fa': 'تأیید خاکستری', 'en': 'Gray verification', 'ar': 'توثيق رمادي', 'ur': 'گرے تصدیق'},
  'د عامه هویت او مسلکي فعالیت شواهد د ادارې له خوا ارزول شوي.': {'ps': 'د عامه هویت او مسلکي فعالیت شواهد د ادارې له خوا ارزول شوي.', 'fa': 'شواهد هویت عمومی و فعالیت حرفه‌ای توسط اداره بررسی شده‌اند.', 'en': 'Public identity and professional-activity evidence was reviewed by the team.', 'ar': 'راجَع الفريق أدلة الهوية العامة والنشاط المهني.', 'ur': 'عوامی شناخت اور پیشہ ورانہ سرگرمی کے شواہد انتظامیہ نے جانچے ہیں۔'},
  'د سازمان د ثبت او د استازي اسناد ارزول شوي.': {'ps': 'د سازمان د ثبت او د استازي اسناد ارزول شوي.', 'fa': 'مدارک ثبت سازمان و نماینده بررسی شده‌اند.', 'en': 'The organization registration and representative documents were reviewed.', 'ar': 'تمت مراجعة تسجيل المؤسسة ووثائق ممثلها.', 'ur': 'ادارے کی رجسٹریشن اور نمائندے کی دستاویزات کا جائزہ لیا گیا۔'},
  'رسمي دولتي یا څو اړخیز حساب د ادارې له خوا تایید شوی.': {'ps': 'رسمي دولتي یا څو اړخیز حساب د ادارې له خوا تایید شوی.', 'fa': 'حساب رسمی دولتی یا چندجانبه توسط اداره تأیید شده است.', 'en': 'An official government or multilateral account reviewed by the team.', 'ar': 'حساب حكومي أو متعدد الأطراف رسمي راجعته الإدارة.', 'ur': 'سرکاری یا کثیرالجہتی اکاؤنٹ کی انتظامیہ نے تصدیق کی ہے۔'},
  'د هویت د تایید حالت': {'ps': 'د هویت د تایید حالت', 'fa': 'وضعیت تأیید هویت', 'en': 'ID verification status', 'ar': 'حالة التحقق من الهوية', 'ur': 'شناخت کی تصدیق کی حالت'},
  'د هویت تایید شوی نه دی': {'ps': 'د هویت تایید شوی نه دی', 'fa': 'هویت تأیید نشده است', 'en': 'ID not verified', 'ar': 'لم يتم التحقق من الهوية', 'ur': 'شناخت کی تصدیق نہیں ہوئی'},
  '۱٬۰۰۰ افغانۍ / میاشت': {'ps': '۱٬۰۰۰ افغانۍ / میاشت', 'fa': '۱٬۰۰۰ افغانی / ماه', 'en': 'AFN 1,000 / month', 'ar': '١٬٠٠٠ أفغاني / شهر', 'ur': '۱٬۰۰۰ افغانی / ماہ'},
  '۱۲٬۰۰۰ افغانۍ / کال': {'ps': '۱۲٬۰۰۰ افغانۍ / کال', 'fa': '۱۲٬۰۰۰ افغانی / سال', 'en': 'AFN 12,000 / year', 'ar': '١٢٬٠٠٠ أفغاني / سنة', 'ur': '۱۲٬۰۰۰ افغانی / سال'},
  '۶٬۰۰۰ افغانۍ / کال': {'ps': '۶٬۰۰۰ افغانۍ / کال', 'fa': '۶٬۰۰۰ افغانی / سال', 'en': 'AFN 6,000 / year', 'ar': '٦٬٠٠٠ أفغاني / سنة', 'ur': '۶٬۰۰۰ افغانی / سال'},
  '۱٬۰۰۰ افغانۍ / ۳۰ ورځې': {'ps': '۱٬۰۰۰ افغانۍ / ۳۰ ورځې', 'fa': '۱٬۰۰۰ افغانی / ۳۰ روز', 'en': 'AFN 1,000 / 30 days', 'ar': '١٬٠٠٠ أفغاني / ٣٠ يوماً', 'ur': '۱٬۰۰۰ افغانی / ۳۰ دن'},
  'د دې حساب په اړه': {'en': 'About this account', 'fa': 'درباره این حساب', 'ar': 'حول هذا الحساب', 'ur': 'اس اکاؤنٹ کے بارے میں'},
  'د حساب د شالید او تایید جزییات وګورئ': {'en': 'View account history and verification details', 'fa': 'مشاهده جزئیات پیشینه و تأیید حساب', 'ar': 'عرض سجل الحساب وتفاصيل التحقق', 'ur': 'اکاؤنٹ کی تاریخ اور تصدیق کی تفصیلات دیکھیں'},
  'حساب په دې هېواد کې مېشت دی': {'en': 'Account based in', 'fa': 'حساب در این کشور مستقر است', 'ar': 'الحساب مقره في', 'ur': 'اکاؤنٹ کا مرکز'},
  'دا هېواد د حساب د جوړېدو یا د کارن له خوا ورکړل شوي معلوماتو له مخې ښودل کېږي؛ دا د اوسني دقیق ځای یا کور پته نه ده.': {'en': 'This country is based on account or user-provided information. It is not a live location or a home address.', 'fa': 'این کشور بر اساس اطلاعات ثبت یا ارائه‌شده توسط کاربر نمایش داده می‌شود؛ مکان دقیق فعلی یا نشانی خانه نیست.', 'ar': 'تُعرض الدولة بناءً على معلومات الحساب أو ما يقدمه المستخدم. وليست موقعاً مباشراً أو عنوان منزل.', 'ur': 'ملک اکاؤنٹ یا صارف کی فراہم کردہ معلومات کے مطابق دکھایا جاتا ہے؛ یہ موجودہ لائیو مقام یا گھر کا پتہ نہیں۔'},
  'د حساب روڼتیا': {'en': 'Account transparency', 'fa': 'شفافیت حساب', 'ar': 'شفافية الحساب', 'ur': 'اکاؤنٹ کی شفافیت'},
  'اتومات حساب': {'en': 'Automated account', 'fa': 'حساب خودکار', 'ar': 'حساب آلي', 'ur': 'خودکار اکاؤنٹ'},
  'دا حساب د اتومات خپرونو یا مدیریتي فعالیتونو لپاره کارول کېږي.': {'en': 'This account is used for automated publishing or management activity.', 'fa': 'این حساب برای انتشار خودکار یا فعالیت‌های مدیریتی استفاده می‌شود.', 'ar': 'يُستخدم هذا الحساب للنشر الآلي أو لأغراض الإدارة.', 'ur': 'یہ اکاؤنٹ خودکار اشاعت یا انتظامی سرگرمی کے لیے استعمال ہوتا ہے۔'},
  'طنزي / مینه‌وال حساب': {'en': 'Parody / fan account', 'fa': 'حساب طنز / هواداری', 'ar': 'حساب ساخر / معجبين', 'ur': 'پیروڈی / مداح اکاؤنٹ'},
  'دا حساب طنزي، تفسیري یا د مینه‌والو له‌خوا چلېدونکی دی؛ له اصلي شخص یا ادارې سره یې مه ګډوئ.': {'en': 'This is a parody, commentary, or fan account. Do not confuse it with the person or organization it references.', 'fa': 'این حساب طنز، تفسیری یا هواداری است؛ آن را با شخص یا نهاد اصلی اشتباه نگیرید.', 'ar': 'هذا حساب ساخر أو تعليقي أو للمعجبين؛ لا تخلط بينه وبين الشخص أو المؤسسة الأصلية.', 'ur': 'یہ طنزیہ، تبصراتی یا مداحوں کا اکاؤنٹ ہے؛ اسے اصل شخص یا ادارے سے نہ ملائیں۔'},
  'د نوا کارکوونکي نښه یوازې د نوا کاري تړاو ښيي او رنګه تایید نه ورکوي.': {'en': 'The Nawa staff mark only shows a work relationship with Nawa; it is not a colored verification badge.', 'fa': 'نشان کارکن نوا فقط رابطه کاری با نوا را نشان می‌دهد و نشان تأیید رنگی نیست.', 'ar': 'شارة موظف نوا توضح الارتباط بالعمل مع نوا فقط، وليست شارة تحقق ملونة.', 'ur': 'نوا اسٹاف کا نشان صرف نوا کے ساتھ کام کا تعلق ظاہر کرتا ہے، رنگین تصدیقی نشان نہیں۔'},
  'سازماني تړاو د کار یا غړیتوب اړیکه ښيي؛ دا په خپله د شخصي هویت تایید نه دی.': {'en': 'An affiliation shows an organizational relationship; it is not personal verification.', 'fa': 'وابستگی سازمانی رابطه کاری یا عضویت را نشان می‌دهد؛ این به‌تنهایی تأیید هویت شخصی نیست.', 'ar': 'يوضح الانتساب علاقة العمل أو العضوية بالمؤسسة، ولا يعني تحققاً شخصياً.', 'ur': 'ادارے سے وابستگی ملازمت یا رکنیت کا تعلق ظاہر کرتی ہے؛ یہ ذاتی تصدیق نہیں۔'},
  'د نوا ځانګړنې د ټولو فعالو حسابونو لپاره دي.': {'en': 'Nawa features are available to every active account.', 'fa': 'ویژگی‌های نوا برای همه حساب‌های فعال در دسترس است.', 'ar': 'ميزات نوا متاحة لجميع الحسابات النشطة.', 'ur': 'نوا کی خصوصیات تمام فعال اکاؤنٹس کے لیے دستیاب ہیں۔'},
  'ټول فعال حسابونه ځوابونه لېږلای شي.': {'en': 'All active accounts can post answers.', 'fa': 'همه حساب‌های فعال می‌توانند پاسخ ارسال کنند.', 'ar': 'يمكن لجميع الحسابات النشطة نشر الإجابات.', 'ur': 'تمام فعال اکاؤنٹس جوابات پوسٹ کر سکتے ہیں۔'},
  'ټول فعال حسابونه بیتونه زیاتولای شي.': {'en': 'All active accounts can add verses.', 'fa': 'همه حساب‌های فعال می‌توانند بیت اضافه کنند.', 'ar': 'يمكن لجميع الحسابات النشطة إضافة الأبيات.', 'ur': 'تمام فعال اکاؤنٹس اشعار شامل کر سکتے ہیں۔'},
  'ټول فعال حسابونه کارتونه جوړولای او اداره کولای شي.': {'en': 'All active accounts can create and manage cards.', 'fa': 'همه حساب‌های فعال می‌توانند کارت بسازند و مدیریت کنند.', 'ar': 'يمكن لجميع الحسابات النشطة إنشاء البطاقات وإدارتها.', 'ur': 'تمام فعال اکاؤنٹس کارڈ بنا اور ان کا انتظام کر سکتے ہیں۔'},
  'یوازې لوستل': {'en': 'Browse only', 'fa': 'فقط مشاهده', 'ar': 'للتصفح فقط', 'ur': 'صرف مطالعہ'},
  'د نښې د پای نېټه': {'en': 'Badge expiry date', 'fa': 'تاریخ انقضای نشان', 'ar': 'تاريخ انتهاء الشارة', 'ur': 'نشان کی میعاد ختم ہونے کی تاریخ'},
  'دا حساب اوس د رنګه تایید نښه نه لري.': {'en': 'This account does not currently have a colored verification badge.', 'fa': 'این حساب در حال حاضر نشان تأیید رنگی ندارد.', 'ar': 'لا يحمل هذا الحساب حالياً شارة تحقق ملونة.', 'ur': 'اس اکاؤنٹ کے پاس فی الحال رنگین تصدیقی نشان نہیں ہے۔'},
  'د حساب موقعیت / هېواد': {'en': 'Account based in / country', 'fa': 'موقعیت / کشور حساب', 'ar': 'موقع الحساب / الدولة', 'ur': 'اکاؤنٹ کا مقام / ملک'},
  'یوازې د حساب هېواد ښکاري، دقیق اوسنی ځای نه.': {'en': 'Only the account country is shown, not a precise current location.', 'fa': 'فقط کشور حساب نمایش داده می‌شود، نه مکان دقیق فعلی.', 'ar': 'يتم عرض دولة الحساب فقط، وليس الموقع الحالي الدقيق.', 'ur': 'صرف اکاؤنٹ کا ملک دکھایا جاتا ہے، موجودہ درست مقام نہیں۔'},
  'د هویت تایید شوی': {'en': 'Identity verified', 'fa': 'هویت تأیید شده', 'ar': 'تم التحقق من الهوية', 'ur': 'شناخت کی تصدیق ہو گئی'},
  'رسمي سازماني حساب': {'en': 'Official organization account', 'fa': 'حساب رسمی سازمان', 'ar': 'حساب مؤسسة رسمي', 'ur': 'سرکاری ادارے کا اکاؤنٹ'},
  'رسمي دولتي یا څو اړخیز حساب': {'en': 'Official government or multilateral account', 'fa': 'حساب رسمی دولتی یا چندجانبه', 'ar': 'حساب حكومي أو متعدد الأطراف رسمي', 'ur': 'سرکاری یا کثیرالجہتی اکاؤنٹ'},
  'آبي نښه — وړیا تایید': {'en': 'Blue badge — free verification', 'fa': 'نشان آبی — تأیید رایگان', 'ar': 'شارة زرقاء — تحقق مجاني', 'ur': 'نیلا نشان — مفت تصدیق'},
  'طلایي نښه — رسنۍ او سازمانونه': {'en': 'Gold badge — media and organizations', 'fa': 'نشان طلایی — رسانه‌ها و سازمان‌ها', 'ar': 'شارة ذهبية — الإعلام والمؤسسات', 'ur': 'سنہری نشان — میڈیا اور ادارے'},
  'خړه نښه — دولتي چارواکي': {'en': 'Gray badge — government officials', 'fa': 'نشان خاکستری — مسئولان دولتی', 'ar': 'شارة رمادية — المسؤولون الحكوميون', 'ur': 'سرمئی نشان — سرکاری عہدیداران'},
  'تایید شوی حساب': {'en': 'Verified account', 'fa': 'حساب تأییدشده', 'ar': 'حساب موثّق', 'ur': 'تصدیق شدہ اکاؤنٹ'},
  'عادي حساب': {'en': 'Standard account', 'fa': 'حساب عادی', 'ar': 'حساب عادي', 'ur': 'عام اکاؤنٹ'},
  'تایید ترلاسه کړئ': {'en': 'Get verified', 'fa': 'دریافت تأیید', 'ar': 'احصل على التحقق', 'ur': 'تصدیق حاصل کریں'},
  'آبي، طلایي یا خړه نښه وغواړئ': {'en': 'Request a blue, gold, or gray badge', 'fa': 'درخواست نشان آبی، طلایی یا خاکستری', 'ar': 'اطلب شارة زرقاء أو ذهبية أو رمادية', 'ur': 'نیلے، سنہری یا سرمئی نشان کی درخواست دیں'},
  'اتومات حساب (Automation)': {'en': 'Automated account'},
  'په پروفایل کې د اتومات یا مدیریتي حساب نښه ښودل.': {'en': 'Show an automated or managed account label on the profile.'},
  'طنز، تفسیري یا مینه وال حساب': {'en': 'Parody, commentary, or fan account'},
  'کاروونکو ته روښانه کوي چې حساب طنز یا تفسیري بڼه لري.': {'en': 'Clearly tell users that this account is a parody or commentary account.'},
  'اسانتیاوې او ګټې': {'en': 'Features and benefits'},
  'د رسنیو، ادارو او شرکتونو لپاره باور او مسلکي وسایل': {'en': 'Trust and professional tools for media, organizations, and companies'},
  'طلایي تایید د سازمان رسمي هویت او د هغه د کارکوونکو د حسابونو ترمنځ روښانه اړیکه پیاوړې کوي.': {'en': 'Gold verification strengthens the link between an organization\'s official identity and its staff accounts.'},
  'بیې د موجودې محلي تایید غوښتنې له فورم سره سمې دي؛ میاشتنی او کلنی فیس په هماغه فورم کې ښکاري.': {'en': 'Prices follow the local verification request form; monthly and yearly fees appear there.'},
  'له: ': {'en': 'From: '},
  'ته: ': {'en': 'To: '},
  'د ګډون موده: ': {'en': 'Subscription period: '},
  'د تادیې رسید کتل': {'en': 'View payment receipt'},
  'رسید تاییدول': {'en': 'Approve receipt'},
  'د ملاتړ رسیدونه': {'en': 'Support receipts'},
  'د د جوړوونکي ګډون رسیدونه': {'en': 'Creator subscription receipts'},
  'ورکړه وشوه': {'en': 'Paid'},
  'راپور شوی پوسټ': {'en': 'Reported post'},
  'راپور شوی پروفایل': {'en': 'Reported profile'},
  'ځان‌ښودل شوی اصلي حساب': {'en': 'Impersonated account'},
  'د ګډون غوښتنې تاییدول': {'en': 'Approve join requests'},
  'غړي به د مدیر له تایید وروسته شاملېږي.': {'en': 'Members will be added after an administrator approves them.'},
  'اوس مهال د ګډون نوې غوښتنه نشته.': {'en': 'There are no new join requests right now.'},
  'منع شوی غړی نشته.': {'en': 'There are no banned members.'},
  'بندیز لرې کول': {'en': 'Remove ban'},
  'مدیر ټاکل': {'en': 'Make admin'},
  'عادي غړی کول': {'en': 'Make regular member'},
  'غړی منع کول': {'en': 'Ban member'},
  'ایا غواړئ کوربه ته د وینا اجازه غوښتنه ولېږئ؟': {'en': 'Would you like to ask the host for permission to speak?'},
  'ګډونوال ونه موندل شول.': {'en': 'No participants found.'},
  'له نورو ګډونوالو سره په درناوي خبرې وکړئ؛ له کرکې، سپکاوي او ځورونې ډډه وکړئ.': {'en': 'Treat other participants with respect. Avoid hate, insults, and harassment.'},
  'د خبرو خونه راپور': {'en': 'Report room'},
  'د دې خبرو خونه په اړه راپور لېږل غواړئ؟': {'en': 'Would you like to report this room?'},
  'په کوم اړه خبرې کول غواړئ؟': {'en': 'What would you like to talk about?'},
  'همدا اوس پیل کړئ': {'en': 'Get started now'},
  'ستاسې نوم به د خبرو خونه د ګډونوالو په لېست کې پټ وي.': {'en': 'Your name will be hidden in the room\'s participant list.'},
  'همکار ټاکل': {'en': 'Choose a co-host'},
  'اړین: ': {'en': 'Required: '},
  'غږیز پیغام · ': {'en': 'Voice message · '},
  'د کوډ په ورکولو سره مور/پلار ستاسې وخت، پوسټونه، پیغام او زنګ محدودولی شي. یوازې هغوی یې پرې کولی شي.': {'en': 'Sharing this code lets a parent manage your screen time, posts, messages, and calls. Only they can disconnect it.'},
  'پروفایل تازه کول ونه شول. اړیکه وګورئ او بیا هڅه وکړئ.': {'en': 'Could not refresh profile. Check your connection and try again.'},
  'د لېست تازه کول ونه شول. اړیکه وګورئ او بیا هڅه وکړئ.': {'en': 'Could not refresh the list. Check your connection and try again.'},
  'د سرور ځواب ځنډېږي؛ بیا هڅه وکړئ.': {'en': 'The server is taking too long to respond. Please try again.'},
  'انټرنېټ یا د سرور اړیکه وګورئ.': {'en': 'Check your internet connection or the server.'},
  'د سرور ستونزه ده. (HTTP ': {'en': 'A server error occurred. (HTTP '},
  'د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.': {'en': 'The security token could not be refreshed. Please try again.'},
  'پروفایل تازه شو': {'en': 'Profile updated'},
  'پروفایل تازه کول ونه شول': {'en': 'Profile update failed'},
  'Go to @handle': {'fa': 'رفتن به @handle', 'en': 'Go to @handle', 'ps': '@handle ته ورشئ'},
  'Is this post relevant?': {'fa': 'آیا این پست مرتبط است؟', 'en': 'Is this post relevant?', 'ps': 'ایا دا پوسټ اړوند دی؟'},
  'Yes': {'fa': 'بله', 'en': 'Yes', 'ps': 'هو'},
  'No': {'fa': 'خیر', 'en': 'No', 'ps': 'نه'},
  'ستاسو وروستي حسابونه': {'fa': 'حساب‌های اخیر شما', 'en': 'Your recent accounts'},
  'د ایمیل له لارې موندل کېدل': {'fa': 'پیدا شدن از طریق ایمیل', 'en': 'Find you by email'},
  'د ټیلیفون له لارې موندل کېدل': {'fa': 'پیدا شدن از طریق تلفن', 'en': 'Find you by phone'},
  'د معلوماتو شریکول': {'fa': 'اشتراک‌گذاری داده‌ها', 'en': 'Data sharing'},
  'شخصي اعلانونه او وړاندیزونه': {'fa': 'تبلیغات و پیشنهادهای شخصی‌سازی‌شده', 'en': 'Personalized ads and suggestions'},
  'د هغو حسابونو خبرتیاوې چې تاسې یې نه تعقیبوئ': {'fa': 'اعلان‌های حساب‌هایی که دنبال نمی‌کنید', 'en': 'Notifications from accounts you do not follow'},
  'د هغو حسابونو خبرتیاوې چې تاسې نه تعقیبوي': {'fa': 'اعلان‌های حساب‌هایی که شما را دنبال نمی‌کنند', 'en': 'Notifications from accounts that do not follow you'},
  'د نوو حسابونو خبرتیاوې': {'fa': 'اعلان‌های حساب‌های تازه', 'en': 'Notifications from new accounts'},
  'د اصلي انځور نه لرونکو حسابونو خبرتیاوې': {'fa': 'اعلان‌های حساب‌های بدون تصویر پیش‌فرض', 'en': 'Notifications from default-avatar accounts'},
  'د ناتایید شوي ایمیل حسابونو خبرتیاوې': {'fa': 'اعلان‌های حساب‌های ایمیل تأییدنشده', 'en': 'Notifications from accounts with unverified email'},
  'د ناتایید شوي ټیلیفون حسابونو خبرتیاوې': {'fa': 'اعلان‌های حساب‌های تلفن تأییدنشده', 'en': 'Notifications from accounts with unverified phone'},
  'د چټ کیفیت': {'fa': 'کیفیت چت', 'en': 'Chat data quality'},
  'اتومات': {'fa': 'خودکار', 'en': 'Automatic'},
  'د ډاټا سپما': {'fa': 'صرفه‌جویی داده', 'en': 'Data saver'},
  'لوړ کیفیت': {'fa': 'کیفیت بالا', 'en': 'High quality'},
  'د لوستلو نښې': {'fa': 'رسید خواندن', 'en': 'Read receipts'},
  'د ستونزو تشخیصي لاګونه': {'fa': 'گزارش‌های تشخیصی', 'en': 'Diagnostic logs'},
  'د چټ تاریخ ډاونلوډ / ارشیف': {'fa': 'دانلود / بایگانی تاریخچه چت', 'en': 'Download / archive chat history'},
  'د منځپانګې ژبې': {'fa': 'زبان‌های محتوا', 'en': 'Content languages'},
  'د لاسرسي وړتیا': {'fa': 'دسترس‌پذیری', 'en': 'Accessibility'},
  'د حساب غیرفعالول': {'fa': 'غیرفعال‌کردن حساب', 'en': 'Deactivate account'},
  'د حساب معلومات د پټنوم له تایید وروسته ښکاري.': {'fa': 'اطلاعات حساب پس از تأیید گذرواژه نمایش داده می‌شود.', 'en': 'Account data is shown after password confirmation.'},
  'د حساب معلوماتو کتلو لپاره پټنوم ولیکئ': {'fa': 'برای دیدن اطلاعات حساب، گذرواژه را وارد کنید', 'en': 'Enter your password to view account data'},
  'پټنوم تایید کړئ': {'fa': 'تأیید گذرواژه', 'en': 'Confirm password'},
  'د غیرفعالولو لپاره DEACTIVATE ولیکئ': {'fa': 'برای غیرفعال‌سازی، DEACTIVATE را وارد کنید', 'en': 'Type DEACTIVATE to confirm'},
  'د غیرفعالولو د تایید عبارت': {'fa': 'عبارت تأیید غیرفعال‌سازی', 'en': 'Deactivation confirmation phrase'},
  'حساب غیرفعال شو.': {'fa': 'حساب غیرفعال شد.', 'en': 'Account deactivated.'},
  'اصلي انځور': {'fa': 'تصویر پیش‌فرض', 'en': 'Default avatar'},
  'د نوا د چټ تاریخ': {'fa': 'بایگانی گفت‌وگوهای نوا', 'en': 'Nawa chat archive'},
  'ډاونلوډ': {'fa': 'دانلود', 'en': 'Download'},
  'د ذخیرې کتنه': {'fa': 'نمای کلی فضای ذخیره‌سازی', 'en': 'Storage overview'},
  'د اسنادو ذخیره': {'fa': 'فضای اسناد', 'en': 'Documents storage'},
  'د اپ ملاتړ فایلونه': {'fa': 'فایل‌های پشتیبانی برنامه', 'en': 'App support files'},
  'پايلې ونه موندل شوې.': {'fa': 'نتیجه‌ای پیدا نشد.', 'en': 'No results found.'},
  'دا حساب شتون نه لري یا غیرفعال شوی دی.': {'fa': 'این حساب وجود ندارد یا غیرفعال شده است.', 'en': 'This account is unavailable or deactivated.'},
  'Creator Studio': {'fa': 'استودیوی تولیدکننده', 'en': 'Creator Studio', 'ps': 'د منځپانګې جوړوونکي سټوډیو'},
  'Money': {'fa': 'امور مالی', 'en': 'Money', 'ps': 'مالي چارې'},
  'Spaces': {'fa': 'فضاهای زنده', 'en': 'Spaces', 'ps': 'ژوندۍ خونې'},
  'مخکتنه بندول': {'fa': 'بستن پیش‌نمایش', 'en': 'Dismiss preview'},
  '+ Live / Space': {'fa': '+ پخش زنده / فضا', 'en': '+ Live / Space', 'ps': '+ ژوندۍ خپرونه / خونه'},

  'نوا': {'fa': 'نوا', 'en': 'Nawa'},
  'کمره': {'fa': 'دوربین', 'en': 'Camera'},
  'د موبایل ګالري': {'fa': 'گالری موبایل', 'en': 'Phone gallery'},
  'بیا هڅه وکړئ': {'fa': 'دوباره تلاش کنید', 'en': 'Try again'},
  'بیا هڅه': {'fa': 'تلاش دوباره', 'en': 'Try again'},
  'پروفایل': {'fa': 'نمایه', 'en': 'Profile'},
  'خوندي شوي پوسټونه': {'fa': 'پست‌های ذخیره‌شده', 'en': 'Saved posts'},
  'امستنې': {'fa': 'تنظیمات', 'en': 'Settings'},
  'د تعقیب غوښتنې': {'fa': 'درخواست‌های دنبال‌کردن', 'en': 'Follow requests'},
  'فعالې ناستې': {'fa': 'نشست‌های فعال', 'en': 'Active sessions'},
  'بلاک او خاموش شوي': {'fa': 'مسدود و بی‌صداشده‌ها', 'en': 'Blocked and muted'},
  'اداري برخه': {'fa': 'بخش مدیریت', 'en': 'Admin area'},
  'لارښود او د ټولنې اصول': {'fa': 'راهنما و قوانین جامعه', 'en': 'Help and community rules'},
  'له حسابه وتل': {'fa': 'خروج از حساب', 'en': 'Log out'},
  'دا لینک نه پرانیستل کېږي.': {'fa': 'این پیوند باز نمی‌شود.', 'en': 'This link could not be opened.'},
  'د زېږون نېټه': {'fa': 'تاریخ تولد', 'en': 'Date of birth'},
  'کارولو شرایط': {'fa': 'شرایط استفاده', 'en': 'Terms of use'},
  'د ټولنې اصول': {'fa': 'قوانین جامعه', 'en': 'Community rules'},
  'پټنوم مو هېر شوی؟': {'fa': 'گذرواژه را فراموش کرده‌اید؟', 'en': 'Forgot password?'},
  'بېرته ننوتل': {'fa': 'بازگشت به ورود', 'en': 'Back to sign in'},
  'نوی پوسټ': {'fa': 'پست جدید', 'en': 'New post'},
  'څه خبره لرئ؟': {'fa': 'چه چیزی می‌خواهید بگویید؟', 'en': 'What is happening?'},
  'تر څلورو انځورونو پورې': {'fa': 'تا چهار تصویر', 'en': 'Up to four images'},
  'انځورونه زیاتول': {'fa': 'افزودن تصویرها', 'en': 'Add images'},
  'پوسټ خپور کړئ': {'fa': 'انتشار پست', 'en': 'Publish post'},
  'خپرېږي...': {'fa': 'در حال انتشار...', 'en': 'Publishing...'},
  'پوسټ سمول': {'fa': 'ویرایش پست', 'en': 'Edit post'},
  'پوسټ ړنګول': {'fa': 'حذف پست', 'en': 'Delete post'},
  'تعقیبول': {'fa': 'دنبال‌کردن', 'en': 'Follow'},
  'تعقیب لغوه': {'fa': 'لغو دنبال‌کردن', 'en': 'Unfollow'},
  'غوښتنه لېږل شوې': {'fa': 'درخواست فرستاده شد', 'en': 'Request sent'},
  'خاموشول': {'fa': 'بی‌صدا کردن', 'en': 'Mute'},
  'بلاک کول': {'fa': 'مسدود کردن', 'en': 'Block'},
  'د پوسټ راپور': {'fa': 'گزارش پست', 'en': 'Report post'},
  'د حساب راپور': {'fa': 'گزارش حساب', 'en': 'Report account'},
  'د پیغام راپور': {'fa': 'گزارش پیام', 'en': 'Report message'},
  'لینک کاپي کول': {'fa': 'کاپی پیوند', 'en': 'Copy link'},
  'له نورو سره شریکول': {'fa': 'هم‌رسانی با دیگران', 'en': 'Share'},
  'په پیغام کې لېږل': {'fa': 'فرستادن در پیام', 'en': 'Send in a message'},
  'خوندي کول / لرې کول': {'fa': 'ذخیره / حذف ذخیره', 'en': 'Bookmark / remove bookmark'},
  'خوندي کول': {'fa': 'ذخیره', 'en': 'Save'},
  'شریکول': {'fa': 'هم‌رسانی', 'en': 'Share'},
  'بیا پوسټ کول': {'fa': 'بازنشر', 'en': 'Repost'},
  'له خپل نظر سره خپرول': {'fa': 'انتشار با دیدگاه خود', 'en': 'Quote post'},
  'بیاپوسټ بېرته اخیستل': {'fa': 'لغو بازنشر', 'en': 'Undo repost'},
  'پوسټ په پیغام کې ولېږل شو.': {'fa': 'پست در پیام فرستاده شد.', 'en': 'Post sent in a message.'},
  'د پوسټ لینک کاپي شو.': {'fa': 'پیوند پست کاپی شد.', 'en': 'Post link copied.'},
  'د پروفایل لینک کاپي شو.': {'fa': 'پیوند نمایه کاپی شد.', 'en': 'Profile link copied.'},
  'د پروفایل لینک کاپي': {'fa': 'کاپی پیوند نمایه', 'en': 'Copy profile link'},
  'پروفایل سمول': {'fa': 'ویرایش نمایه', 'en': 'Edit profile'},
  'د پروفایل نور انتخابونه': {'fa': 'گزینه‌های بیشتر نمایه', 'en': 'More profile options'},
  'د پروفایل انځور': {'fa': 'تصویر نمایه', 'en': 'Profile photo'},
  'د سر انځور': {'fa': 'تصویر جلد', 'en': 'Cover photo'},
  'پیغام': {'fa': 'پیام', 'en': 'Message'},
  'پوسټونه': {'fa': 'پست‌ها', 'en': 'Posts'},
  'ځوابونه': {'fa': 'پاسخ‌ها', 'en': 'Replies'},
  'رسنۍ': {'fa': 'رسانه', 'en': 'Media'},
  'خوښ شوي': {'fa': 'پسندشده‌ها', 'en': 'Likes'},
  'خلک': {'fa': 'افراد', 'en': 'People'},
  'هشتګونه': {'fa': 'هشتگ‌ها', 'en': 'Hashtags'},
  'خلک، پوسټونه او هشتګونه ولټوئ': {'fa': 'افراد، پست‌ها و هشتگ‌ها را جستجو کنید', 'en': 'Search people, posts and hashtags'},
  'د تېرو ۲۴ ساعتونو مشهور هشتګونه': {'fa': 'هشتگ‌های پرطرفدار ۲۴ ساعت گذشته', 'en': 'Trending hashtags in the last 24 hours'},
  'څوک تعقیب کړئ': {'fa': 'چه کسانی را دنبال کنید', 'en': 'Who to follow'},
  'تبصرې او ځوابونه': {'fa': 'نظرها و پاسخ‌ها', 'en': 'Comments and replies'},
  'نورې تبصرې': {'fa': 'نظرهای بیشتر', 'en': 'More comments'},
  'د تبصرې لپاره ننوځئ': {'fa': 'برای نوشتن نظر وارد شوید', 'en': 'Sign in to comment'},
  'تبصره لېږل': {'fa': 'ارسال نظر', 'en': 'Send comment'},
  'تبصره حذفول': {'fa': 'حذف نظر', 'en': 'Delete comment'},
  'ځواب': {'fa': 'پاسخ', 'en': 'Reply'},
  'راپور': {'fa': 'گزارش', 'en': 'Report'},
  'راپور ولېږئ': {'fa': 'ارسال گزارش', 'en': 'Submit report'},
  'د راپور لامل': {'fa': 'دلیل گزارش', 'en': 'Report reason'},
  'راپور ثبت شو.': {'fa': 'گزارش ثبت شد.', 'en': 'Report submitted.'},
  'یادونه (اختیاري)': {'fa': 'یادداشت (اختیاری)', 'en': 'Note (optional)'},
  'سپم': {'fa': 'هرزنامه', 'en': 'Spam'},
  'ځورونه': {'fa': 'آزار و اذیت', 'en': 'Harassment'},
  'کرکه': {'fa': 'نفرت‌پراکنی', 'en': 'Hate speech'},
  'تاوتریخوالی': {'fa': 'خشونت', 'en': 'Violence'},
  'جعلي حساب': {'fa': 'حساب جعلی', 'en': 'Fake account'},
  'د ماشومانو خوندیتوب': {'fa': 'ایمنی کودکان', 'en': 'Child safety'},
  'نور': {'fa': 'سایر', 'en': 'Other'},
  'ټول': {'fa': 'همه', 'en': 'All'},
  'ټولې لوستل شوې نښه کول': {'fa': 'علامت‌گذاری همه به‌عنوان خوانده‌شده', 'en': 'Mark all as read'},
  'ټولې خبرتیاوې لوستل شوې نښه شوې.': {'fa': 'همه اعلان‌ها خوانده‌شده علامت‌گذاری شدند.', 'en': 'All notifications marked as read.'},
  'اوس خبرتیا نشته.': {'fa': 'در حال حاضر اعلانی وجود ندارد.', 'en': 'No notifications right now.'},
  'نورې خبرتیاوې': {'fa': 'اعلان‌های بیشتر', 'en': 'More notifications'},
  'پیغام ولیکئ': {'fa': 'پیام بنویسید', 'en': 'Write a message'},
  'پیغام لېږل': {'fa': 'ارسال پیام', 'en': 'Send message'},
  'پیغامونه': {'fa': 'پیام‌ها', 'en': 'Messages'},
  'تر اوسه پیغامونه نشته.': {'fa': 'هنوز پیامی وجود ندارد.', 'en': 'No messages yet.'},
  'زما پیغام حذفول': {'fa': 'حذف پیام من', 'en': 'Delete my message'},
  'لغوه': {'fa': 'لغو', 'en': 'Cancel'},
  'حذفول': {'fa': 'حذف', 'en': 'Delete'},
  'هو': {'fa': 'بله', 'en': 'Yes'},
  'تایید': {'fa': 'تأیید', 'en': 'Confirm'},
  'غوښتنه ثبت شوه.': {'fa': 'درخواست ثبت شد.', 'en': 'Action completed.'},
  'امستنې خوندي شوې.': {'fa': 'تنظیمات ذخیره شد.', 'en': 'Settings saved.'},
  'په امستنو کې لټون': {'fa': 'جستجو در تنظیمات', 'en': 'Search settings'},
  'بڼه او ژبه': {'fa': 'ظاهر و زبان', 'en': 'Appearance and language'},
  'د اپ ژبه': {'fa': 'زبان برنامه', 'en': 'App language'},
  'پښتو — ښي لوري ته لیکدود': {'fa': 'دری — راست‌به‌چپ', 'en': 'Pashto — right-to-left'},
  'پښتو': {'fa': 'پښتو', 'en': 'Pashto'},
  'دري': {'fa': 'دری', 'en': 'Dari'},
  'فارسي': {'fa': 'فارسی', 'en': 'Persian'},
  'English': {'fa': 'انگلیسی', 'en': 'English'},
  'د موبایل له مخې': {'fa': 'مطابق موبایل', 'en': 'System default'},
  'روښانه': {'fa': 'روشن', 'en': 'Light'},
  'تیاره': {'fa': 'تاریک', 'en': 'Dark'},
  'د اپ بڼه': {'fa': 'ظاهر برنامه', 'en': 'App appearance'},
  'محرمیت او خوندیتوب': {'fa': 'حریم خصوصی و امنیت', 'en': 'Privacy and safety'},
  'حساب او موندل کېدل': {'fa': 'حساب و قابلیت پیدا شدن', 'en': 'Account and discoverability'},
  'د معلوماتو او منځپانګې کنټرول': {'fa': 'کنترل داده‌ها و محتوا', 'en': 'Data and content controls'},
  'اړیکې او د حساب ښودل': {'fa': 'ارتباطات و نمایش حساب', 'en': 'Communication and account visibility'},
  'د اړیکو د کتابچې همغږي کول': {'fa': 'همگام‌سازی دفترچه مخاطبان', 'en': 'Sync contacts'},
  'شخصي حساب': {'fa': 'حساب خصوصی', 'en': 'Private account', 'ar': 'حساب خاص', 'ur': 'نجی اکاؤنٹ'},
  'یوازې منل شوي تعقیبوونکي دې پوسټونه وویني.': {'fa': 'فقط دنبال‌کنندگان پذیرفته‌شده پست‌ها را ببینند.', 'en': 'Only approved followers can see posts.'},
  'په لټون کې مې مه ښکاره کوه': {'fa': 'در جستجو نمایش داده نشوم', 'en': 'Hide me from search'},
  'هر څوک': {'fa': 'همه', 'en': 'Everyone'},
  'یوازې تعقیبوونکي': {'fa': 'فقط دنبال‌کنندگان', 'en': 'Followers only'},
  'هیڅوک': {'fa': 'هیچ‌کس', 'en': 'Nobody'},
  'څوک پیغام رالېږلی شي؟': {'fa': 'چه کسان می‌توانند پیام بفرستند؟', 'en': 'Who can message you?'},
  'خبرتیاوې': {'fa': 'اعلان‌ها', 'en': 'Notifications'},
  'خوښونې': {'fa': 'پسندها', 'en': 'Likes'},
  'بیاپوسټونه': {'fa': 'بازنشرها', 'en': 'Reposts'},
  'ستاسې حساب': {'fa': 'حساب شما', 'en': 'Your account'},
  'د حساب معلومات': {'ps': 'د حساب معلومات', 'fa': 'اطلاعات حساب', 'en': 'Account information', 'ar': 'معلومات الحساب', 'ur': 'اکاؤنٹ کی معلومات'},
  'د حساب پېژندنه': {'ps': 'د حساب پېژندنه', 'fa': 'شناسه حساب', 'en': 'Account identity', 'ar': 'هوية الحساب', 'ur': 'اکاؤنٹ کی شناخت'},
  'د حساب معلومات سمول': {'ps': 'د حساب معلومات سمول', 'fa': 'ویرایش اطلاعات حساب', 'en': 'Edit account details', 'ar': 'تعديل معلومات الحساب', 'ur': 'اکاؤنٹ کی معلومات میں ترمیم'},
  'هیڅ ځانګړی برچسب نشته': {'ps': 'هیڅ ځانګړی برچسب نشته', 'fa': 'برچسب ویژه‌ای ثبت نشده است', 'en': 'No account labels', 'ar': 'لا توجد تسميات للحساب', 'ur': 'اکاؤنٹ کے کوئی لیبل نہیں'},
  'د پټنوم تایید': {'ps': 'د پټنوم تایید', 'fa': 'تأیید گذرواژه', 'en': 'Password verification', 'ar': 'التحقق من كلمة المرور', 'ur': 'پاس ورڈ کی تصدیق'},
  'د حساب آرشیف': {'ps': 'د حساب آرشیف', 'fa': 'بایگانی حساب', 'en': 'Account data archive', 'ar': 'أرشيف بيانات الحساب', 'ur': 'اکاؤنٹ ڈیٹا آرکائیو'},
  'د حساب آرشیف ډاونلوډ': {'ps': 'د حساب آرشیف ډاونلوډ', 'fa': 'دریافت بایگانی حساب', 'en': 'Download data archive', 'ar': 'تنزيل أرشيف البيانات', 'ur': 'ڈیٹا آرکائیو ڈاؤن لوڈ کریں'},
  'د حساب آرشیف به د اوسني پټنوم له تایید وروسته چمتو شي.': {'ps': 'د حساب آرشیف به د اوسني پټنوم له تایید وروسته چمتو شي.', 'fa': 'بایگانی حساب پس از تأیید گذرواژه فعلی آماده می‌شود.', 'en': 'Your data archive is prepared after you verify your current password.', 'ar': 'يُجهّز أرشيف بياناتك بعد التحقق من كلمة المرور الحالية.', 'ur': 'موجودہ پاس ورڈ کی تصدیق کے بعد آپ کا ڈیٹا آرکائیو تیار کیا جائے گا۔'},
  'په ټاکلي ځای کې منځپانګه وښایه': {'ps': 'په ټاکلي ځای کې منځپانګه وښایه', 'fa': 'نمایش محتوا در این موقعیت', 'en': 'Show content in this location', 'ar': 'عرض المحتوى في هذا الموقع', 'ur': 'اس مقام کا مواد دکھائیں'},
  'د ټاکل شوي ځای له مخې ځايي پوسټونه او موضوعات وښایئ.': {'ps': 'د ټاکل شوي ځای له مخې ځايي پوسټونه او موضوعات وښایئ.', 'fa': 'پست‌ها و موضوعات محلی را بر اساس موقعیت انتخاب‌شده نمایش دهید.', 'en': 'Show local posts and topics based on your selected location.', 'ar': 'اعرض المنشورات والموضوعات المحلية وفق الموقع الذي اخترته.', 'ur': 'منتخب مقام کے مطابق مقامی پوسٹس اور موضوعات دکھائیں۔'},
  'غوره کټګوري': {'ps': 'غوره کټګوري', 'fa': 'دسته‌بندی ترجیحی', 'en': 'Preferred category', 'ar': 'الفئة المفضلة', 'ur': 'ترجیحی زمرہ'},
  'ټولې کټګورۍ': {'ps': 'ټولې کټګورۍ', 'fa': 'همه دسته‌بندی‌ها', 'en': 'All categories', 'ar': 'كل الفئات', 'ur': 'تمام زمرے'},
  'ساینس او ټکنالوژي': {'ps': 'ساینس او ټکنالوژي', 'fa': 'علم و فناوری', 'en': 'Science and technology', 'ar': 'العلوم والتقنية', 'ur': 'سائنس اور ٹیکنالوجی'},
  'سوداګري': {'ps': 'سوداګري', 'fa': 'تجارت', 'en': 'Business', 'ar': 'الأعمال', 'ur': 'کاروبار'},
  'کلتور': {'ps': 'کلتور', 'fa': 'فرهنگ', 'en': 'Culture', 'ar': 'الثقافة', 'ur': 'ثقافت'},
  'سیاست': {'ps': 'سیاست', 'fa': 'سیاست', 'en': 'Politics', 'ar': 'السياسة', 'ur': 'سیاست'},

  'د برېښنالیک تایید': {'fa': 'تأیید ایمیل', 'en': 'Email verification'},
  'پټنوم بدلول': {'fa': 'تغییر گذرواژه', 'en': 'Change password'},
  'زما معلومات ښکته کول': {'fa': 'دریافت اطلاعات من', 'en': 'Download my data'},
  'حساب حذفول': {'fa': 'حذف حساب', 'en': 'Delete account'},
  'قانوني معلومات او مرسته': {'fa': 'اطلاعات حقوقی و کمک', 'en': 'Legal information and help'},
  'د محرمیت تګلاره': {'fa': 'سیاست حریم خصوصی', 'en': 'Privacy policy'},
  'د حساب حذفولو معلومات': {'fa': 'اطلاعات حذف حساب', 'en': 'Account deletion information'},
  'خوندي شوي حسابونه': {'fa': 'حساب‌های ذخیره‌شده', 'en': 'Saved accounts'},
  'د حسابونو ترمنځ اوښتل': {'fa': 'تغییر بین حساب‌ها', 'en': 'Switch accounts'},
  'خپل خوندي شوي حسابونه اداره کړئ.': {'fa': 'حساب‌های ذخیره‌شده خود را مدیریت کنید.', 'en': 'Manage your saved accounts.'},
  'اوسنی حساب': {'fa': 'حساب فعلی', 'en': 'Current account'},
  'بل حساب ورزیات کړئ': {'fa': 'افزودن حساب دیگر', 'en': 'Add another account'},
  'کارن نوم': {'fa': 'نام کاربری', 'en': 'Username'},
  'ثبت شوی برېښنالیک': {'fa': 'ایمیل ثبت‌شده', 'en': 'Registered email'},
  'تایید شوی': {'fa': 'تأیید شده', 'en': 'Verified'},
  'لا تایید شوی نه دی': {'fa': 'هنوز تأیید نشده', 'en': 'Not verified yet'},
  'بشپړ نوم': {'fa': 'نام کامل', 'en': 'Full name'},
  'نوی برېښنالیک': {'fa': 'ایمیل جدید', 'en': 'New email'},
  'اوسنی برېښنالیک د امنیت لپاره نه ښودل کېږي.': {'fa': 'ایمیل فعلی برای امنیت نمایش داده نمی‌شود.', 'en': 'The current email is hidden for security.'},
  'برېښنالیک له حسابه لرې کول': {'fa': 'حذف ایمیل از حساب', 'en': 'Remove email from account'},
  'کارن نوم یوازې هر ۳۰ ورځې بدلولای شئ. د نوي برېښنالیک تایید به اړین وي.': {'fa': 'نام کاربری فقط هر ۳۰ روز یک‌بار تغییر می‌کند. تأیید ایمیل جدید لازم است.', 'en': 'You can change your username only every 30 days. A new email must be verified.'},
  'د تایید نښې غوښتنه': {'fa': 'درخواست نشان تأیید', 'en': 'Request verification badge'},
  'د خبریال، سازمان یا عامه څېرې لپاره': {'fa': 'برای خبرنگار، سازمان یا چهره عمومی', 'en': 'For journalists, organizations or public figures'},
  'نوم': {'fa': 'نام', 'en': 'Name'},
  'لنډه پېژندنه': {'fa': 'معرفی کوتاه', 'en': 'Bio'},
  'وېبپاڼه': {'fa': 'وب‌سایت', 'en': 'Website'},
  'ځای': {'fa': 'موقعیت', 'en': 'Location'},
  'د حساب تایید': {'fa': 'تأیید حساب', 'en': 'Account verification'},
  'بشپړ قانوني نوم': {'fa': 'نام قانونی کامل', 'en': 'Full legal name'},
  'خبریال': {'fa': 'خبرنگار', 'en': 'Journalist'},
  'سازمان': {'fa': 'سازمان', 'en': 'Organization'},
  'عامه څېره': {'fa': 'چهره عمومی', 'en': 'Public figure'},
  'منځپانګه جوړوونکی': {'fa': 'تولیدکننده محتوا', 'en': 'Content creator'},
  'د ثبوت لینکونه او تفصیلي وضاحت (هر یو په جلا کرښه)': {'fa': 'پیوندهای مدرک و توضیح کامل (هر مورد در یک خط جداگانه)', 'en': 'Proof links and detailed explanation (one per line)'},
  'د خپل هویت، کار او د تایید د اړتیا په اړه اړین معلومات په تفصیل ولیکئ.': {'fa': 'اطلاعات لازم درباره هویت، کار و دلیل درخواست تأیید را بنویسید.', 'en': 'Describe your identity, work and why you need verification.'},
  'تفصیلي وضاحت': {'fa': 'توضیح کامل', 'en': 'Detailed explanation'},
  'غوښتنه ولېږئ': {'fa': 'ارسال درخواست', 'en': 'Submit request'},
  'ژبه': {'fa': 'زبان', 'en': 'Language'},
  'کلیزه': {'fa': 'تقویم', 'en': 'Calendar'},
  'شمسي هجري': {'fa': 'هجری شمسی', 'en': 'Solar Hijri'},
  'میلادي': {'fa': 'میلادی', 'en': 'Gregorian'},
  'قمري هجري': {'fa': 'هجری قمری', 'en': 'Lunar Hijri'},
  'د نوا نوې ځانګړنې': {'fa': 'ویژگی‌های تازه نوا', 'en': 'New Nawa features'},
  'د حساب په اړه': {'fa': 'درباره این حساب', 'en': 'About this account'},
  'حساب کله جوړ شوی': {'fa': 'تاریخ پیوستن', 'en': 'Joined'},
  'هېواد / سیمه': {'fa': 'کشور / منطقه', 'en': 'Country / region', 'ar': 'البلد / المنطقة', 'ur': 'ملک / علاقہ'},
  'د تایید نېټه': {'fa': 'تاریخ تأیید', 'en': 'Verification date'},
  'د کارن نوم بدلونونه': {'fa': 'تعداد تغییر نام کاربری', 'en': 'Username changes'},
  'معلومات نه دي ورکړل شوي': {'fa': 'اطلاعات ارائه نشده است', 'en': 'Not provided'},
  'همدا اوس': {'fa': 'همین حالا', 'en': 'now'},
  'دقیقې': {'fa': 'دقیقه', 'en': 'minutes'},
  'ساعته': {'fa': 'ساعت', 'en': 'hours'},
  'میلیونه': {'fa': 'میلیون', 'en': 'million'},
  'زره': {'fa': 'هزار', 'en': 'thousand'},
  'لنډمهاله ځنډول شوی': {'fa': 'موقتاً تعلیق‌شده', 'en': 'Suspended'},
  'دایمي بند شوی': {'fa': 'برای همیشه مسدودشده', 'en': 'Permanently banned'},
  'تر ارزونې لاندې': {'fa': 'در حال بررسی', 'en': 'Under review'},
  'حذف شوی': {'fa': 'حذف‌شده', 'en': 'Deleted'},
  'ناڅرګند حالت': {'fa': 'وضعیت نامشخص', 'en': 'Unknown status'},
  'عمومي مدیر': {'fa': 'مدیر کل', 'en': 'Administrator'},
  'څارونکی': {'fa': 'ناظر', 'en': 'Moderator'},
  'عادي کارن': {'fa': 'کاربر عادی', 'en': 'User'},
  'تایید نښه ورکول': {'fa': 'دادن نشان تأیید', 'en': 'Grant verification badge'},
  'تایید نښه لرې کول': {'fa': 'برداشتن نشان تأیید', 'en': 'Remove verification badge'},
  'راپورونه': {'fa': 'گزارش‌ها', 'en': 'Reports'},
  'بیا غوښتنې': {'fa': 'درخواست‌های بازبینی', 'en': 'Appeals'},
  'کارنان': {'fa': 'کاربران', 'en': 'Users'},
  'تایید غوښتنې': {'fa': 'درخواست‌های تأیید', 'en': 'Verification requests'},
  'پلټنې': {'fa': 'گزارش رویدادها', 'en': 'Audit log'},
  'اوس پرانیستی راپور نشته.': {'fa': 'گزارش بازی وجود ندارد.', 'en': 'No open reports.'},
  'منځپانګه': {'fa': 'محتوا', 'en': 'Content'},
  'خبرتیا': {'fa': 'اخطار', 'en': 'Warning'},
  'منځپانګه حذف': {'fa': 'حذف محتوا', 'en': 'Delete content'},
  'ځنډول': {'fa': 'تعلیق', 'en': 'Suspend'},
  'بندول': {'fa': 'مسدود کردن', 'en': 'Ban'},
  'دایمي بندول': {'fa': 'مسدودسازی دائمی', 'en': 'Permanent ban'},
  'بېرته فعالول': {'fa': 'فعال‌سازی دوباره', 'en': 'Reactivate'},
  'منل': {'fa': 'پذیرفتن', 'en': 'Approve'},
  'ردول': {'fa': 'رد کردن', 'en': 'Reject'},
  'اوس د بیا غوښتنې پرانیستې موضوع نشته.': {'fa': 'درخواست بازبینی بازی وجود ندارد.', 'en': 'No pending appeals.'},
  'د بیا غوښتنې وضاحت': {'fa': 'توضیح درخواست بازبینی', 'en': 'Appeal explanation'},
  'د پرېکړې په اړه خپل وضاحت او اړوند معلومات ولیکئ (لږ تر لږه ۲۰ توري).': {'fa': 'توضیح و اطلاعات مرتبط خود را درباره تصمیم بنویسید (حداقل ۲۰ نویسه).', 'en': 'Explain your appeal (at least 20 characters).'},
  'ستاسې غوښتنه د ادارې تر ارزونې لاندې ده.': {'fa': 'درخواست شما در حال بررسی مدیران است.', 'en': 'Your appeal is under review.'},
  'منل او حساب فعالول': {'fa': 'پذیرفتن و فعال‌سازی حساب', 'en': 'Approve and restore account'},
  'د اقدام لامل یا یادونه': {'fa': 'دلیل اقدام یا یادداشت', 'en': 'Reason or note'},
  'د نوم یا کارن نوم له مخې لټون': {'fa': 'جستجو بر اساس نام یا نام کاربری', 'en': 'Search by name or username'},
  'اوسنی پټنوم': {'fa': 'گذرواژه فعلی', 'en': 'Current password'},
  'نوی پټنوم': {'fa': 'گذرواژه جدید', 'en': 'New password'},
  '۶ عددي کوډ': {'fa': 'کد ۶ رقمی', 'en': '6-digit code'},
  'د تایید کوډ راولېږئ': {'fa': 'ارسال کد تأیید', 'en': 'Send verification code'},
  'برېښنالیک تاییدول': {'fa': 'تأیید ایمیل', 'en': 'Verify email'},
  'د حساب د بیاکتنې غوښتنه': {'fa': 'درخواست بازبینی حساب', 'en': 'Account appeal'},

  'سپانسر شوی اعلان': {'fa': 'آگهی حمایت‌شده', 'en': 'Sponsored ad'},
  'سپانسر شوی': {'fa': 'تبلیغ حمایت‌شده', 'en': 'Ad'},
  'اعلان پرانیستل': {'fa': 'باز کردن آگهی', 'en': 'Open ad'},
  'اعلان د ارزونې لپاره ولېږل شو.': {'fa': 'آگهی برای بررسی فرستاده شد.', 'en': 'Ad submitted for review.'},
  'د اعلان متن لږ تر لږه ۱۰ توري ولیکئ.': {'fa': 'متن آگهی باید دست‌کم ۱۰ نویسه باشد.', 'en': 'Ad text must be at least 10 characters.'},
  '۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)': {'fa': '۱٬۰۰۰ افغانی / ماه (۳۰ روز)', 'en': 'AFN 1,000 / month (30 days)'},
  'د اعلان انځور': {'fa': 'تصویر آگهی', 'en': 'Ad image'},
  'د اعلان متن': {'fa': 'متن آگهی', 'en': 'Ad text'},
  'د اعلان لینک (اختیاري)': {'fa': 'پیوند آگهی (اختیاری)', 'en': 'Ad link (optional)'},
  'انځور زیاتول (اختیاري)': {'fa': 'افزودن تصویر (اختیاری)', 'en': 'Add image (optional)'},
  'انځور ټاکل شوی؛ بیا بدلول': {'fa': 'تصویر انتخاب شده؛ تغییر دوباره', 'en': 'Image selected; change it'},
  'اعلان د تایید لپاره لېږل': {'fa': 'ارسال آگهی برای تأیید', 'en': 'Submit ad for approval'},
  'زما اعلانونه': {'fa': 'آگهی‌های من', 'en': 'My ads'},
  'تر اوسه مو اعلان نه دی لېږلی.': {'fa': 'هنوز آگهی نفرستاده‌اید.', 'en': 'You have not submitted an ad yet.'},
  'فعال': {'fa': 'فعال', 'en': 'Active'},
  'درول شوی': {'fa': 'متوقف شده', 'en': 'Paused'},
  'رد شوی': {'fa': 'رد شده', 'en': 'Rejected'},
  'مهلت پای ته رسېدلی': {'fa': 'مدت آن پایان یافته', 'en': 'Expired'},
  'pending': {'fa': 'در انتظار بررسی', 'en': 'Pending', 'ps': 'تر ارزونې لاندې'},
  'active': {'fa': 'فعال', 'en': 'Active', 'ps': 'فعال'},
  'paused': {'fa': 'متوقف', 'en': 'Paused', 'ps': 'ځنډول شوی'},
  'rejected': {'fa': 'رد شده', 'en': 'Rejected', 'ps': 'رد شوی'},
  'expired': {'fa': 'منقضی شده', 'en': 'Expired', 'ps': 'پای ته رسېدلی'},
  'د اعلان ارزونه': {'fa': 'بررسی آگهی', 'en': 'Review ad'},
  'اعلان فعالول': {'fa': 'فعال‌سازی آگهی', 'en': 'Activate ad'},
  'د ۱۰۰۰ افغانۍ د یوې میاشتې فیس له اعلان ورکوونکي څخه په بهرني ډول تایید کړئ؛ د اپ دننه تادیه نه ترسره کېږي. ایا تادیه تایید ده؟': {'fa': 'هزینه ۱٬۰۰۰ افغانی برای یک ماه را خارج از برنامه تأیید کنید؛ پرداخت درون‌برنامه‌ای وجود ندارد. آیا پرداخت تأیید شده است؟', 'en': 'Verify the AFN 1,000 monthly fee outside the app. In-app payment is not available. Has payment been confirmed?'},
  'تادیه تایید او فعالول': {'fa': 'تأیید پرداخت و فعال‌سازی', 'en': 'Confirm payment and activate'},
  'حذف غوښتنې': {'fa': 'درخواست‌های حذف', 'en': 'Deletion requests'},
  'سپانسر شوي': {'fa': 'آگهی‌های حمایت‌شده', 'en': 'Sponsored ads'},
  'د حساب د حذف نوې غوښتنه نشته.': {'fa': 'درخواست حذف حساب جدیدی وجود ندارد.', 'en': 'No new account deletion requests.'},
  'د حذف غوښتنې یادونه': {'fa': 'یادداشت درخواست حذف', 'en': 'Deletion request note'},
  'اړیکه نیول شوې': {'fa': 'تماس گرفته شد', 'en': 'Contacted'},
  'هویت تایید او حذف': {'fa': 'تأیید هویت و حذف', 'en': 'Verify identity and delete'},
  'د حذف غوښتنه بشپړول': {'fa': 'تکمیل درخواست حذف', 'en': 'Complete deletion request'},
  'یوازې هغه وخت ادامه ورکړئ چې د حساب د مالک هویت مو له بهرني تماس څخه تایید کړی وي.': {'fa': 'فقط زمانی ادامه دهید که هویت صاحب حساب را از طریق تماس بیرونی تأیید کرده باشید.', 'en': 'Continue only after verifying the account owner through an external contact.'},
  'هویت تایید شوی؛ حذف یې کړه': {'fa': 'هویت تأیید شد؛ حذف کن', 'en': 'Identity verified; delete'},
  'د کارن حساب حذفول': {'fa': 'حذف حساب کاربر', 'en': 'Delete user account'},
  'حساب ړنګول': {'fa': 'حذف حساب', 'en': 'Delete account'},
  'حذف تاییدول': {'fa': 'تأیید حذف', 'en': 'Confirm deletion'},
  'اداري اقدام ثبت شو.': {'fa': 'اقدام مدیریتی ثبت شد.', 'en': 'Admin action saved.'},
  'شخصي سند ونه لوستل شو: ': {'fa': 'سند شناسایی خوانده نشد: ', 'en': 'Could not read ID document: '},
  'د پېژندپاڼې سند کتل': {'fa': 'مشاهده سند هویت', 'en': 'View ID document'},
  'د تماس پته: ': {'fa': 'نشانی تماس: ', 'en': 'Contact address: '},
  'برېښنالیک له حساب سره برابر: ': {'fa': 'ایمیل با حساب مطابقت دارد: ', 'en': 'Email matches account: '},
  'یادونه: ': {'fa': 'یادداشت: ', 'en': 'Note: '},
  'اعلان د مدیر تر تایید او د فیس تر بهرني تایید وروسته فعالېږي. په اپ کې آنلاین تادیه نشته.': {'fa': 'آگهی پس از تأیید مدیر و تأیید جداگانه هزینه فعال می‌شود. پرداخت آنلاین در برنامه وجود ندارد.', 'en': 'Ads go live after admin approval and external fee confirmation. In-app payment is not available.'},
  'ستاسې د حساب د حذف غوښتنه ثبت شوه.': {'fa': 'درخواست حذف حساب شما ثبت شد.', 'en': 'Your account deletion request was recorded.'},
  'ټولنې': {'fa': 'انجمن‌ها', 'en': 'Communities'},
  'خوندي شوي': {'fa': 'نشان‌شده‌ها', 'en': 'Bookmarks'},
  'د خبرو خونې': {'fa': 'اتاق‌های گفتگو', 'en': 'Spaces'},
  'د پنځوونکو سټوډیو': {'fa': 'استودیوی سازندگان', 'en': 'Creator Studio'},
  'تنظیمات او محرمیت': {'fa': 'تنظیمات و حریم خصوصی', 'en': 'Settings and privacy'},
  'تنظیمات': {'fa': 'تنظیمات', 'en': 'Settings'},
  'د جوړوونکي ډشبورډ': {'fa': 'داشبورد سازندگان', 'en': 'Creator Dashboard'},
  'بڼه': {'fa': 'ظاهر', 'en': 'Appearance'},
  'تایید / اشتراک': {'fa': 'تایید / اشتراک', 'en': 'Verification / Subscription'},
  'تایید / پریمیم': {'fa': 'تایید / پرمیوم', 'en': 'Verification / Premium'},
  'تایید شئ': {'fa': 'تایید شوید', 'en': 'Get verified'},
  'آفلاین ویډیوګانې': {'fa': 'ویدیوهای آفلاین', 'en': 'Offline videos'},
  'آفلاین ته اضافه کول': {'fa': 'افزودن به حالت آفلاین', 'en': 'Save for offline'},
  'آفلاین ویډیوګانو ته اضافه کول': {'fa': 'افزودن به ویدیوهای آفلاین', 'en': 'Add to offline videos'},
  'لا هېڅ آفلاین ویډیو نه ده خوندي شوې.': {'fa': 'هنوز هیچ ویدیوی آفلاینی ذخیره نشده است.', 'en': 'No offline videos saved yet.'},
  'د ام‌بي سپمول (Data Saver)': {'fa': 'ذخیره داده (Data Saver)', 'en': 'Data Saver'},
  'په مبایل ډېټا کې د ویډیو اتومات چلېدل بندوي او انټرنېټ سپموي.': {'fa': 'پخش خودکار ویدیو را در داده موبایل متوقف می‌کند و اینترنت را ذخیره می‌نماید.', 'en': 'Stops video autoplay on mobile data and saves internet.'},
  'د ذخیرې مدیریت': {'fa': 'مدیریت حافظه', 'en': 'Storage management'},
  'لغو': {'fa': 'لغو', 'en': 'Cancel'},
  'پوسټ لېږل کېږي...': {'fa': 'در حال ارسال پست...', 'en': 'Sending post...'},
  'پوسټ خپور شو': {'fa': 'پست منتشر شد', 'en': 'Post published'},
  'اپلوډ ناکام شو': {'fa': 'آپلود ناموفق بود', 'en': 'Upload failed'},
  'ویډیو اپلوډېږي...': {'fa': 'در حال آپلود ویدیو...', 'en': 'Uploading video...'},
  'ژوندۍ ویډیو': {'fa': 'ویدیوی زنده', 'en': 'Live video'},
  'خبرو خونه (Space)': {'fa': 'اتاق گفتگو (Space)', 'en': 'Audio Space'},
  'پوسټ کول': {'fa': 'پست کردن', 'en': 'Post'},
  'ټول پوسټ کول': {'fa': 'پست کردن همه', 'en': 'Post all'},
  'پېش‌لیکونه': {'fa': 'پیش‌نویس‌ها', 'en': 'Drafts'},
  'پېش‌لیک خوندي کول': {'fa': 'ذخیره پیش‌نویس', 'en': 'Save draft'},
  'په پېش‌لیک کې خوندي شي؟': {'fa': 'در پیش‌نویس ذخیره شود؟', 'en': 'Save to drafts?'},
  'په ډاټا کې د پلی تڼۍ ووهئ': {'fa': 'برای پخش روی داده موبایل ضربه بزنید', 'en': 'Tap to play on mobile data'},
  'د تایید نښې او امتیازات': {'fa': 'نشان‌های تایید و امتیازات', 'en': 'Verification badges & perks'},
  'د ویډیو انتخابونه': {'fa': 'گزینه‌های ویدیو', 'en': 'Video options'},
  'د ویډیو لینک کاپي کول': {'fa': 'کاپی لینک ویدیو', 'en': 'Copy video link'},
  'د ویډیو نور انتخابونه': {'fa': 'گزینه‌های بیشتر ویدیو', 'en': 'More video options'},
  'د ویډیو سرعت': {'fa': 'سرعت ویدیو', 'en': 'Video speed'},
  'ویډیو ډاونلوډ': {'fa': 'دانلود ویدیو', 'en': 'Download video'},
  'ویډیو اخیستل': {'fa': 'ضبط ویدیو', 'en': 'Record video'},
  'پوسټ کول (Quote Video)': {'fa': 'نقل قول ویدیو', 'en': 'Quote video'},
  'نقل قول': {'fa': 'نقل قول', 'en': 'Quote'},
  'سمول': {'fa': 'ویرایش', 'en': 'Edit'},
  'سمون': {'fa': 'ویرایش', 'en': 'Edit'},
  'شېر': {'fa': 'هم‌رسانی', 'en': 'Share'},
  'شېر کول': {'fa': 'هم‌رسانی', 'en': 'Share'},
  'پروفایل شریکول': {'fa': 'هم‌رسانی نمایه', 'en': 'Share profile'},
  'د پروفایل QR کوډ': {'fa': 'کد QR نمایه', 'en': 'Profile QR code'},
  'ستاسو د پروفایل QR کوډ': {'fa': 'کد QR نمایه شما', 'en': 'Your profile QR code'},
  'د پروفایل انځور بدلول': {'fa': 'تغییر عکس نمایه', 'en': 'Change profile photo'},
  'د سرپوښ انځور بدلول': {'fa': 'تغییر عکس کاور', 'en': 'Change cover photo'},
  'د پوسټ انتخابونه': {'fa': 'گزینه‌های پست', 'en': 'Post options'},
  'د پوسټ فعالیت': {'fa': 'فعالیت پست', 'en': 'Post activity'},
  'پوسټ حذف کول': {'fa': 'حذف پست', 'en': 'Delete post'},
  'پوسټ ته تګ': {'fa': 'رفتن به پست', 'en': 'Go to post'},
  'پین کول': {'fa': 'سنجاق کردن', 'en': 'Pin'},
  'پین شوی پوسټ': {'fa': 'پست سنجاق‌شده', 'en': 'Pinned post'},
  'سنجاق شوی پوسټ': {'fa': 'پست سنجاق‌شده', 'en': 'Pinned post'},
  'سپانسر شوی پوسټ': {'fa': 'پست حمایت‌شده', 'en': 'Sponsored post'},
  'زما خوښ نه شو': {'fa': 'علاقه‌ای ندارم', 'en': 'Not interested'},
  'راپور ورکول': {'fa': 'گزارش دادن', 'en': 'Report'},
  'نور وپلټئ': {'fa': 'کاوش بیشتر', 'en': 'Explore more'},
  'خپل ځواب ولیکئ...': {'fa': 'پاسخ خود را بنویسید...', 'en': 'Write your reply...'},
  'څه پېښېږي؟': {'fa': 'چه خبر است؟', 'en': "What's happening?"},
  'د ځوابونو ترتیب': {'fa': 'مرتب‌سازی پاسخ‌ها', 'en': 'Sort replies'},
  'نوي لومړی': {'fa': 'جدیدترین‌ها اول', 'en': 'Newest first'},
  'زاړه لومړی': {'fa': 'قدیمی‌ترین‌ها اول', 'en': 'Oldest first'},
  'یوازې ټاکل شوي حسابونه ځواب ورکولی شي': {'fa': 'فقط حساب‌های انتخاب‌شده می‌توانند پاسخ دهند', 'en': 'Only selected accounts can reply'},
  'مهال‌وېش': {'fa': 'زمان‌بندی', 'en': 'Schedule'},
  'مهال‌وېش شوي پوسټونه': {'fa': 'پست‌های زمان‌بندی‌شده', 'en': 'Scheduled posts'},
  'مهال‌وېش ړنګول': {'fa': 'حذف زمان‌بندی', 'en': 'Clear schedule'},
  'نظرپوښتنه': {'fa': 'نظرسنجی', 'en': 'Poll'},
  'نظرسنجي': {'fa': 'نظرسنجی', 'en': 'Poll'},
  'نظرسنجي جوړول': {'fa': 'ایجاد نظرسنجی', 'en': 'Create poll'},
  'بل انتخاب': {'fa': 'گزینه دیگر', 'en': 'Add choice'},
  'د لړۍ بله برخه زیاتول': {'fa': 'افزودن بخش بعدی رشته', 'en': 'Add to thread'},
  'کسان نښه کول': {'fa': 'تگ کردن افراد', 'en': 'Tag people'},
  'ځای ورزیات کړئ': {'fa': 'افزودن مکان', 'en': 'Add location'},
  'ځای لرې کول': {'fa': 'حذف مکان', 'en': 'Remove location'},
  'مالي ملګرتیا': {'fa': 'همکاری مالی', 'en': 'Paid partnership'},
  'په مصنوعي ځیرکتیا جوړ شوی': {'fa': 'ساخته‌شده با هوش مصنوعی', 'en': 'AI-generated'},
  'د منځپانګې روڼتیا': {'fa': 'شفافیت محتوا', 'en': 'Content disclosure'},
  'کیفیت': {'fa': 'کیفیت', 'en': 'Quality'},
  'په خپله بلې ویډیو ته تګ': {'fa': 'رفتن خودکار به ویدیوی بعدی', 'en': 'Auto-advance next video'},
  'د رڼا او تیاره حالت بدلول': {'fa': 'تغییر حالت روشن و تاریک', 'en': 'Toggle light/dark mode'},
  'د بڼې ټاکل': {'fa': 'انتخاب ظاهر', 'en': 'Choose theme'},
  'تور': {'fa': 'تاریک', 'en': 'Dark'},
  'تور او سپین': {'fa': 'سیاه و سفید', 'en': 'Black & white'},
  'اصلي': {'fa': 'پیش‌فرض', 'en': 'Default'},
  'د محتوا ژبې': {'fa': 'زبان‌های محتوا', 'en': 'Content languages'},
  'عربي': {'fa': 'عربی', 'en': 'Arabic'},
  'اردو': {'fa': 'اردو', 'en': 'Urdu'},
  'نوی انجمن': {'fa': 'انجمن جدید', 'en': 'New community'},
  'زما ټولنې': {'fa': 'انجمن‌های من', 'en': 'My communities'},
  'د انجمن مدیریت': {'fa': 'مدیریت انجمن', 'en': 'Manage community'},
  'د انجمن اصول سمول': {'fa': 'ویرایش قوانین انجمن', 'en': 'Edit community rules'},
  'د انجمن اصول بدلول': {'fa': 'تغییر قوانین انجمن', 'en': 'Update community rules'},
  'اصول': {'fa': 'قوانین', 'en': 'Rules'},
  'غوښتنه لېږل': {'fa': 'ارسال درخواست', 'en': 'Send request'},
  'غوښتنه د تایید په تمه ده': {'fa': 'درخواست در انتظار تایید است', 'en': 'Request pending approval'},
  'د خبرو خونه پیلول (Space)': {'fa': 'شروع اتاق گفتگو (Space)', 'en': 'Start Audio Space'},
  'د خبرو خونه جوړول': {'fa': 'ساخت اتاق گفتگو', 'en': 'Create Space'},
  'د خبرو خونې جوړول': {'fa': 'ساخت اتاق گفتگو', 'en': 'Create Space'},
  'د خبرو خونه تنظیمات': {'fa': 'تنظیمات اتاق گفتگو', 'en': 'Space settings'},
  'د مایک غوښتنه': {'fa': 'درخواست مایک', 'en': 'Request mic'},
  'د مایک تنظیمات': {'fa': 'تنظیمات مایک', 'en': 'Mic settings'},
  'مایکروفون پرانیستل': {'fa': 'باز کردن مایکروفون', 'en': 'Unmute mic'},
  'مایکروفون بندول': {'fa': 'بستن مایکروفون', 'en': 'Mute mic'},
  'کمره پرانیستل': {'fa': 'باز کردن کمره', 'en': 'Turn on camera'},
  'کمره بندول': {'fa': 'بستن کمره', 'en': 'Turn off camera'},
  'ویناوال ټاکل': {'fa': 'تعیین گوینده', 'en': 'Make speaker'},
  'شریک کوربه ټاکل': {'fa': 'تعیین میزبان مشترک', 'en': 'Make co-host'},
  'اورېدونکی': {'fa': 'شنونده', 'en': 'Listener'},
  'اورېدونکی کول': {'fa': 'تبدیل به شنونده', 'en': 'Move to listener'},
  'اورېدل پیل کړئ': {'fa': 'شروع به شنیدن', 'en': 'Start listening'},
  'په پټه اورېدل': {'fa': 'شنیدن مخفیانه', 'en': 'Listen anonymously'},
  'له خونې ایستل': {'fa': 'اخراج از اتاق', 'en': 'Remove from room'},
  'بېرته خونې ته': {'fa': 'بازگشت به اتاق', 'en': 'Back to room'},
  'کوچنی کول': {'fa': 'کوچک کردن', 'en': 'Minimize'},
  'اوس روان دي': {'fa': 'هم‌اکنون زنده', 'en': 'Live now'},
  'ژوندۍ خپرونه پیلول': {'fa': 'شروع پخش زنده', 'en': 'Go live'},
  'ژوندۍ خبرې': {'fa': 'گفتگوی زنده', 'en': 'Live chat'},
  'نوی ګروپي چټ': {'fa': 'گفتگوی گروهی جدید', 'en': 'New group chat'},
  'ګروپي چټ جوړول': {'fa': 'ساخت گفتگوی گروهی', 'en': 'Create group chat'},
  'د پیغامونو تنظیمات': {'fa': 'تنظیمات پیام‌ها', 'en': 'Message settings'},
  'خوندي خبرې فعالول': {'fa': 'فعال‌سازی گفتگوی رمزگذاری‌شده', 'en': 'Enable encrypted chat'},
  'نوي پیغامونه د پای تر پای کوډولو سره لېږل کېږي.': {'fa': 'پیام‌های جدید با رمزگذاری سرتاسری ارسال می‌شوند.', 'en': 'New messages are sent with end-to-end encryption.'},
  'غبرګون': {'fa': 'واکنش', 'en': 'React'},
  'غبرګونونه': {'fa': 'واکنش‌ها', 'en': 'Reactions'},
  'سمه ده': {'fa': 'تایید', 'en': 'OK'},
  'بیا خپرول': {'fa': 'بازنشر', 'en': 'Repost'},
  'خوښول': {'fa': 'پسندیدن', 'en': 'Like'},
  'لیدنې': {'fa': 'بازدیدها', 'en': 'Views'},
  'بازدید': {'fa': 'بازدید', 'en': 'Views'},
  'بېرته': {'fa': 'بازگشت', 'en': 'Back'},
  'لرې کول': {'fa': 'حذف کردن', 'en': 'Remove'},
  'ړنګول': {'fa': 'حذف کردن', 'en': 'Delete'},
  'ورزیاتول': {'fa': 'افزودن', 'en': 'Add'},
  'فعالول': {'fa': 'فعال کردن', 'en': 'Enable'},
  'بند': {'fa': 'بسته', 'en': 'Closed'},
  'پیل کول': {'fa': 'شروع کردن', 'en': 'Start'},
  'پرانیستل': {'fa': 'باز کردن', 'en': 'Open'},
  'ساتل': {'fa': 'نگه داشتن', 'en': 'Keep'},
  'وساتئ': {'fa': 'ذخیره کنید', 'en': 'Save'},
  'بدلونونه وساتئ': {'fa': 'ذخیره تغییرات', 'en': 'Save changes'},
  'لږ صبر وکړئ...': {'fa': 'لطفاً کمی صبر کنید...', 'en': 'Please wait...'},
  'تېرېدل': {'fa': 'رد کردن', 'en': 'Skip'},
  'جوړول': {'fa': 'ساختن', 'en': 'Create'},
  'نوی فولډر': {'fa': 'پوشه جدید', 'en': 'New folder'},
  'فولډر ته': {'fa': 'به پوشه', 'en': 'Move to folder'},
  'له فولډر څخه لرې کول': {'fa': 'حذف از پوشه', 'en': 'Remove from folder'},
  'پوسټونه ونه موندل شول.': {'fa': 'پستی یافت نشد.', 'en': 'No posts found.'},
  'تاسو تعقیبوي': {'fa': 'شما را دنبال می‌کند', 'en': 'Follows you'},
  'تعقیبوونکي او تعقیب شوي': {'fa': 'دنبال‌کنندگان و دنبال‌شده‌ها', 'en': 'Followers & Following'},
  'کارن نوم (Username)': {'fa': 'نام کاربری (Username)', 'en': 'Username'},
  'د کارن نوم': {'fa': 'نام کاربری', 'en': 'Username'},
  'برېښنالیک (Email)': {'fa': 'ایمیل (Email)', 'en': 'Email'},
  'ټیلیفون': {'fa': 'تلفن', 'en': 'Phone'},
  'هېواد': {'fa': 'کشور', 'en': 'Country'},
  'پټ نوم بدلول': {'fa': 'تغییر رمز عبور', 'en': 'Change password'},
  'د حساب حالت:': {'fa': 'وضعیت حساب:', 'en': 'Account status:'},
  'د حساب خبرتیاوې': {'fa': 'اعلان‌های حساب', 'en': 'Account notifications'},
  'حساب بند شوی دی': {'fa': 'حساب مسدود شده است', 'en': 'Account suspended'},
  'د اپ تازه کول': {'fa': 'به‌روزرسانی برنامه', 'en': 'Update app'},
  'د انځور سمون': {'fa': 'ویرایش تصویر', 'en': 'Edit image'},
  'انځور اخیستل': {'fa': 'عکس گرفتن', 'en': 'Take photo'},
  'انځورونه وټاکئ': {'fa': 'انتخاب تصاویر', 'en': 'Select images'},
  'له ګالرۍ ټاکل': {'fa': 'انتخاب از گالری', 'en': 'Pick from gallery'},
  'کاپي عکس لینک': {'fa': 'کاپی لینک تصویر', 'en': 'Copy image link'},
  'لینک کاپي': {'fa': 'کاپی لینک', 'en': 'Copy link'},
  'لېست': {'fa': 'فهرست', 'en': 'List'},
  'تر اوسه لېست نشته.': {'fa': 'هنوز فهرستی وجود ندارد.', 'en': 'No lists yet.'},
  'تر اوسه غړی نشته': {'fa': 'هنوز عضوی وجود ندارد', 'en': 'No members yet'},
  'تر اوسه ګډونوال نشته.': {'fa': 'هنوز شرکت‌کننده‌ای وجود ندارد.', 'en': 'No participants yet.'},
  'زما پوسټونه': {'fa': 'پست‌های من', 'en': 'My posts'},
  'پوسټ پورته کول': {'fa': 'بالا بردن پست', 'en': 'Boost post'},
  'د جوړوونکو پیسې': {'fa': 'درآمد سازندگان', 'en': 'Creator payouts'},
  'د پیسو ایستلو غوښتنې': {'fa': 'درخواست‌های برداشت پول', 'en': 'Payout requests'},
  'طلایي تایید / سوداګري': {'fa': 'تایید طلایی / تجارت', 'en': 'Gold Verification / Business'},
  'طلایي تایید / سوداګري ته ارتقا': {'fa': 'ارتقا به تایید طلایی / تجارت', 'en': 'Upgrade to Gold / Business'},
  'نور پوه شئ / ارتقا': {'fa': 'بیشتر بدانید / ارتقا', 'en': 'Learn more / Upgrade'},
  'اوس غوښتنه وکړئ': {'fa': 'هم‌اکنون درخواست دهید', 'en': 'Apply now'},
  '۱ ساعت': {'fa': '۱ ساعت', 'en': '1 hour'},
  '۱ ورځ': {'fa': '۱ روز', 'en': '1 day'},
  '۳ ورځې': {'fa': '۳ روز', 'en': '3 days'},
  '۷ ورځې': {'fa': '۷ روز', 'en': '7 days'},
  'د هویت اسناد تایید شوي': {
    'en': 'Identity documents verified',
    'fa': 'مدارک هویتی تأیید شده‌اند',
    'ar': 'تم التحقق من وثائق الهوية',
    'ur': 'شناختی دستاویزات کی تصدیق ہو گئی',
  },
  'د دې سازمان فرعي برانډ؛ له ': {
    'en': 'Official affiliated brand of ',
    'fa': 'برند وابستهٔ رسمیِ ',
    'ar': 'علامة تجارية تابعة رسميًا لـ ',
    'ur': 'کا باضابطہ منسلک برانڈ ',
  },
  'له سازمان سره تړلی حساب: ': {
    'en': 'Affiliated with organization: ',
    'fa': 'وابسته به سازمان: ',
    'ar': 'منتسب إلى المؤسسة: ',
    'ur': 'ادارے سے وابستہ: ',
  },
  'تایید شوی له': {
    'en': 'Verified since',
    'fa': 'تأیید شده از',
    'ar': 'موثّق منذ',
    'ur': 'تصدیق شدہ از',
  },
  'د سازمان کارکوونکی': {
    'en': 'Organization affiliate',
    'fa': 'عضو وابسته به سازمان',
    'ar': 'منتسب إلى المؤسسة',
    'ur': 'ادارے سے وابستہ رکن',
  },

  'د سازمان رسمي ډومېن برېښنالیک': {
    'en': 'Organization-domain email', 'fa': 'ایمیل رسمی با دامنهٔ سازمان',
    'ar': 'البريد الإلكتروني الرسمي بنطاق المؤسسة', 'ur': 'ادارے کے ڈومین کا سرکاری ای میل',
  },
  'د سازمان رسمي وېبپاڼه': {
    'en': 'Official organization website', 'fa': 'وب‌سایت رسمی سازمان',
    'ar': 'الموقع الرسمي للمؤسسة', 'ur': 'ادارے کی سرکاری ویب سائٹ',
  },
  'د اصلي سازمان کارن نوم (اختیاري؛ د فرعي برانډ لپاره)': {
    'en': 'Parent organization handle (optional for affiliated brands)', 'fa': 'نام کاربری سازمان مادر (برای برند وابسته، اختیاری)',
    'ar': 'اسم مستخدم المؤسسة الأم (اختياري للعلامة التابعة)', 'ur': 'اصل ادارے کا صارف نام (منسلک برانڈ کے لیے اختیاری)',
  },
  'د استازي پېژندپاڼه اپلوډ کړئ (حتمي)': {
    'en': 'Upload representative ID (required)', 'fa': 'بارگذاری مدرک هویت نماینده (الزامی)',
    'ar': 'ارفع هوية الممثل (مطلوب)', 'ur': 'نمائندے کی شناخت اپ لوڈ کریں (ضروری)',
  },
  'د استازي پېژندپاڼه ټاکل شوې؛ بدلول': {
    'en': 'Representative ID selected; replace', 'fa': 'مدرک هویت نماینده انتخاب شد؛ جایگزین کنید',
    'ar': 'تم اختيار هوية الممثل؛ استبدلها', 'ur': 'نمائندے کی شناخت منتخب ہے؛ تبدیل کریں',
  },
  'د استازي د واک/صلاحیت سند اپلوډ کړئ (حتمي)': {
    'en': 'Upload representative authority proof (required)', 'fa': 'بارگذاری مدرک اختیار نماینده (الزامی)',
    'ar': 'ارفع إثبات صلاحية الممثل (مطلوب)', 'ur': 'نمائندے کے اختیار کا ثبوت اپ لوڈ کریں (ضروری)',
  },
  'رسمي ثبت/جواز سند اپلوډ کړئ (حتمي)': {
    'en': 'Upload official registration/license (required)', 'fa': 'بارگذاری سند ثبت رسمی یا جواز (الزامی)',
    'ar': 'ارفع وثيقة التسجيل أو الترخيص الرسمي (مطلوب)', 'ur': 'سرکاری رجسٹریشن یا لائسنس اپ لوڈ کریں (ضروری)',
  },
  'د صلاحیت سند ټاکل شوی؛ بدلول': {
    'en': 'Authority proof selected; replace', 'fa': 'مدرک اختیار انتخاب شد؛ جایگزین کنید',
    'ar': 'تم اختيار إثبات الصلاحية؛ استبدله', 'ur': 'اختیار کا ثبوت منتخب ہے؛ تبدیل کریں',
  },
  'د ثبت سند ټاکل شوی؛ بدلول': {
    'en': 'Registration proof selected; replace', 'fa': 'سند ثبت انتخاب شد؛ جایگزین کنید',
    'ar': 'تم اختيار وثيقة التسجيل؛ استبدلها', 'ur': 'رجسٹریشن کا ثبوت منتخب ہے؛ تبدیل کریں',
  },
  'د استازي د واک یا صلاحیت سند اړین دی.': {
    'en': 'Representative authority proof is required.', 'fa': 'مدرک اختیار نماینده الزامی است.',
    'ar': 'إثبات صلاحية الممثل مطلوب.', 'ur': 'نمائندے کے اختیار کا ثبوت ضروری ہے۔',
  },
  'د رسمي ثبت یا جواز سند اړین دی.': {
    'en': 'Official registration or license is required.', 'fa': 'سند ثبت رسمی یا جواز الزامی است.',
    'ar': 'وثيقة التسجيل أو الترخيص مطلوبة.', 'ur': 'سرکاری رجسٹریشن یا لائسنس کی دستاویز ضروری ہے۔',
  },
  'د سازمان رسمي برېښنالیک او وېبپاڼه ولیکئ.': {
    'en': 'Enter the organization-domain email and official website.', 'fa': 'ایمیل دامنهٔ سازمان و وب‌سایت رسمی را وارد کنید.',
    'ar': 'أدخل البريد الإلكتروني بنطاق المؤسسة وموقعها الرسمي.', 'ur': 'ادارے کے ڈومین والا ای میل اور سرکاری ویب سائٹ درج کریں۔',
  },
  'د استازي د صلاحیت سند کتل': {
    'en': 'View representative authority proof', 'fa': 'مشاهده مدرک اختیار نماینده',
    'ar': 'عرض إثبات صلاحية الممثل', 'ur': 'نمائندے کے اختیار کا ثبوت دیکھیں',
  },
  'د رسمي ثبت/جواز سند کتل': {
    'en': 'View registration/license', 'fa': 'مشاهده سند ثبت یا جواز',
    'ar': 'عرض وثيقة التسجيل أو الترخيص', 'ur': 'رجسٹریشن یا لائسنس دیکھیں',
  },
  'د تایید سند ونه لوستل شو: ': {
    'en': 'Could not read verification document: ', 'fa': 'خواندن سند تأیید ممکن نشد: ',
    'ar': 'تعذرت قراءة مستند التحقق: ', 'ur': 'تصدیقی دستاویز نہیں پڑھی جا سکی: ',
  },
  '۱۰۰۰ افغانۍ / میاشت': {
    'en': 'AFN 1,000 / month', 'fa': '۱٬۰۰۰ افغانی / ماه',
    'ar': '١٬٠٠٠ أفغاني / شهر', 'ur': '۱،۰۰۰ افغانی / ماہ',
  },
  '۱۲۰۰۰ افغانۍ / کال': {
    'en': 'AFN 12,000 / year', 'fa': '۱۲٬۰۰۰ افغانی / سال',
    'ar': '١٢٬٠٠٠ أفغاني / سنة', 'ur': '۱۲،۰۰۰ افغانی / سال',
  },
  '۶۰۰۰ افغانۍ / کال': {
    'en': 'AFN 6,000 / year', 'fa': '۶٬۰۰۰ افغانی / سال',
    'ar': '٦٬٠٠٠ أفغاني / سنة', 'ur': '۶،۰۰۰ افغانی / سال',
  },
  'کارکوونکو ته اختیاري سازماني آبي نښه': {
    'en': 'Optional organization-sponsored Blue badge for employees', 'fa': 'نشان آبی اختیاری با حمایت سازمان برای کارکنان',
    'ar': 'علامة زرقاء اختيارية برعاية المؤسسة للموظفين', 'ur': 'ملازمین کے لیے ادارے کی سرپرستی والا اختیاری نیلا بیج',
  },
  'دا د کارکوونکي شخصي تایید نه بدلوي؛ یوازې د سازمان سپانسر شوې آبي نښه ورزیاتوي.': {
    'en': 'This does not change an employee’s personal verification; it only adds an organization-sponsored Blue badge.',
    'fa': 'این گزینه تأیید شخصی کارمند را تغییر نمی‌دهد؛ فقط نشان آبی با حمایت سازمان را اضافه می‌کند.',
    'ar': 'لا يغيّر هذا التحقق الشخصي للموظف؛ بل يضيف علامة زرقاء برعاية المؤسسة.',
    'ur': 'یہ ملازم کی ذاتی تصدیق تبدیل نہیں کرتا؛ صرف ادارے کی سرپرستی والا نیلا بیج شامل کرتا ہے۔',
  },

};

const Map<String, Map<String, String>> _extraTranslations = {
  'Premium Tools': {'fa':'ابزارهای پریمیوم','en':'Premium Tools','ar':'أدوات بريميوم','ur':'پریمیم ٹولز'},
  'Articles': {'fa':'مقاله‌ها','en':'Articles','ar':'المقالات','ur':'مضامین'},
  'Radar': {'fa':'رادار','en':'Radar','ar':'رادار','ur':'ریڈار'},
  'Media': {'fa':'رسانه','en':'Media','ar':'الوسائط','ur':'میڈیا'},
  'Support': {'fa':'پشتیبانی','en':'Support','ar':'الدعم','ur':'مدد'},
  'Gifts': {'fa':'هدایا','en':'Gifts','ar':'الهدايا','ur':'تحائف'},
  'نوې مقاله': {'fa':'مقاله جدید','en':'New article','ar':'مقالة جديدة','ur':'نیا مضمون'},
  'مقاله سمول': {'fa':'ویرایش مقاله','en':'Edit article','ar':'تعديل المقالة','ur':'مضمون میں ترمیم'},
  'د مقالې سرلیک': {'fa':'عنوان مقاله','en':'Article title','ar':'عنوان المقالة','ur':'مضمون کا عنوان'},
  'لنډیز': {'fa':'خلاصه','en':'Summary','ar':'الملخص','ur':'خلاصہ'},
  'د مقالې بشپړ متن': {'fa':'متن کامل مقاله','en':'Full article text','ar':'نص المقالة الكامل','ur':'مضمون کا مکمل متن'},
  'د خپرېدو حالت': {'fa':'وضعیت انتشار','en':'Publishing status','ar':'حالة النشر','ur':'اشاعت کی حالت'},
  'مسوده': {'fa':'پیش‌نویس','en':'Draft','ar':'مسودة','ur':'مسودہ'},
  'د X-style Articles د خپرولو مرکز': {'fa':'مرکز انتشار مقاله‌های سبک X','en':'X-style Articles publishing studio','ar':'استوديو نشر المقالات بأسلوب X','ur':'X طرز کے مضامین کی اشاعت کا مرکز'},
  'د مقالو لټون': {'fa':'جستجوی مقاله‌ها','en':'Search articles','ar':'البحث في المقالات','ur':'مضامین تلاش کریں'},
  'نوې مقاله ولیکئ': {'fa':'نوشتن مقاله جدید','en':'Write an article','ar':'اكتب مقالة','ur':'نیا مضمون لکھیں'},
  'تر اوسه مقاله نشته.': {'fa':'هنوز مقاله‌ای وجود ندارد.','en':'No articles yet.','ar':'لا توجد مقالات بعد.','ur':'ابھی کوئی مضمون نہیں۔'},
  'بندول': {'fa':'بستن','en':'Close','ar':'إغلاق','ur':'بند کریں'},
  'Radar Search · پرمختللی لټون': {'fa':'جستجوی پیشرفته Radar','en':'Radar Search · Advanced search','ar':'بحث Radar المتقدم','ur':'ریڈار سرچ · جدید تلاش'},
  'کلمه یا جمله': {'fa':'کلمه یا عبارت','en':'Keyword or phrase','ar':'كلمة أو عبارة','ur':'لفظ یا جملہ'},
  'د لیکوال @کارن نوم': {'fa':'نام کاربری نویسنده','en':'Author @handle','ar':'معرّف الكاتب','ur':'مصنف کا @ہینڈل'},
  'لږ تر لږه Likes': {'fa':'حداقل پسندها','en':'Minimum likes','ar':'الحد الأدنى للإعجابات','ur':'کم از کم لائکس'},
  'لږ تر لږه Reposts': {'fa':'حداقل بازنشرها','en':'Minimum reposts','ar':'الحد الأدنى لإعادة النشر','ur':'کم از کم ری پوسٹس'},
  'لږ تر لږه Replies': {'fa':'حداقل پاسخ‌ها','en':'Minimum replies','ar':'الحد الأدنى للردود','ur':'کم از کم جوابات'},
  'ترتیب': {'fa':'ترتیب','en':'Sort by','ar':'الترتيب','ur':'ترتیب'},
  'نوي': {'fa':'جدیدترین','en':'Latest','ar':'الأحدث','ur':'تازہ ترین'},
  'مشهور': {'fa':'محبوب','en':'Popular','ar':'الأكثر شعبية','ur':'مقبول'},
  'لټون پیل کړئ': {'fa':'شروع جستجو','en':'Run search','ar':'ابدأ البحث','ur':'تلاش شروع کریں'},
  'Media Studio · د رسنیو کتابتون': {'fa':'استودیو رسانه · کتابخانه رسانه','en':'Media Studio · Media library','ar':'استوديو الوسائط · مكتبة الوسائط','ur':'میڈیا اسٹوڈیو · میڈیا لائبریری'},
  'ټول': {'fa':'همه','en':'All','ar':'الكل','ur':'سب'},
  'انځورونه': {'fa':'تصاویر','en':'Images','ar':'الصور','ur':'تصاویر'},
  'ویډیوګانې': {'fa':'ویدیوها','en':'Videos','ar':'الفيديوهات','ur':'ویڈیوز'},
  'رسنۍ ونه موندل شوې.': {'fa':'رسانه‌ای پیدا نشد.','en':'No media found.','ar':'لم يتم العثور على وسائط.','ur':'کوئی میڈیا نہیں ملا۔'},
  'بې سرلیکه رسنۍ': {'fa':'رسانه بدون عنوان','en':'Untitled media','ar':'وسائط بلا عنوان','ur':'بلا عنوان میڈیا'},
  'VIP Support · لومړیتوب ملاتړ': {'fa':'پشتیبانی VIP · با اولویت','en':'VIP Support · Priority support','ar':'دعم VIP · دعم ذو أولوية','ur':'VIP سپورٹ · ترجیحی مدد'},
  'کټګوري': {'fa':'دسته‌بندی','en':'Category','ar':'الفئة','ur':'زمرہ'},
  'د ملاتړ سرلیک': {'fa':'موضوع پشتیبانی','en':'Support subject','ar':'موضوع الدعم','ur':'مدد کا عنوان'},
  'د ستونزې وضاحت': {'fa':'شرح مشکل','en':'Describe the issue','ar':'اشرح المشكلة','ur':'مسئلے کی وضاحت'},
  'د ملاتړ غوښتنه ولېږئ': {'fa':'ارسال درخواست پشتیبانی','en':'Submit support request','ar':'إرسال طلب دعم','ur':'مدد کی درخواست بھیجیں'},
  'د جعل هویت راپور': {'fa':'گزارش جعل هویت','en':'Impersonation report','ar':'بلاغ انتحال الهوية','ur':'شناخت کی نقالی کی رپورٹ'},
  'د راپور شوي حساب @کارن نوم': {'fa':'نام کاربری حساب گزارش‌شده','en':'Reported account @handle','ar':'معرّف الحساب المُبلّغ عنه','ur':'رپورٹ کردہ اکاؤنٹ @ہینڈل'},
  'د حساب لینک (اختیاري)': {'fa':'پیوند حساب (اختیاری)','en':'Account URL (optional)','ar':'رابط الحساب (اختياري)','ur':'اکاؤنٹ لنک (اختیاری)'},
  'د ثبوت لینک (اختیاري)': {'fa':'پیوند مدرک (اختیاری)','en':'Evidence URL (optional)','ar':'رابط الدليل (اختياري)','ur':'ثبوت کا لنک (اختیاری)'},
  'د جعل وضاحت': {'fa':'شرح جعل هویت','en':'Describe the impersonation','ar':'اشرح انتحال الهوية','ur':'نقالی کی وضاحت'},
  'د جعل راپور ولېږئ': {'fa':'ارسال گزارش جعل هویت','en':'Submit impersonation report','ar':'إرسال بلاغ انتحال','ur':'نقالی کی رپورٹ بھیجیں'},
  'زما د ملاتړ غوښتنې': {'fa':'درخواست‌های پشتیبانی من','en':'My support tickets','ar':'تذاكر الدعم الخاصة بي','ur':'میری سپورٹ درخواستیں'},
  'زما د جعل راپورونه': {'fa':'گزارش‌های جعل هویت من','en':'My impersonation reports','ar':'بلاغات الانتحال الخاصة بي','ur':'میری نقالی کی رپورٹس'},
  'د ادارې Premium کتار': {'fa':'صف بررسی پریمیوم مدیریت','en':'Admin Premium review queue','ar':'قائمة مراجعة بريميوم للإدارة','ur':'ایڈمن پریمیم جائزہ قطار'},
  'Premium Gifting · د نښې ډالۍ': {'fa':'هدیه پریمیوم · هدیه نشان','en':'Premium Gifting · Gift a badge','ar':'إهداء بريميوم · إهداء شارة','ur':'پریمیم گفٹنگ · بیج تحفہ کریں'},
  'د اخیستونکي @کارن نوم': {'fa':'نام کاربری دریافت‌کننده','en':'Recipient @handle','ar':'معرّف المستلم','ur':'وصول کنندہ کا @ہینڈل'},
  'د ډالۍ نښه': {'fa':'نشان هدیه','en':'Gift badge','ar':'شارة الهدية','ur':'تحفے کا بیج'},
  'Gold · سازمان': {'fa':'Gold · سازمان','en':'Gold · Organization','ar':'Gold · مؤسسة','ur':'گولڈ · ادارہ'},
  'Gray · دولتي/څو اړخیز': {'fa':'Gray · دولتی/چندجانبه','en':'Gray · Government/multilateral','ar':'Gray · حكومي/متعدد الأطراف','ur':'گرے · سرکاری/کثیرالجہتی'},
  'موده': {'fa':'مدت','en':'Period','ar':'المدة','ur':'مدت'},
  'د بانکي رسید انځور وټاکئ': {'fa':'انتخاب تصویر رسید بانکی','en':'Choose bank receipt image','ar':'اختر صورة إيصال البنك','ur':'بینک رسید کی تصویر منتخب کریں'},
  'رسید ټاکل شوی': {'fa':'رسید انتخاب شد','en':'Receipt selected','ar':'تم اختيار الإيصال','ur':'رسید منتخب'},
  'ډالۍ د تایید لپاره ولېږئ': {'fa':'ارسال هدیه برای تأیید','en':'Submit gift for review','ar':'إرسال الهدية للمراجعة','ur':'تحفہ منظوری کے لیے بھیجیں'},
  'ماته ډالۍ شوې نښې': {'fa':'نشان‌های هدیه‌شده به من','en':'Badges gifted to me','ar':'الشارات المُهداة إليّ','ur':'مجھے دیے گئے بیجز'},
  'تایید شوې': {'fa':'تأییدشده','en':'Approved','ar':'معتمدة','ur':'منظور شدہ'},
  'د تایید شوې ډالۍ کریډیټ': {'fa':'اعتبار هدیه تأییدشده','en':'Approved gift credit','ar':'رصيد الهدية المعتمدة','ur':'منظور شدہ گفٹ کریڈٹ'},
  'بانکي رسید کاروم': {'fa':'از رسید بانکی استفاده می‌کنم','en':'Use bank receipt','ar':'استخدام إيصال البنك','ur':'بینک رسید استعمال کریں'},
  'د سازمان ګټې او ونډې': {'fa': 'مزایا و سهمیه‌های سازمان', 'en': 'Organization benefits & quotas'},
  'ورځنۍ ونډه': {'fa': 'سهمیه روزانه', 'en': 'Daily quota'},
  'میاشتنۍ ونډه': {'fa': 'سهمیه ماهانه', 'en': 'Monthly quota'},
  'کلنۍ ونډه': {'fa': 'سهمیه سالانه', 'en': 'Annual quota'},
  'کارول شوي': {'fa': 'مصرف‌شده', 'en': 'Used'},
  'سازماني تړاو د کار یا غړیتوب اړیکه ښيي؛ دا په خپله د شخصي هویت تایید نه دی.': {'en': 'An affiliation shows an organizational relationship; it is not personal verification.', 'fa': 'وابستگی سازمانی رابطه کاری یا عضویت را نشان می‌دهد؛ این به‌تنهایی تأیید هویت شخصی نیست.', 'ar': 'يوضح الانتساب علاقة العمل أو العضوية بالمؤسسة، ولا يعني تحققاً شخصياً.', 'ur': 'ادارے سے وابستگی ملازمت یا رکنیت کا تعلق ظاہر کرتی ہے؛ یہ ذاتی تصدیق نہیں۔'},
  'د سازمان د اعلان کریډیټ': {'fa': 'اعتبار تبلیغاتی سازمان', 'en': 'Organization ad credits'},
  'د کریډیټ د پای نېټه': {'fa': 'تاریخ انقضای اعتبار', 'en': 'Credit expiry'},
  'د سازمان د کارن نوم غوښتنه': {'fa': 'درخواست نام کاربری سازمان', 'en': 'Organization handle request'},
  'د ځان‌ښودنې راپور': {'fa': 'گزارش جعل هویت سازمانی', 'en': 'Organization impersonation report'},
  'د راپور شوي حساب کارن نوم': {'fa': 'نام کاربری حساب گزارش‌شده', 'en': 'Reported account handle'},
  'د سازمان په نوم سپانسر کول': {'fa': 'تبلیغ با حمایت سازمان', 'en': 'Organization Mention Boost'},
  'د سازمان د سپانسر کولو غوښتنه تایید ته واستول شوه.': {'fa': 'درخواست تبلیغ سازمان برای بررسی ارسال شد.', 'en': 'Organization-sponsored boost submitted for review.'},
  'د هویت تایید اختیاري کول': {'fa': 'تأیید هویت اختیاری', 'en': 'Opt in to ID verification'},
  'د هویت تایید په جلا توګه اختیاري دی؛ د نښې غوښتنه په خپله د دې اجازه نه ده.': {'fa': 'تأیید هویت جداگانه و اختیاری است؛ درخواست نشان به‌تنهایی به معنای رضایت نیست.', 'en': 'ID verification is separate and optional; applying for a badge does not grant consent.'},
  "ستا پوسټ خپور شو": {'en': "Your post was sent", 'fa': "پست شما ارسال شد"},
  "پوسټ مهال‌وېش شو": {'en': "Post scheduled", 'fa': "پست زمان‌بندی شد"},
  "ځواب مو ولېږه": {'en': "Your reply was sent", 'fa': "پاسخ شما ارسال شد"},
  "پوسټ خوندي شو": {'en': "Post bookmarked", 'fa': "پست ذخیره شد"},
  "له نښه‌شویو لرې شو": {'en': "Removed from bookmarks", 'fa': "از نشان‌شده‌ها حذف شد"},
  "پوسټ بیا خپور شو": {'en': "Reposted", 'fa': "پست بازنشر شد"},
  "بیاپوسټ بېرته واخیستل شو": {'en': "Repost removed", 'fa': "بازنشر لغو شد"},
  "د خبرتیا عمل بشپړ نه شو: ": {'en': "The notification action failed: ", 'fa': "عملیات اعلان ناموفق بود: "},
  "د ویډیو پیوند کاپي شو.": {'en': "Video link copied.", 'fa': "پیوند ویدیو کپی شد."},
  "پېش‌لیک خوندي شو.": {'en': "Draft saved.", 'fa': "پیش‌نویس ذخیره شد."},
  "پېش‌لیک خوندي نه شو: ": {'en': "Could not save draft: ", 'fa': "ذخیره پیش‌نویس انجام نشد: "},
  "ګالري ته خوندي شو.": {'en': "Saved to gallery.", 'fa': "در گالری ذخیره شد."},
  'GIF': {'ps': 'GIF', 'en': 'GIF'},
  "نور وښایاست": {"en": "Show more"},
  "لږ وښایاست": {"en": "Show less"},
  "ژباړه": {"en": "Translate"},
  "لا پوسټ نشته.": {"en": "No posts yet."},
  "نښې / برچسبونه": {"en": "Labels"},
  "رایه": {"en": "vote"},
  "مالک": {'fa': 'مالک', 'en': 'Owner', 'ar': 'المالك', 'ur': 'مالک'},
  "مدیر": {'fa': 'مسئول', 'en': 'Admin', 'ar': 'المسؤول', 'ur': 'منتظم'},
  "غړی": {'fa': 'عضو', 'en': 'Member', 'ar': 'عضو', 'ur': 'رکن'},
  "ځواب خپور شو": {"en": "Reply posted"},
  "اقتباس خپور شو": {"en": "Quote posted"},
  "پوسټ وګورئ": {"en": "View post", "fa": "مشاهده پست"},
  "فولډر ته اضافه کړئ": {"en": "Add to folder", "fa": "افزودن به پوشه"},
  "لینک کاپي شو": {"en": "Link copied", "fa": "پیوند کپی شد"},
  "بیا خپور شو": {"en": "Reposted", "fa": "بازنشر شد"},
  "مهرباني وکړئ خپل کارن نوم ولیکئ.": {"en": "Please enter your username."},
  "د بیا غوښتنې حالت:": {"en": "Appeal status:"},
  "د ادارې ځواب:": {"en": "Staff response:"},
  "پېژندپاڼه غوره شوه:": {"en": "ID selected:"},
  "ستاسې حساب محدود شوی دی؛ اوس پوسټ نه شئ خپرولی.": {"en": "Your account is restricted; you cannot publish posts right now."},
  "ویډیو د ۲:۲۰ او ۵۰ MB معیار ته چمتو کېږي...": {"en": "Preparing video to meet the 2:20 and 50 MB limits."},
  "د پیغامونو، خوښونو، تبصرو او تعقیب خبرتیاوې": {"en": "Notifications for messages, likes, comments, and follows."},
  "حساس پوسټونه پټ کړه": {"en": "Hide sensitive posts"},
  "پیغام یوازې له والدینو سره": {"en": "Only allow messaging with parents"},
  "زنګ یوازې له والدینو سره": {"en": "Only allow calls with parents"},
  "غږیز زنګ": {"en": "Audio call"},
  "تصویري زنګ": {"en": "Video call"},
  "زنګ درته راځي": {"en": "Incoming call"},
  "زنګ روان دی": {"en": "Call in progress"},
  "نښلېږي…": {"en": "Connecting…"},
  "غږ": {"en": "Microphone"},
  "سپیکر": {"en": "Speaker"},
  "کمره بدلول": {"en": "Switch camera"},
  "پرې کول": {"en": "End call"},
  "🔒 دا کوډ شوی پیغام د دې وسیلې په کیلي نه لوستل کېږي.": {"en": "This encrypted message cannot be read with this device key."},
  "د ګروپ خوندي پیغامونه بند شول.": {"en": "Group secure messaging was turned off."},
  "د ګروپ خوندي پیغامونه فعال شول.": {"en": "Group secure messaging was turned on."},
  "د حساب پېژند شمېره ونه موندل شوه.": {"en": "The account ID could not be found."},
  "د خوندي پیغامونو کیلي خرابه ده؛ د کیلي بیا جوړول اړین دي.": {"en": "The secure messaging key is damaged; it must be recreated."},
  "د مقابل لوري د کوډولو عامه کیلي ناسم ده.": {"en": "The other person's public encryption key is invalid."},
  "د کوډ شوي پیغام بڼه ناسمه ده.": {"en": "The encrypted message format is invalid."},
  "د کوډ شوي پیغام معلومات نیمګړي دي.": {"en": "The encrypted message data is incomplete."},
  "د ګروپ د ټولو غړو د کوډولو عامه کیلي لا نه ده ثبت شوې.": {"en": "The public encryption keys for all group members have not been registered yet."},
  "د ګروپ کوډ شوی پیغام ناسم دی.": {"en": "The group encrypted message is invalid."},
  "د ګروپ کوډ شوی متن ونه لوستل شو.": {"en": "The group encrypted message could not be read."},
  "دا کوډ شوی پیغام ستاسې د کیلي لپاره نه دی.": {"en": "This encrypted message is not intended for your key."},
  "یوځای شوی": {"en": "joined"},
  "خوندي پیغامونه بندول": {"en": "Turn off secure messaging"},
  "خوندي پیغامونه فعالول": {"en": "Turn on secure messaging"},
  'ستاسې پوسټ خپور شو — تر ۱ ساعت پورې یې سمولی شئ': {'fa': 'پست شما منتشر شد — تا ۱ ساعت می‌توانید ویرایش کنید', 'en': 'Your post was published — you can edit it for 1 hour'},
  'وګورئ': {'fa': 'مشاهده', 'en': 'View'},
  'بهرني لینکونه': {'fa': 'پیوندهای خارجی', 'en': 'External links'},
  'د اپ دننه براوزر': {'fa': 'مرورگر درون برنامه', 'en': 'In-app browser'},
  'بهرنی براوزر': {'fa': 'مرورگر خارجی', 'en': 'External browser'},
  'آبي نښه او ګرد انځور': {'fa': 'نشان آبی و تصویر گرد', 'en': 'Blue badge and round avatar'},
  'طلایي نښه او مربع انځور': {'fa': 'نشان طلایی و تصویر مربعی', 'en': 'Gold badge and square avatar'},
  'خړه دولتي نښه او ګرد انځور': {'fa': 'نشان دولتی خاکستری و تصویر گرد', 'en': 'Grey government badge and round avatar'},
  'په ځوابونو کې لومړیتوب': {'fa': 'اولویت در پاسخ‌ها', 'en': 'Priority in replies'},
  'د پوسټ Boost — ۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)': {'fa': 'تبلیغ پست — ۱٬۰۰۰ افغانی / ماه (۳۰ روز)', 'en': 'Boost post — AFN 1,000 / month (30 days)'},
  'یوازې د برېښنالیک بدلولو یا لرې کولو لپاره اړین دی.': {'fa': 'فقط برای تغییر یا حذف ایمیل لازم است.', 'en': 'Required only to change or remove your email.'},
  'ویډیو باید تر ۵۰ MB کوچنۍ وي.': {'fa': 'حجم ویدیو باید کمتر از ۵۰ مگابایت باشد.', 'en': 'The video must be smaller than 50 MB.'},
  'د لږ تر لږه Build څخه زړې نسخې به اپ ته دننه نه پرېږدي.': {'fa': 'نسخه‌های قدیمی‌تر از حداقل جوړښت اجازه ورود به برنامه را ندارند.', 'en': 'Versions below the minimum build will be blocked from the app.'},
  'لږ تر لږه Build نمبر (min_version_code)': {'fa': 'حداقل شماره ساخت (min_version_code)', 'en': 'Minimum build number (min_version_code)'},
  'مستقیم APK ډاونلوډ URL': {'fa': 'نشانی مستقیم دانلود نصب فایل', 'en': 'Direct APK download URL'},
  'لوی APK د مستقیم HTTPS لینک له لارې ورکړئ.': {'fa': 'فایل بزرگ نصب فایل را از طریق پیوند مستقیم HTTPS ارائه کنید.', 'en': 'Provide the large APK using a direct HTTPS link.'},
  'اشتراک (بلوټیک)': {'fa': 'اشتراک (تیک آبی)', 'en': 'Subscription'},
  'سپانسر': {'fa': 'تبلیغ', 'en': 'Sponsored'},
  'پریمیم': {'fa': 'پریمیوم', 'en': 'Premium'},
  'خپل پلان وټاکئ': {'fa': 'طرح خود را انتخاب کنید', 'en': 'Choose your plan'},
  'آبي نښه': {'fa': 'نشان آبی', 'en': 'Blue checkmark', 'ar': 'علامة التحقق الزرقاء', 'ur': 'نیلا تصدیقی نشان'},
  'وړیا': {'fa': 'رایگان', 'en': 'Free', 'ar': 'مجاني', 'ur': 'مفت'},
  '۵۰۰ افغانۍ / میاشت': {'fa': '۵۰۰ افغانی / ماه', 'en': 'AFN 500 / month', 'ar': '٥٠٠ أفغاني / شهر', 'ur': '۵۰۰ افغانی / ماہ'},
  'د ادارې له تایید وروسته': {'fa': 'پس از تأیید اداره', 'en': 'After admin approval'},
  '۱۲۰۰۰ افغانۍ / کال · رسنۍ او خبریالان': {'fa': '۱۲٬۰۰۰ افغانی / سال · رسانه‌ها و خبرنگاران', 'en': 'AFN 12,000 / year · Media and journalists'},
  '۶۰۰۰ افغانۍ / کال · دولتي چارواکي': {'fa': '۶٬۰۰۰ افغانی / سال · مقامات دولتی', 'en': 'AFN 6,000 / year · Government officials'},
  'د تایید نښان': {'fa': 'نشان تأیید', 'en': 'Verification badge'},
  'تر ۲۵۰۰۰ تورو اوږد پوسټ': {'fa': 'پست تا ۲۵۰۰۰ حرف', 'en': 'Posts up to 25,000 characters'},
  'د سمون تاریخچه': {'fa': 'تاریخچه ویرایش', 'en': 'Edit history'},
  'پخوانۍ نسخه نشته': {'fa': 'نسخه قبلی وجود ندارد', 'en': 'No earlier version'},
  'ر': {'fa': 'ر', 'en': 'A'},
  'کارن': {'fa': 'کاربر', 'en': 'User'},
  'کور': {'fa': 'خانه', 'en': 'Home'},
  'کشف': {'fa': 'کاوش', 'en': 'Explore'},
  'ستاسو لپاره': {'fa': 'برای شما', 'en': 'For you'},
  'تعقیبوونکي': {'fa': 'دنبال‌کنندگان', 'en': 'Followers'},
  'تعقیب شوي': {'fa': 'دنبال‌شده‌ها', 'en': 'Following'},
  'تعقیب': {'fa': 'دنبال‌شده', 'en': 'Following'},
  'د وتلو لپاره بیا د بېرته تګ تڼۍ ووهئ': {'fa': 'برای خروج دوباره دکمه بازگشت را بزنید', 'en': 'Press back again to exit'},
  'ستاسې ۲۴ ساعته کیسه خپره شوه.': {'fa': 'داستان ۲۴ ساعته شما منتشر شد.', 'en': 'Your 24-hour story was published.'},
  'کیسه': {'fa': 'داستان', 'en': 'Story'},
  'دا کیسه تر ۲۴ ساعتونو وروسته په خپله ختمېږي.': {'fa': 'این داستان پس از ۲۴ ساعت خودکار حذف می‌شود.', 'en': 'This story expires after 24 hours.'},
  'د تعقیب غوښتنه ولېږل شوه.': {'fa': 'درخواست دنبال‌کردن ارسال شد.', 'en': 'Follow request sent.'},
  'د تعقیب غوښتنه واستول شوه.': {'fa': 'درخواست دنبال‌کردن فرستاده شد.', 'en': 'Follow request sent.'},
  'حساب بلاک کول': {'fa': 'مسدود کردن حساب', 'en': 'Block account'},
  'له بلاک وروسته به د دواړو حسابونو تعامل محدود شي.': {'fa': 'پس از مسدودسازی، تعامل هر دو حساب محدود می‌شود.', 'en': 'Blocking will limit interactions between both accounts.'},
  'له ': {'fa': 'از ', 'en': 'Joined '},
  'د پوسټ مخینه': {'fa': 'پیش‌نمایش پست', 'en': 'Post preview'},
  'دا پیغام له خبرو اترو څخه حذف کړئ؟': {'fa': 'این پیام از گفتگو حذف شود؟', 'en': 'Delete this message from the conversation?'},
  'حذف': {'fa': 'حذف', 'en': 'Delete'},
  'په پیغام کې شریکول': {'fa': 'هم‌رسانی در پیام', 'en': 'Share in a message'},
  'لېږل': {'fa': 'ارسال', 'en': 'Send'},
  'بلاک شوي او خاموش شوي': {'fa': 'مسدود و بی‌صداشده‌ها', 'en': 'Blocked and muted'},
  'فعالې ناستې او وسایل': {'fa': 'نشست‌ها و دستگاه‌های فعال', 'en': 'Active sessions and devices'},
  'بلاک شوي حسابونه': {'fa': 'حساب‌های مسدودشده', 'en': 'Blocked accounts'},
  'خاموش شوي حسابونه': {'fa': 'حساب‌های بی‌صداشده', 'en': 'Muted accounts'},
  'د تایید غوښتنه ولېږل شوه.': {'fa': 'درخواست تأیید ارسال شد.', 'en': 'Verification request sent.'},
  'بدلول': {'fa': 'تغییر', 'en': 'Change'},
  'له ټولو وسایلو وتل': {'fa': 'خروج از همه دستگاه‌ها', 'en': 'Log out all devices'},
  'دا کار به په نورو موبایلونو او براوزرونو کې هم ستاسې ناستې بندې کړي.': {'fa': 'این کار نشست شما را در سایر موبایل‌ها و مرورگرها نیز می‌بندد.', 'en': 'This will sign you out on your other phones and browsers.'},
  'ټولې ناستې بندول': {'fa': 'بستن همه نشست‌ها', 'en': 'End all sessions'},
  'دا وسیله': {'fa': 'این دستگاه', 'en': 'This device'},
  'وروستی فعالیت': {'fa': 'آخرین فعالیت', 'en': 'Last activity'},
  'د غوښتنې حالت': {'fa': 'وضعیت درخواست', 'en': 'Request status'},
  'قانوني نوم': {'fa': 'نام قانونی', 'en': 'Legal name'},
  'ډول': {'fa': 'نوع', 'en': 'Type'},
  'د ثبوت لینکونه': {'fa': 'پیوندهای مدرک', 'en': 'Proof links'},
  'د ادارې یادونه': {'fa': 'یادداشت مدیریت', 'en': 'Admin note'},
  'حالت تازه کول': {'fa': 'به‌روزرسانی وضعیت', 'en': 'Refresh status'},
  'د حساب مېنو پرانیستل': {'fa': 'باز کردن منوی حساب', 'en': 'Open account menu'},
  'لټون': {'fa': 'جستجو', 'en': 'Search'},
  'د ۲۴ ساعته کیسې انځور': {'fa': 'تصویر داستان ۲۴ ساعته', 'en': '24-hour story image'},
  'نور انتخابونه': {'fa': 'گزینه‌های بیشتر', 'en': 'More options'},
  'د پوسټ لینک شریکول': {'fa': 'هم‌رسانی پیوند پست', 'en': 'Share post link'},
  'ځواب لغوه کول': {'fa': 'لغو پاسخ', 'en': 'Cancel reply'},
  'خپله تبصره ولیکئ': {'fa': 'نظر خود را بنویسید', 'en': 'Write your comment'},
  'خپل ځواب ولیکئ': {'fa': 'پاسخ خود را بنویسید', 'en': 'Write your reply'},
  'ژباړه وښایاست': {'fa': 'نمایش ترجمه', 'en': 'Translate'},
  'پروفایل وګورئ': {'fa': 'مشاهده نمایه', 'en': 'View profile'},
  'د خبرو اترو نور انتخابونه': {'fa': 'گزینه‌های بیشتر گفتگو', 'en': 'More conversation options'},
  'دې حساب ته اوښتل': {'fa': 'رفتن به این حساب', 'en': 'Switch to this account'},
  'ناسته بنده کړه': {'fa': 'بستن نشست', 'en': 'End session'},
  'د پېژندپاڼې انځور وټاکئ': {'fa': 'تصویر کارت هویت را انتخاب کنید', 'en': 'Choose ID image'},
  'د تایید لپاره اړوند معلومات په تفصیل ولیکئ.': {'fa': 'اطلاعات مربوط برای تأیید را با جزئیات بنویسید.', 'en': 'Write relevant verification details.'},
  'بیا غوښتنه ولېږئ': {'fa': 'ارسال درخواست بازبینی', 'en': 'Submit appeal'},
  'د بیا غوښتنې حالت': {'fa': 'وضعیت درخواست بازبینی', 'en': 'Appeal status'},
  'زما پوسټ یې خوښ کړ': {'fa': 'پست شما را پسندید', 'en': 'liked your post'},
  'ستاسې پوسټ یې بیا خپور کړ': {'fa': 'پست شما را بازنشر کرد', 'en': 'reposted your post'},
  'ستاسې پوسټ ته یې ځواب ورکړ': {'fa': 'به پست شما پاسخ داد', 'en': 'replied to your post'},
  'تاسې یې تعقیب کړل': {'fa': 'شما را دنبال کرد', 'en': 'followed you'},
  'تاسې یې یاد کړي یاست': {'fa': 'شما را نام برد', 'en': 'mentioned you'},
  'تاسې ته یې پیغام ولېږه': {'fa': 'برای شما پیام فرستاد', 'en': 'sent you a message'},
  'نوا ته ښه راغلاست': {'fa': 'به نوا خوش آمدید', 'en': 'Welcome to Nawa'},
  'د حساب د تایید په اړه پرېکړه وشوه': {'fa': 'درباره تأیید حساب تصمیم گرفته شد', 'en': 'An account verification decision was made'},
  'د حساب په اړه مهمه خبرتیا': {'fa': 'اعلان مهم درباره حساب', 'en': 'Important account notice'},
  'دا حساب خصوصي دی. د پوسټونو لیدلو لپاره د تعقیب غوښتنه واستوئ.': {'fa': 'این حساب خصوصی است. برای دیدن پست‌ها درخواست دنبال‌کردن بفرستید.', 'en': 'This account is private. Send a follow request to view posts.'},
  'غوښتنه ومنل شوه.': {'fa': 'درخواست پذیرفته شد.', 'en': 'Request approved.'},
  'پوسټ خپور شو.': {'fa': 'پست منتشر شد.', 'en': 'Post published.'},
  'پوسټ سم شو.': {'fa': 'پست ویرایش شد.', 'en': 'Post updated.'},
  'پوسټ ړنګ شو.': {'fa': 'پست حذف شد.', 'en': 'Post deleted.'},
  'پوسټ پین شو.': {'fa': 'پست سنجاق شد.', 'en': 'Post pinned.'},
  'له پروفایل څخه پین لرې شو.': {'fa': 'سنجاق پست از نمایه برداشته شد.', 'en': 'Post unpinned from profile.'},
  'پوسټ خوښ شو.': {'fa': 'پست پسندیده شد.', 'en': 'Post liked.'},
  'خوښونه بېرته واخیستل شوه.': {'fa': 'پسند لغو شد.', 'en': 'Like removed.'},
  'پوسټ بیا خپور شو.': {'fa': 'پست بازنشر شد.', 'en': 'Post reposted.'},
  'بیاپوسټ بېرته واخیستل شو.': {'fa': 'بازنشر لغو شد.', 'en': 'Repost removed.'},
  'پوسټ خوندي شو.': {'fa': 'پست ذخیره شد.', 'en': 'Post bookmarked.'},
  'له خوندي شوو لرې شو.': {'fa': 'از ذخیره‌ها حذف شد.', 'en': 'Removed from bookmarks.'},
  'پوسټ شریک شو.': {'fa': 'پست هم‌رسانی شد.', 'en': 'Post shared.'},
  'لینک کاپي شو.': {'fa': 'پیوند کاپی شد.', 'en': 'Link copied.'},
  'پروفایل تازه شو.': {'fa': 'نمایه به‌روزرسانی شد.', 'en': 'Profile updated.'},
  'حساب خاموش شو.': {'fa': 'حساب بی‌صدا شد.', 'en': 'Account muted.'},
  'حساب بلاک شو.': {'fa': 'حساب مسدود شد.', 'en': 'Account blocked.'},
  'راپور ولېږل شو.': {'fa': 'گزارش ارسال شد.', 'en': 'Report submitted.'},
  'د خبرتیا اجازه ورکړئ': {'fa': 'اجازه اعلان‌ها را بدهید', 'en': 'Enable notifications'},
  'خبرتیاوې فعالې شوې.': {'fa': 'اعلان‌ها فعال شدند.', 'en': 'Notifications enabled.'},
  'خبرتیاوې فعالې نه شوې.': {'fa': 'اعلان‌ها فعال نشدند.', 'en': 'Notifications were not enabled.'},
  'د حساب نومونه خوندي شوي دي.': {'fa': 'نام حساب‌ها ذخیره شده‌اند.', 'en': 'Account names saved.'},
  'پوسټ': {'fa': 'پست', 'en': 'Post'},
  'خپرول': {'fa': 'انتشار', 'en': 'Publish'},
  'تعقیبول / لغوه کول': {'fa': 'دنبال‌کردن / لغو', 'en': 'Follow / unfollow'},
  'د تبصرې راپور': {'fa': 'گزارش نظر', 'en': 'Report comment'},
  'ما د ': {'fa': 'من ', 'en': 'I have read '},
  ' او ': {'fa': ' و ', 'en': ' and '},
  ' ولوستل او منم.': {'fa': ' را خواندم و می‌پذیرم.', 'en': ' and agree.'},
  'د ادارې ځواب': {'fa': 'پاسخ مدیریت', 'en': 'Admin response'},
  'د بندېدو لامل': {'fa': 'دلیل مسدودسازی', 'en': 'Reason for restriction'},
  'د حساب حالت': {'fa': 'وضعیت حساب', 'en': 'Account status'},
  'قانوني نوم: ': {'fa': 'نام قانونی: ', 'en': 'Legal name: '},
  'ډول: ': {'fa': 'نوع: ', 'en': 'Type: '},
  'د ثبوت لینکونه: ': {'fa': 'پیوندهای مدرک: ', 'en': 'Proof links: '},
  'تفصیلي وضاحت: ': {'fa': 'توضیح کامل: ', 'en': 'Details: '},
  'د ادارې یادونه: ': {'fa': 'یادداشت مدیریت: ', 'en': 'Admin note: '},
  'حالت: ': {'fa': 'وضعیت: ', 'en': 'Status: '},
  'راپور: ': {'fa': 'گزارش: ', 'en': 'Report: '},
  'راپور ورکوونکی: ': {'fa': 'گزارش‌دهنده: ', 'en': 'Reporter: '},
  'د اپ له تړلو وروسته د نوو پیغامونو او یادونو خبرتیاوې.': {'fa': 'اعلان پیام‌ها و اشاره‌های تازه پس از بسته‌شدن برنامه.', 'en': 'Notifications for new messages and mentions when the app is closed.'},
  'لومړی د حساب معلوماتو برخه کې خپل برېښنالیک ثبت کړئ.': {'fa': 'ابتدا ایمیل خود را در بخش اطلاعات حساب ثبت کنید.', 'en': 'First add your email in Account Information.'},
  'ستاسې برېښنالیک په بریالیتوب تایید شو.': {'fa': 'ایمیل شما با موفقیت تأیید شد.', 'en': 'Your email has been verified.'},
  'د تایید کوډ ستاسې ثبت شوي برېښنالیک ته لېږل کېږي.': {'fa': 'کد تأیید به ایمیل ثبت‌شده شما ارسال می‌شود.', 'en': 'The verification code will be sent to your registered email.'},
  'د برېښنالیک پته د سرور له خوا نه ده راګرځول شوې.': {'fa': 'نشانی ایمیل از سرور دریافت نشد.', 'en': 'The email address was not returned by the server.'},
  'ننوځئ': {'fa': 'وارد شوید', 'en': 'Sign in'},
  'حساب جوړ کړئ': {'fa': 'ایجاد حساب', 'en': 'Create account'},
  'نوی حساب جوړ کړئ': {'fa': 'ایجاد حساب جدید', 'en': 'Create a new account'},
  'پټنوم بدل شو. اوس له نوي پټنوم سره ننوځئ.': {'fa': 'گذرواژه تغییر کرد. اکنون با گذرواژه جدید وارد شوید.', 'en': 'Password changed. Sign in with your new password.'},
  'د تایید شپږ عددي کوډ ستاسې برېښنالیک ته ولېږل شو.': {'fa': 'کد شش‌رقمی تأیید به ایمیل شما ارسال شد.', 'en': 'A six-digit verification code was sent to your email.'},
  'د حساب جوړولو لپاره باید لږ تر لږه ۱۶ کلن یاست.': {'fa': 'برای ایجاد حساب باید حداقل ۱۶ سال داشته باشید.', 'en': 'You must be at least 16 years old to create an account.'},
  'د ثبت لپاره باید لږ تر لږه ۱۶ کلن یاست.': {'fa': 'برای ثبت‌نام باید حداقل ۱۶ سال داشته باشید.', 'en': 'You must be at least 16 to register.'},
  'پټنوم': {'fa': 'گذرواژه', 'en': 'Password'},
  'د تایید ۶ عددي کوډ': {'fa': 'کد تأیید ۶ رقمی', 'en': '6-digit verification code'},
  'منل شوی': {'fa': 'پذیرفته‌شده', 'en': 'Approved'},
  'لغوه شوی': {'fa': 'لغوشده', 'en': 'Revoked'},
  'دوام': {'fa': 'ادامه', 'en': 'Continue'},
  'له ۴ شمېرو کوډ سره خپلې خبرې خوندي وساتئ.': {'fa': 'گفتگوهای خود را با رمز ۴ رقمی امن نگه دارید.', 'en': 'Keep your chats private with a 4-digit code.'},
  'نامعلوم': {'fa': 'نامشخص', 'en': 'Unknown', 'ar': 'غير معروف', 'ur': 'نامعلوم'},
  'انځور له کومې لارې واخلئ؟': {'fa': 'تصویر را از کجا انتخاب می‌کنید؟', 'en': 'Choose an image source'},
  'انځور د لوستلو وړ نه دی.': {'fa': 'تصویر قابل خواندن نیست.', 'en': 'The image could not be read.'},
  'انځور لا هم ډېر لوی دی؛ کوچنی انځور وټاکئ.': {'fa': 'تصویر هنوز بسیار بزرگ است؛ تصویر کوچک‌تری انتخاب کنید.', 'en': 'The image is still too large; choose a smaller image.'},
  'دا حساب بېرته ننوتلو ته اړتیا لري؛ بیا یې ورزیات کړئ.': {'fa': 'این حساب نیاز به ورود دوباره دارد؛ آن را دوباره اضافه کنید.', 'en': 'This account needs you to sign in again; add it again.'},
  'له سرور سره اړیکه نشته.': {'fa': 'ارتباط با سرور برقرار نیست.', 'en': 'Cannot connect to the server.'},
  'وضاحت باید لږ تر لږه ۲۰ توري ولري.': {'fa': 'توضیح باید دست‌کم ۲۰ نویسه داشته باشد.', 'en': 'The appeal must contain at least 20 characters.'},
  'ستاسې حساب محدود شوی دی.': {'fa': 'حساب شما محدود شده است.', 'en': 'Your account is restricted.'},
  'کارن نوم ولیکئ.': {'fa': 'نام کاربری را وارد کنید.', 'en': 'Enter your username.'},
  'د زېږون نېټه وټاکئ': {'fa': 'تاریخ تولد را انتخاب کنید', 'en': 'Select your date of birth'},
  'که دا حساب برېښنالیک ولري، د بیا ټاکلو کوډ ورته ولېږل شو.': {'fa': 'اگر این حساب ایمیل ثبت‌شده داشته باشد، کد بازیابی ارسال شده است.', 'en': 'If this account has a registered email, a reset code has been sent.'},
  'د زېږون نېټه ټاکل اړین دي.': {'fa': 'انتخاب تاریخ تولد الزامی است.', 'en': 'Date of birth is required.'},
  'د کارولو شرایط او د ټولنې اصول ومنئ.': {'fa': 'شرایط استفاده و قوانین جامعه را بپذیرید.', 'en': 'Accept the Terms of Use and Community Rules.'},
  'حساب تایید نه شو؛ د سرور ځواب کې د کارن معلومات نشته.': {'fa': 'حساب تأیید نشد؛ پاسخ سرور شامل اطلاعات کاربر نیست.', 'en': 'Sign-in failed: the server response did not include user information.'},
  'نوی پټنوم وټاکئ': {'fa': 'گذرواژه جدید انتخاب کنید', 'en': 'Choose a new password'},
  'ننوتل': {'fa': 'ورود', 'en': 'Sign in'},
  'خپل کارن نوم یا برېښنالیک ولیکئ.': {'fa': 'نام کاربری یا ایمیل خود را وارد کنید.', 'en': 'Enter your username or email.'},
  'هغه شپږ عددي کوډ ولیکئ چې برېښنالیک ته مو راغلی.': {'fa': 'کد شش‌رقمی ارسال‌شده به ایمیل خود را وارد کنید.', 'en': 'Enter the six-digit code sent to your email.'},
  'د نوا لپاره نوی حساب جوړ کړئ.': {'fa': 'برای رسانه افغان حساب جدید بسازید.', 'en': 'Create a new Nawa account.'},
  'خپل حساب ته ننوځئ او له ټولنې سره یوځای شئ.': {'fa': 'وارد حساب خود شوید و به جامعه بپیوندید.', 'en': 'Sign in to your account and join the community.'},
  'کارن نوم (انګلیسي)': {'fa': 'نام کاربری (انگلیسی)', 'en': 'Username (English)'},
  'برېښنالیک': {'fa': 'ایمیل', 'en': 'Email'},
  'حتمي ده؛ عمر باید لږ تر لږه ۱۶ کاله وي.': {'fa': 'الزامی است؛ سن باید دست‌کم ۱۶ سال باشد.', 'en': 'Required; you must be at least 16 years old.'},
  'د حساب معلومات بېرته سمول': {'fa': 'ویرایش دوباره اطلاعات حساب', 'en': 'Edit account details'},
  'کارن نوم یا برېښنالیک': {'fa': 'نام کاربری یا ایمیل', 'en': 'Username or email'},
  'کوډ راولېږئ': {'fa': 'ارسال کد', 'en': 'Send code'},
  'د تایید کوډ ولېږئ': {'fa': 'ارسال کد تأیید', 'en': 'Send verification code'},
  'حساب لرئ؟ ننوتل': {'fa': 'حساب دارید؟ وارد شوید', 'en': 'Already have an account? Sign in'},
  'محرمیت': {'fa': 'حریم خصوصی', 'en': 'Privacy'},
  'شرایط': {'fa': 'شرایط', 'en': 'Terms'},
  'لا تر اوسه پوسټ نشته.': {'fa': 'هنوز پستی وجود ندارد.', 'en': 'No posts yet.'},
  'له پروفایل څخه پین لرې کول': {'fa': 'برداشتن سنجاق از نمایه', 'en': 'Unpin from profile'},
  'پروفایل ته پین کول': {'fa': 'سنجاق‌کردن به نمایه', 'en': 'Pin to profile'},
  'نوا — پوسټ': {'fa': 'رسانه افغان — پست', 'en': 'Nawa — Post'},
  'دا پوسټ ړنګ کړئ؟': {'fa': 'این پست حذف شود؟', 'en': 'Delete this post?'},
  'تبصرې ته ځواب': {'fa': 'پاسخ به دیدگاه', 'en': 'Reply to comment'},
  ' · سم شوی': {'fa': ' · ویرایش‌شده', 'en': ' · edited'},
  'پایله ونه موندل شوه.': {'fa': 'نتیجه‌ای یافت نشد.', 'en': 'No results found.'},
  'نوا — پروفایل': {'fa': 'رسانه افغان — نمایه', 'en': 'Nawa — Profile'},
  'پروفایل لینک شریک شو.': {'fa': 'پیوند نمایه هم‌رسانی شد.', 'en': 'Profile link shared.'},
  'پروفایل ونه موندل شو': {'fa': 'نمایه پیدا نشد', 'en': 'Profile not found'},
  'سره یوځای شوی': {'fa': 'پیوسته‌شده', 'en': 'Joined'},
  'دا شخصي حساب دی. د پوسټونو لیدلو لپاره د تعقیب غوښتنه واستوئ.': {'fa': 'این حساب خصوصی است. برای دیدن پست‌ها درخواست دنبال‌کردن بفرستید.', 'en': 'This account is private. Send a follow request to view posts.'},
  'دا لېست تش دی.': {'fa': 'این فهرست خالی است.', 'en': 'This list is empty.'},
  'د سر انځور وټاکئ': {'fa': 'تصویر جلد را انتخاب کنید', 'en': 'Choose cover image'},
  'د پروفایل انځور وټاکئ': {'fa': 'تصویر نمایه را انتخاب کنید', 'en': 'Choose profile photo'},
  'یو کارن': {'fa': 'یک کاربر', 'en': 'A user'},
  'ستاسې پوسټ یې خوښ کړ': {'fa': 'پست شما را پسندید', 'en': 'liked your post'},
  'ستاسې پوسټ یې اقتباس کړ': {'fa': 'از پست شما نقل‌قول کرد', 'en': 'quoted your post'},
  'ستاسې د تعقیب غوښتنه ومنل شوه': {'fa': 'درخواست دنبال‌کردن شما پذیرفته شد', 'en': 'Your follow request was accepted'},
  'د خبرو اترو له برخې څخه راپور': {'fa': 'گزارش از بخش گفتگو', 'en': 'Reported from the conversation'},
  'لومړی له یوه کارن سره خبرې پیل کړئ.': {'fa': 'ابتدا گفتگو با یک کاربر را آغاز کنید.', 'en': 'Start a conversation with someone first.'},
  'تر اوسه مو پوسټ نه دی خوندي کړی.': {'fa': 'هنوز پستی ذخیره نکرده‌اید.', 'en': 'You have not bookmarked any posts yet.'},
  'حسابونه': {'fa': 'حساب‌ها', 'en': 'Accounts'},
  'امنیت': {'fa': 'امنیت', 'en': 'Security'},
  'د کارولو شرایط': {'fa': 'شرایط استفاده', 'en': 'Terms of Use'},
  'د حساب نومونه په خوندي زېرمه کې ساتل کېږي؛ پټنومونه نه ساتل کېږي او د هر حساب ناسته جلا ده.': {'fa': 'نام حساب‌ها به‌صورت امن ذخیره می‌شوند؛ گذرواژه‌ها ذخیره نمی‌شوند و نشست هر حساب جداست.', 'en': 'Account names are stored securely; passwords are not stored and each account has a separate session.'},
  '۶ عددي کوډ ولیکئ.': {'fa': 'کد ۶ رقمی را وارد کنید.', 'en': 'Enter the 6-digit code.'},
  'برېښنالیک مو تایید شو.': {'fa': 'ایمیل شما تأیید شد.', 'en': 'Your email is verified.'},
  'د حساب پېژندنه': {'fa': 'شناسه حساب', 'en': 'Account identity'},
  'اوس د تعقیب غوښتنه نشته.': {'fa': 'در حال حاضر درخواست دنبال‌کردنی وجود ندارد.', 'en': 'There are no follow requests right now.'},
  'وسیله': {'fa': 'دستگاه', 'en': 'Device'},
  'بلاک لرې کول': {'fa': 'رفع مسدودی', 'en': 'Unblock'},
  'خاموشي لرې کول': {'fa': 'لغو بی‌صداکردن', 'en': 'Unmute'},
  'د پېژندپاڼې انځور (اختیاري، شخصي ساتل کېږي)': {'fa': 'تصویر مدرک هویت (اختیاری، محرمانه نگهداری می‌شود)', 'en': 'ID image (optional, stored privately)'},
  'د پېژندپاڼې انځور وټاکل شو': {'fa': 'تصویر مدرک هویت انتخاب شد', 'en': 'ID image selected'},
  'د راپور ارزونه': {'fa': 'بررسی گزارش', 'en': 'Review report'},
  'بیا غوښتنه منل': {'fa': 'پذیرفتن درخواست بازبینی', 'en': 'Approve appeal'},
  'بیا غوښتنه ردول': {'fa': 'رد درخواست بازبینی', 'en': 'Reject appeal'},
  'غوښتنه منل': {'fa': 'پذیرفتن درخواست', 'en': 'Approve request'},
  'غوښتنه ردول': {'fa': 'رد درخواست', 'en': 'Reject request'},
  'د کارن مدیریت': {'fa': 'مدیریت کاربر', 'en': 'User management'},
  'د پلټنې ثبت یوازې عمومي مدیر لیدلی شي.': {'fa': 'فقط مدیر کل می‌تواند گزارش ممیزی را ببیند.', 'en': 'Only the administrator can view the audit log.'},
  'کارن ونه موندل شو.': {'fa': 'کاربر پیدا نشد.', 'en': 'User not found.'},
  'د تایید غوښتنه نشته.': {'fa': 'درخواست تأییدی وجود ندارد.', 'en': 'No verification requests.'},
  'تر اوسه خوندي شوی حساب نشته.': {'fa': 'هنوز حسابی ذخیره نشده است.', 'en': 'No saved accounts yet.'},
  'د تایید حالت': {'fa': 'وضعیت تأیید', 'en': 'Verification status'},
  'د نوي پوسټونو شمېر': {'fa': 'تعداد پست‌های جدید', 'en': 'New post count'},
  'نوي پوسټونه': {'fa': 'پست‌های جدید', 'en': 'new posts'},
  'د بندېدو لامل: ': {'fa': 'دلیل محدودیت: ', 'en': 'Restriction reason: '},
  'د حساب حالت: ': {'fa': 'وضعیت حساب: ', 'en': 'Account status: '},
  'د ادارې ځواب: ': {'fa': 'پاسخ مدیریت: ', 'en': 'Admin response: '},
  'د بیا غوښتنې حالت: ': {'fa': 'وضعیت درخواست بازبینی: ', 'en': 'Appeal status: '},
  'د تعقیب غوښتنه لېږل شوې.': {'fa': 'درخواست دنبال‌کردن ارسال شد.', 'en': 'Follow request sent.'},
  'پټنوم باید ۸ تر ۷۲ توري وي': {'fa': 'گذرواژه باید ۸ تا ۷۲ نویسه باشد', 'en': 'Password must be 8 to 72 characters'},
  'برېښنالیک نه دی ثبت شوی': {'fa': 'ایمیل ثبت نشده است', 'en': 'No email is registered'},
  'د نوا معلومات': {'fa': 'اطلاعات رسانه افغان', 'en': 'Nawa information'},
  'د حساب نومونه په خوندي زېرمه کې ساتل کېږي؛ د پټنومونو ذخیره نه کېږي او د هر حساب ناسته جلا ده.': {'fa': 'نام حساب‌ها به‌صورت امن نگهداری می‌شوند؛ گذرواژه‌ها ذخیره نمی‌شوند و نشست هر حساب جداست.', 'en': 'Account names are stored securely; passwords are not stored and each account has a separate session.'},
  'د غوښتنې حالت: ': {'fa': 'وضعیت درخواست: ', 'en': 'Request status: '},
  'حساب': {'fa': 'حساب', 'en': 'Account'},
  'تبصره': {'fa': 'نظر', 'en': 'Comment'},
  'حساب محدود شوی دی.': {'fa': 'حساب محدود شده است.', 'en': 'The account is restricted.'},
  'پوسټ حذف شو.': {'fa': 'پست حذف شد.', 'en': 'Post deleted.'},
  'پیغام حذف شو.': {'fa': 'پیام حذف شد.', 'en': 'Message deleted.'},
  'پیغام ولېږل شو.': {'fa': 'پیام ارسال شد.', 'en': 'Message sent.'},
  'د پروفایل لینک شریک شو.': {'fa': 'پیوند نمایه هم‌رسانی شد.', 'en': 'Profile link shared.'},
  'شمېره باید تر ۲۰ تورو کمه وي.': {'fa': 'تعداد باید کمتر از ۲۰ نویسه باشد.', 'en': 'The value must be under 20 characters.'},
  'کارن نوم بدلونونه': {'fa': 'تغییرات نام کاربری', 'en': 'Username changes'},
  'یو کس مو تعقیب کړ.': {'fa': 'یک نفر شما را دنبال کرد.', 'en': 'Someone followed you.'},
  'ستاسې د تعقیب غوښتنه ومنل شوه.': {'fa': 'درخواست دنبال‌کردن شما پذیرفته شد.', 'en': 'Your follow request was accepted.'},
  'تاسې ته نوی پیغام راغی.': {'fa': 'پیام جدیدی برای شما آمده است.', 'en': 'You received a new message.'},
  'تاسې په یوه پوسټ کې یاد شوي یاست.': {'fa': 'در یک پست از شما نام برده شده است.', 'en': 'You were mentioned in a post.'},
  'ستاسې پوسټ ته نوی ځواب راغی.': {'fa': 'پاسخ جدیدی به پست شما آمده است.', 'en': 'Your post received a new reply.'},
  'ستاسې پوسټ ته نوې تبصره راغله.': {'fa': 'دیدگاه جدیدی برای پست شما ثبت شد.', 'en': 'Your post received a new comment.'},
  'او نورو: ': {'fa': 'و دیگران: ', 'en': 'and others: '},
  'نوا خبرتیاوې': {'fa': 'اعلان‌های رسانه افغان', 'en': 'Nawa notifications'},
  'د تعقیب، پیغام، یادونې او ځواب خبرتیاوې': {'fa': 'اعلان‌های دنبال‌کردن، پیام، اشاره و پاسخ', 'en': 'Follow, message, mention and reply notifications'},
  'تاسې نوې خبرتیا لرئ.': {'fa': 'شما اعلان جدیدی دارید.', 'en': 'You have a new notification.'},





















  'بیا پوسټ کړ': {'fa': 'بازنشر کرد', 'en': 'reposted'},

  'د @': {'fa': 'پاسخ به @', 'en': 'Reply to @'},

  ' تبصرې ته ځواب': {'fa': ' پاسخ', 'en': ''},



  'غوښتنه: ': {'fa': 'درخواست: ', 'en': 'Request: '},


  'اعلان ورکوونکی': {'fa': 'تبلیغ‌دهنده', 'en': 'Advertiser'},


  'د سپانسر شوي اعلان غوښتنه نشته.': {'fa': 'درخواست آگهی حمایت‌شده‌ای وجود ندارد.', 'en': 'No sponsored ad requests.'},

  'درول': {'fa': 'توقف', 'en': 'Pause'},

  'د بندېدو لامل:': {'fa': 'دلیل محدودیت:', 'en': 'Restriction reason:'},



  'تعقیبول @': {'fa': 'دنبال کردن @', 'en': 'Follow @'},
  'د پوسټ مخینه: ': {'fa': 'پیش‌نمایش پست: ', 'en': 'Post preview: '},
  'دا پوسټ درسره شریکوم: ': {'fa': 'این پست را با شما به اشتراک می‌گذارم: ', 'en': 'Sharing this post with you: '},
  'وروستی فعالیت: ': {'fa': 'آخرین فعالیت: ', 'en': 'Last active: '},
  'ایا د @': {'fa': 'آیا حساب @', 'en': 'Delete account @'},
  ' حساب او اړوند معلومات حذف کړئ؟ دا کار بېرته نه راګرځي.': {'fa': ' و اطلاعات مربوط به آن حذف شود؟ این کار برگشت‌ناپذیر است.', 'en': ' and its related data? This cannot be undone.'},
  'حساب او اړوند معلومات حذف کړئ؟ دا کار بېرته نه راګرځي.': {'fa': 'حساب و اطلاعات مربوط به آن حذف شود؟ این کار برگشت‌ناپذیر است.', 'en': 'and its related data? This cannot be undone.'},
  'آبي تایید': {'fa': 'نشان آبی', 'en': 'Blue verification', 'ar': 'توثيق أزرق', 'ur': 'بلیو تصدیق'},
  'طلایي تایید': {'fa': 'نشان طلایی', 'en': 'Gold verification', 'ar': 'توثيق ذهبي', 'ur': 'گولڈ تصدیق'},
  'خړه تایید': {'fa': 'نشان خاکستری', 'en': 'Gray verification', 'ar': 'توثيق رمادي', 'ur': 'گرے تصدیق'},
  'د نوا کارکوونکی': {'fa': 'کارمند نوا', 'en': 'Nawa staff', 'ar': 'موظف في نوا', 'ur': 'نوا کا عملہ'},
  'د تایید شوي سازمان غړی': {'fa': 'عضو سازمان تأییدشده', 'en': 'Verified organization member'},
  'د سازمان غړی: ': {'fa': 'عضو سازمان: ', 'en': 'Organization member: '},
  'ویاند': {'fa': 'سخنگو', 'en': 'Spokesperson', 'ar': 'متحدث رسمي', 'ur': 'ترجمان'},
  'بانک: نوی کابل بانک': {'fa': 'بانک: نوی کابل بانک', 'en': 'Bank: New Kabul Bank'},
  'د بانکي تادیې معلومات': {'fa': 'معلومات پرداخت بانکی', 'en': 'Bank payment details'},
  'د حساب شمېره: 94180038': {'fa': 'شماره حساب: 94180038', 'en': 'Account number: 94180038'},
  'د کارت شمېره: 9004 0809 4180 0382': {'fa': 'شماره کارت: 9004 0809 4180 0382', 'en': 'Card number: 9004 0809 4180 0382'},
  'د حساب خاوند: HABIBULLAH': {'fa': 'صاحب حساب: HABIBULLAH', 'en': 'Account holder: HABIBULLAH'},
  'رسید باید اپلوډ شي؛ د حساب د تایید یا اعلان فعالول د مدیر له لاسي تایید وروسته کېږي.': {'fa': 'رسید باید بارگذاری شود؛ تأیید حساب یا فعال‌سازی آگهی پس از بررسی دستی مدیر انجام می‌شود.', 'en': 'Upload a receipt; verification or ad activation only happens after manual admin review.'},
  'د تایید نښه او بیه': {'fa': 'نشان تأیید و قیمت', 'en': 'Verification badge and price'},
  'آبي — وړیا (د ادارې تایید)': {'fa': 'آبی — رایگان (با تأیید مدیریت)', 'en': 'Blue — Free (admin approval)'},
  'طلایي — ۱۰۰۰ افغانۍ / میاشت یا ۱۲۰۰۰ / کال': {'fa': 'طلایی — ۱٬۰۰۰ افغانی / ماه یا ۱۲٬۰۰۰ / سال', 'en': 'Gold — AFN 1,000/month or 12,000/year'},
  'خړه — ۵۰۰ افغانۍ / میاشت یا ۶۰۰۰ / کال': {'fa': 'خاکستری — ۵۰۰ افغانی / ماه یا ۶٬۰۰۰ / سال', 'en': 'Gray — AFN 500/month or 6,000/year'},
  'د تادیې موده': {'fa': 'دوره پرداخت', 'en': 'Payment period'},
  'د ټولو فعالو بلوټیکونو ګډې اسانتیاوې: تر ۲۵،۰۰۰ تورو پوسټونه، تر ۱۰ دقیقو ویډیو، د ځوابونو لومړیتوب او د پوسټونو Bookmark Folders. د Gold/Gray حسابونه د ویډیو ډاونلوډ هم لري.': {'fa': 'امتیازهای مشترک همه نشان‌های فعال: نوشته تا ۲۵٬۰۰۰ نویسه، ویدیو تا ۱۰ دقیقه، اولویت در پاسخ‌ها و پوشه‌های نشانک‌ها. حساب‌های Gold/Gray دانلود ویدیو را نیز دارند.', 'en': 'Shared benefits for all active checkmarks: posts up to 25,000 characters, videos up to 10 minutes, prioritized replies, and bookmark folders. Gold/Gray accounts also have video downloads.', 'ar': 'المزايا المشتركة لجميع علامات التحقق النشطة: منشورات حتى 25,000 حرف، وفيديو حتى 10 دقائق، وأولوية الردود، ومجلدات العلامات المرجعية. تتمتع حسابات Gold/Gray أيضاً بتنزيل الفيديو.', 'ur': 'تمام فعال تصدیقی نشانوں کے مشترکہ فوائد: 25,000 حروف تک پوسٹس، 10 منٹ تک ویڈیوز، جوابات میں ترجیح اور بک مارک فولڈرز۔ Gold/Gray اکاؤنٹس کو ویڈیو ڈاؤن لوڈ کی سہولت بھی حاصل ہے۔'},
  'د Gold/Gray تادیه د رسید له لارې یو ځل تاییدېږي؛ اتومات تمدید نشته او د مودې په پای کې نوی لاسي رسید اړین دی.': {'fa': 'پرداخت Gold/Gray با رسید و به‌صورت دستی تأیید می‌شود؛ تمدید خودکار وجود ندارد و در پایان دوره باید رسید تازه ارائه شود.', 'en': 'Gold/Gray payments are manually verified from a receipt. There is no automatic renewal; submit a new receipt when the term ends.', 'ar': 'يُتحقق من دفع Gold/Gray يدوياً عبر الإيصال. لا يوجد تجديد تلقائي؛ قدّم إيصالاً جديداً عند انتهاء المدة.', 'ur': 'Gold/Gray ادائیگی کی رسید دستی طور پر جانچی جاتی ہے۔ خودکار تجدید نہیں ہوتی؛ مدت ختم ہونے پر نئی رسید جمع کریں۔'},
  'د ویډیو ډاونلوډ اجازه د حساب د ځانګړتیاوو له مخې ورکول کېږي.': {'fa': 'اجازه دانلود ویدیو بر اساس قابلیت‌های حساب شما تعیین می‌شود.', 'en': 'Video download access depends on your account entitlements.', 'ar': 'تعتمد إمكانية تنزيل الفيديو على امتيازات حسابك.', 'ur': 'ویڈیو ڈاؤن لوڈ کی اجازت آپ کے اکاؤنٹ کی سہولیات کے مطابق ہے۔'},
  'د نښو ګټې پرتله کړئ': {'fa': 'مقایسه مزایای نشان‌ها', 'en': 'Compare badge benefits', 'ar': 'مقارنة مزايا الشارات', 'ur': 'بیجز کے فوائد کا موازنہ کریں'},
  'د نښو د ګټو پرتله': {'fa': 'مقایسه مزایای نشان‌ها', 'en': 'Badge benefit comparison', 'ar': 'مقارنة مزايا الشارات', 'ur': 'بیجز کے فوائد کا موازنہ'},
  'ځانګړنه': {'fa': 'ویژگی', 'en': 'Feature', 'ar': 'الميزة', 'ur': 'خصوصیت'},
  'آبي': {'fa': 'آبی', 'en': 'Blue', 'ar': 'أزرق', 'ur': 'نیلا'},
  'طلایي': {'fa': 'طلایی', 'en': 'Gold', 'ar': 'ذهبي', 'ur': 'سنہری'},
  'خړه': {'fa': 'خاکستری', 'en': 'Gray', 'ar': 'رمادي', 'ur': 'سرمئی'},
  'تر ۲۵،۰۰۰ تورو پوسټونه': {'fa': 'نوشته تا ۲۵٬۰۰۰ نویسه', 'en': 'Posts up to 25,000 characters', 'ar': 'منشورات حتى 25,000 حرف', 'ur': '25,000 حروف تک پوسٹس'},
  'تر ۱۰ دقیقو ویډیو': {'fa': 'ویدیو تا ۱۰ دقیقه', 'en': 'Videos up to 10 minutes', 'ar': 'فيديو حتى 10 دقائق', 'ur': '10 منٹ تک ویڈیو'},
  'د ویډیو ډاونلوډ': {'fa': 'دانلود ویدیو', 'en': 'Video downloads', 'ar': 'تنزيل الفيديو', 'ur': 'ویڈیو ڈاؤن لوڈ'},
  'کم اعلانونه': {'fa': 'تبلیغات کمتر', 'en': 'Reduced ads', 'ar': 'إعلانات أقل', 'ur': 'کم اشتہارات'},
  'د نوا ځانګړنو جوړول': {'fa': 'ایجاد امکانات نوا', 'en': 'Create Nawa Innovations', 'ar': 'إنشاء ميزات نوا', 'ur': 'نوا انوویشنز بنائیں'},
  'هو': {'fa': 'بله', 'en': 'Yes', 'ar': 'نعم', 'ur': 'ہاں'},
  'نه': {'fa': 'خیر', 'en': 'No', 'ar': 'لا', 'ur': 'نہیں'},
  'د جوړوونکي عاید یوازې د ۱۸ کلونو او پورته عمر لپاره دی.': {'fa': 'درآمدزایی سازندگان فقط برای افراد ۱۸ سال و بالاتر است.', 'en': 'Creator monetization is available only to people aged 18 or older.', 'ar': 'تحقيق الدخل للمبدعين متاح فقط لمن يبلغون 18 عاماً فأكثر.', 'ur': 'کریئیٹر مونیٹائزیشن صرف 18 سال یا اس سے زیادہ عمر والوں کے لیے ہے۔'},
  'د زېږېدو نېټه نه ده ثبت شوې؛ د عمر شرط نه شي تاییدېدای.': {'fa': 'تاریخ تولد ثبت نشده است؛ شرط سنی قابل تأیید نیست.', 'en': 'Date of birth is not on file, so the age requirement cannot be verified.', 'ar': 'تاريخ الميلاد غير مسجل، لذلك لا يمكن التحقق من شرط العمر.', 'ur': 'تاریخ پیدائش درج نہیں، اس لیے عمر کی شرط کی تصدیق نہیں ہو سکتی۔'},
  'د عاید شرایط لا نه دي پوره': {'fa': 'شرایط درآمد هنوز تکمیل نشده است', 'en': 'Creator eligibility requirements are not met yet', 'ar': 'لم تُستوفَ شروط تحقيق الدخل بعد', 'ur': 'کریئیٹر اہلیت کی شرائط ابھی پوری نہیں ہوئیں'},
  'میاشتنی': {'fa': 'ماهانه', 'en': 'Monthly', 'ar': 'شهري', 'ur': 'ماہانہ'},
  'کلنی': {'fa': 'سالانه', 'en': 'Annual', 'ar': 'سنوي', 'ur': 'سالانہ'},
  'د بانک د تادیې رسید وټاکئ': {'fa': 'رسید پرداخت بانکی را انتخاب کنید', 'en': 'Choose bank payment receipt'},
  'د Gold/Gray تایید لپاره د تادیې رسید ورزیات کړئ.': {'fa': 'برای تأیید Gold/Gray رسید پرداخت را اضافه کنید.', 'en': 'Upload a payment receipt for Gold/Gray verification.'},
  'د Gold/Gray تایید لپاره د بانکي تادیې رسید اړین دی.': {'fa': 'برای تأیید Gold/Gray رسید پرداخت بانکی الزامی است.', 'en': 'A bank receipt is required for Gold/Gray verification.'},
  'د تایید غوښتل شوې کچه: ': {'fa': 'سطح تأیید درخواستی: ', 'en': 'Requested verification tier: '},
  'د تادیې مبلغ: ': {'fa': 'مبلغ پرداخت: ', 'en': 'Payment amount: '},
  'د تادیې حالت: ': {'fa': 'وضعیت پرداخت: ', 'en': 'Payment status: '},
  'د تادیې رسید ونه لوستل شو: ': {'fa': 'رسید پرداخت خوانده نشد: ', 'en': 'Could not read payment receipt: '},
  'د بانکي رسید کتل': {'fa': 'مشاهده رسید بانکی', 'en': 'View bank receipt'},
  'طلایي نښه': {'fa': 'نشان طلایی', 'en': 'Gold checkmark', 'ar': 'علامة التحقق الذهبية', 'ur': 'سنہری تصدیقی نشان'},
  'خړه نښه': {'fa': 'نشان خاکستری', 'en': 'Grey checkmark', 'ar': 'علامة التحقق الرمادية', 'ur': 'سرمئی تصدیقی نشان'},
  'د تایید نښې د اعتبار ورځې': {'fa': 'روزهای اعتبار نشان تأیید', 'en': 'Verification badge validity in days'},
  'ورځې؛ ۳۰ میاشت او ۳۶۵ کال': {'fa': 'روز؛ ۳۰ روز ماه و ۳۶۵ روز سال', 'en': 'Days; 30 for a month and 365 for a year'},
  'د اعتبار ورځې باید له ۱ تر ۳۶۵۰ وي.': {'fa': 'روزهای اعتبار باید بین ۱ و ۳۶۵۰ باشد.', 'en': 'Validity must be between 1 and 3,650 days.'},
  'د زرین سازمان پېژندشمېره': {'fa': 'شناسه سازمان زرین', 'en': 'Gold organization ID'},
  'Organization ID': {'fa': 'شناسه سازمان', 'en': 'Organization ID', 'ps': 'د سازمان پېژندشمېره'},
  'خبریال / رسنۍ': {'fa': 'خبرنگار / رسانه', 'en': 'Journalist / media'},
  'سازمان / شرکت': {'fa': 'سازمان / شرکت', 'en': 'Organization / company'},
  'دولتي چارواکی': {'fa': 'مقام دولتی', 'en': 'Government official'},
  'عمومي مدیر کول': {'fa': 'تبدیل به مدیر عمومی', 'en': 'Promote to admin'},
  'څارونکی کول': {'fa': 'تبدیل به ناظر', 'en': 'Promote to moderator'},
  'عادي کارن ته اړول': {'fa': 'تبدیل به کاربر عادی', 'en': 'Demote to regular user'},
  'آبي تایید ورکول': {'fa': 'اعطای نشان آبی', 'en': 'Grant blue verification'},
  'طلایي تایید ورکول': {'fa': 'اعطای نشان طلایی', 'en': 'Grant gold verification'},
  'خړه تایید ورکول': {'fa': 'اعطای نشان خاکستری', 'en': 'Grant gray verification'},
  'د ویاند نښه ورکول': {'fa': 'اعطای نشان سخنگو', 'en': 'Grant spokesperson badge'},
  'د ویاند نښه لرې کول': {'fa': 'برداشتن نشان سخنگو', 'en': 'Remove spokesperson badge'},
  'له زرین سازمان سره تړل': {'fa': 'اتصال به سازمان زرین', 'en': 'Link to Gold organization'},
  'د سازمان تړاو لرې کول': {'fa': 'قطع ارتباط سازمانی', 'en': 'Unlink organization'},
  'رسید ټاکل شوی؛ بیا بدلول': {'fa': 'رسید انتخاب شده؛ تغییر', 'en': 'Receipt selected; change'},
  'د اعلان د بانک رسید اپلوډ کړئ (حتمي)': {'fa': 'رسید بانکی آگهی را بارگذاری کنید (الزامی)', 'en': 'Upload ad bank receipt (required)'},
  'د اعلان لپاره د بانک د تادیې رسید اړین دی.': {'fa': 'رسید پرداخت بانکی برای آگهی الزامی است.', 'en': 'A bank payment receipt is required for ads.'},
  'بانکي تادیه': {'fa': 'پرداخت بانکی', 'en': 'Bank payment'},
  'blue': {'fa': 'آبی', 'en': 'Blue', 'ps': 'آبي'},
  'gold': {'fa': 'طلایی', 'en': 'Gold', 'ps': 'طلایي'},
  'gray': {'fa': 'خاکستری', 'en': 'Gray', 'ps': 'خړه'},
  'none': {'fa': 'بدون نشان', 'en': 'No badge', 'ps': 'هېڅ'},
  'not_required': {'fa': 'نیازی نیست', 'en': 'Not required', 'ps': 'اړین نه دی'},
  'organization': {'fa': 'سازمان', 'en': 'Organization', 'ps': 'سازمان'},
  'government_official': {'fa': 'مقام دولتی', 'en': 'Government official', 'ps': 'دولتي چارواکی'},
  'د تایید کچه': {'fa': 'سطح تأیید', 'en': 'Verification tier'},
  'رسید ټاکل شوی؛ بدلول': {'fa': 'رسید انتخاب شده؛ تغییر', 'en': 'Receipt selected; change'},
  'د ۱۰۰۰ افغانیو د تادیې رسید اپلوډ کړئ (حتمي)': {'fa': 'رسید پرداخت ۱٬۰۰۰ افغانی را بارگذاری کنید (الزامی)', 'en': 'Upload AFN 1,000 payment receipt (required)'},
  'د بانک د تادیې رسید اپلوډ کړئ (حتمي)': {'fa': 'رسید پرداخت بانکی را بارگذاری کنید (الزامی)', 'en': 'Upload bank payment receipt (required)'},
  'د اعلان د بانک رسید وټاکئ': {'fa': 'رسید بانکی آگهی را انتخاب کنید', 'en': 'Choose ad bank receipt'},
  'او': {'fa': 'و', 'en': 'and'},
  'سپانسر کول': {'fa': 'تبلیغ پست', 'en': 'Boost post'},
  'افغانستان': {'fa': 'افغانستان', 'en': 'Afghanistan'},
  'غوښتنه د ادارې ارزونې ته واستول شوه.': {'fa': 'درخواست برای بررسی مدیریت ارسال شد.', 'en': 'Request submitted for admin review.'},
  'د پوسټ د سپانسر لپاره بانکي رسید اړین دی.': {'fa': 'رسید بانکی برای تبلیغ پست الزامی است.', 'en': 'A bank receipt is required to boost this post.'},

  'اعلان به د مدیر له تایید او د بانک له لاسي تصدیق وروسته فعال شي.': {'fa': 'اعلان پس از تأیید مدیر و تأیید دستی پرداخت بانکی فعال می‌شود.', 'en': 'The ad activates after admin approval and manual bank-payment verification.'},
  'حساب: 94180038': {'fa': 'حساب شماره: 94180038', 'en': 'Account: 94180038'},
  'د ادارې تایید ته لېږل': {'fa': 'ارسال برای تأیید مدیریت', 'en': 'Submit for admin review'},
  'د حساب لرونکی: HABIBULLAH': {'fa': 'صاحب حساب: HABIBULLAH', 'en': 'Account holder: HABIBULLAH'},
  'د پوسټ وده — ۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)': {'fa': 'تبلیغ پست — ۱٬۰۰۰ افغانی / ماه (۳۰ روز)', 'en': 'Boost post — AFN 1,000 / month (30 days)'},
  'د کارت د ختمېدو نېټه نه غواړي.': {'fa': 'تاریخ انقضای کارت لازم نیست.', 'en': 'Card expiry date is not required.'},
  'نوی کابل بانک': {'fa': 'بانک نو کابل', 'en': 'New Kabul Bank'},
  'هدفمنه سیمه': {'fa': 'منطقه هدف', 'en': 'Target region'},
  'هېر شوی پټنوم؟': {'fa': 'گذرواژه را فراموش کرده‌اید؟', 'en': 'Forgot password?'},
  'کارت: 9004 0809 4180 0382': {'fa': 'شماره کارت: 9004 0809 4180 0382', 'en': 'Card: 9004 0809 4180 0382'},
  'د بانک رسید اپلوډ کړئ': {'fa': 'رسید بانکی را بارگذاری کنید', 'en': 'Upload the bank receipt'},
  'د Gold/Gray نښې لپاره د هویت سند هم اپلوډ کړئ.': {'fa': 'برای نشان طلایی/خاکستری، سند هویتی را نیز بارگذاری کنید.', 'en': 'Upload an identity document too for a Gold/Gray badge.'},

  'امنیت او حساب ته لاسرسی': {'fa': 'امنیت و دسترسی به حساب', 'en': 'Security & account access'},
  'لاسرسی، بڼه او ژبې': {'fa': 'دسترس‌پذیری، نمایش و زبان‌ها', 'en': 'Accessibility, display & languages'},
  'د نېټې ژوندۍ بېلګه': {'fa': 'پیش‌نمایش زنده تاریخ', 'en': 'Live calendar preview'},
  'معلومات صادر شول.': {'fa': 'اطلاعات صادر شد.', 'en': 'Data exported.'},
  'رېلز': {'fa': 'ریلز', 'en': 'Reels'},
  'تر اوسه لنډې ویډیوګانې نشته.': {'fa': 'هنوز ویدیوهای کوتاهی وجود ندارد.', 'en': 'No short videos yet.'},
  'ویډیو لرې کړئ، بیا انځورونه وټاکئ.': {'fa': 'ابتدا ویدیو را حذف کنید، سپس تصویر انتخاب کنید.', 'en': 'Remove the video before choosing images.'},
  'د ویډیو لپاره لومړی انځورونه لرې کړئ.': {'fa': 'برای انتخاب ویدیو ابتدا تصویرها را حذف کنید.', 'en': 'Remove images before choosing a video.'},
  'ویډیو باید تر ۵۰ مېګابایټ کوچنۍ وي.': {'fa': 'حجم ویدیو باید کمتر از ۵۰ مگابایت باشد.', 'en': 'The video must be smaller than 50 MB.'},
  'د ویډیو اعظمي موده ۶۰ ثانیې ده.': {'fa': 'حداکثر مدت ویدیو ۶۰ ثانیه است.', 'en': 'The maximum video length is 60 seconds.'},
  'د ویډیو اعظمي موده ۱۰ دقیقې ده.': {'fa': 'حداکثر مدت ویدیو ۱۰ دقیقه است.', 'en': 'The maximum video length is 10 minutes.', 'ar': 'الحد الأقصى لمدة الفيديو 10 دقائق.', 'ur': 'ویڈیو کی زیادہ سے زیادہ مدت 10 منٹ ہے۔'},
  'د پوسټ متن له ټاکلي حد څخه اوږد دی.': {'fa': 'متن پست از حد مجاز بیشتر است.', 'en': 'The post text exceeds the allowed limit.'},
  'ویډیو زیاتول': {'fa': 'افزودن ویدیو', 'en': 'Add video'},
  'ویډیو لرې کول': {'fa': 'حذف ویدیو', 'en': 'Remove video'},
  'دا ویډیو نه شي پرانیستل کېدای.': {'fa': 'این ویدیو باز نمی‌شود.', 'en': 'This video cannot be played.'},
  'د اپلیکیشن تازه کول': {'fa': 'به‌روزرسانی برنامه', 'en': 'App update'},
  'اجباري تازه کول فعالول': {'fa': 'فعال‌سازی به‌روزرسانی اجباری', 'en': 'Require an app update'},
  'د لږ تر لږه جوړښت څخه زړې نسخې به اپ ته دننه نه پرېږدي.': {'fa': 'نسخه‌های قدیمی‌تر از حداقل جوړښت اجازه ورود به برنامه را ندارند.', 'en': 'Versions below the minimum build will be blocked from the app.'},
  'لږ تر لږه جوړښت نمبر (min_version_code)': {'fa': 'حداقل شماره ساخت (min_version_code)', 'en': 'Minimum build number (min_version_code)'},
  'د نوې نسخې نوم': {'fa': 'نام نسخه جدید', 'en': 'Latest version name'},
  'د تازه کولو پیغام': {'fa': 'پیام به‌روزرسانی', 'en': 'Update message'},
  'مستقیم نصب فایل ډاونلوډ پته': {'fa': 'نشانی مستقیم دانلود نصب فایل', 'en': 'Direct APK download URL'},
  'لوی نصب فایل د مستقیم HTTPS لینک له لارې ورکړئ.': {'fa': 'فایل بزرگ نصب فایل را از طریق پیوند مستقیم HTTPS ارائه کنید.', 'en': 'Provide the large APK using a direct HTTPS link.'},
  'امستنې خوندي کړئ': {'fa': 'ذخیره تنظیمات', 'en': 'Save settings'},
  'د اپ د تازه کولو امستنې خوندي شوې.': {'fa': 'تنظیمات به‌روزرسانی برنامه ذخیره شد.', 'en': 'App update settings saved.'},
  'د نوا نوې نسخه اړینه ده': {'fa': 'نسخه جدید رسانه افغان الزامی است', 'en': 'A new Nawa version is required'},
  'د نوا نوې نسخه نصب کړئ.': {'fa': 'نسخه جدید رسانه افغان را نصب کنید.', 'en': 'Install the latest Nawa version.'},
  'نوی اپلیکیشن ډاونلوډ کړئ': {'fa': 'دانلود برنامه جدید', 'en': 'Download the new app'},
  'یوازې MP4 او MOV ویډیوګانې منل کېږي.': {'fa': 'فقط ویدیوهای MP4 و MOV پذیرفته می‌شوند.', 'en': 'Only MP4 and MOV videos are supported.'},
  'پوسټونه تازه نه شول: ': {'fa': 'پست‌ها تازه نشدند: ', 'en': 'Posts could not be refreshed: '},
  'د تایید کچه: ': {'fa': 'سطح تأیید: ', 'en': 'Verification tier: '},
  ' افغانۍ': {'fa': ' افغانی', 'en': ' AFN'},
  'د تادیې رسید ټاکل شوی؛ بدلول': {'fa': 'رسید پرداخت انتخاب شد؛ تغییر', 'en': 'Payment receipt selected; change'},
  'نسخه': {'fa': 'نسخه', 'en': 'Version'},

  'نور ولولئ': {'fa': 'بیشتر بخوانید', 'en': 'Read more'},
  'لږ ولولئ': {'fa': 'کمتر بخوانید', 'en': 'Read less'},
  'ټرېنډ': {'fa': 'ترند', 'en': 'Trending'},
  'موضوع داغ / ټرېنډ': {'fa': 'موضوعات داغ / ترند', 'en': 'Trending'},
  'د حساب ورزیاتولو ستونزه': {'fa': 'خطا در افزودن حساب', 'en': 'Could not add account'},
  'د حساب د پرانیستلو پر مهال تېروتنه': {'fa': 'خطا هنگام باز کردن افزودن حساب', 'en': 'Error opening account sign-in'},
  'تړل': {'fa': 'بستن', 'en': 'Close'},

  'د خبرو خونه / اتاق گفت‌وگو': {'fa': 'اتاق گفت‌وگو', 'en': 'Audio Space'},
  'ژوندۍ خپرونه / پخش زنده': {'fa': 'پخش زنده', 'en': 'Live Video'},
  'یوازې غږیزه ناسته': {'fa': 'نشست فقط صوتی', 'en': 'Audio-only session'},
  'د ژوندۍ ویډیو ناستې': {'fa': 'نشست ویدیوی زنده', 'en': 'Live video session'},
  'د ناستې د پیل، ګډون او پای حالت همغږي کېږي. د واقعي غږ او ژوندۍ ویډیو لپاره د WebRTC/LiveKit رسنیز اتصال جلا تنظیم ته اړتیا لري.': {'fa': 'وضعیت آغاز، پیوستن و پایان نشست همگام می‌شود. برای پخش واقعی صدا و ویدیوی زنده، اتصال WebRTC/LiveKit جداگانه لازم است.', 'en': 'Session start, join and end state is synchronized. Real audio/video streaming still requires a separate WebRTC/LiveKit media connection.'},
  'لېستونه': {'fa': 'فهرست‌ها', 'en': 'Lists'},
  'انجمنونه': {'fa': 'انجمن‌ها', 'en': 'Communities'},
  'نوی لېست': {'fa': 'فهرست جدید', 'en': 'New list'},
  'لېست سمول': {'fa': 'ویرایش فهرست', 'en': 'Edit list'},
  'د لېست نوم': {'fa': 'نام فهرست', 'en': 'List name'},
  
  'عام': {'fa': 'عمومی', 'en': 'Public'},
  'شخصي': {'fa': 'خصوصی', 'en': 'Private'},
  'نوی انجمن جوړول': {'fa': 'ساخت انجمن جدید', 'en': 'Create community'},
  'د انجمن نوم': {'fa': 'نام انجمن', 'en': 'Community name'},
  'د انجمن اصول': {'fa': 'قوانین انجمن', 'en': 'Community rules'},
  'انجمنونه ولټوئ': {'fa': 'جستجوی انجمن‌ها', 'en': 'Search communities'},
  'انجمن پرېښودل': {'fa': 'ترک انجمن', 'en': 'Leave community'},
  'ګډونوال': {'fa': 'شرکت‌کنندگان', 'en': 'Participants'},
  'غړی ورزیاتول': {'fa': 'افزودن عضو', 'en': 'Add member'},
  'غړي اداره کول': {'fa': 'مدیریت اعضا', 'en': 'Manage members'},
  'لېست ړنګول؟': {'fa': 'فهرست حذف شود؟', 'en': 'Delete list?'},
  'دا لېست او د هغه غړي ړنګ شي؟': {'fa': 'این فهرست و اعضای آن حذف شود؟', 'en': 'Delete this list and its members?'},
  'په دې لېست کې پوسټ نشته.': {'fa': 'در این فهرست پستی وجود ندارد.', 'en': 'No posts in this list yet.'},
  'په انجمن کې پوسټ ولیکئ': {'fa': 'در انجمن پست بنویسید', 'en': 'Post in this community'},
  'په دې انجمن کې لا پوسټ نشته.': {'fa': 'هنوز پستی در این انجمن نیست.', 'en': 'No posts in this community yet.'},
  'انجمن': {'fa': 'انجمن', 'en': 'Community'},
  'غړي': {'fa': 'اعضا', 'en': 'members'},
  'ګډون کول': {'fa': 'پیوستن', 'en': 'Join'},
  'تازه کول': {'fa': 'به‌روزرسانی', 'en': 'Refresh'},
  'خپرونه ختمول': {'fa': 'پایان پخش', 'en': 'End session'},
  'ناسته پرېښودل': {'fa': 'ترک نشست', 'en': 'Leave session'},
  'دا ژوندۍ ناسته پای ته رسېدلې ده.': {'fa': 'این نشست زنده پایان یافته است.', 'en': 'This live session has ended.'},

  'ژوندۍ ناستې ومومئ': {'fa': 'یافتن نشست‌های زنده', 'en': 'Browse live sessions'},
  'ژوندۍ ناستې': {'fa': 'نشست‌های زنده', 'en': 'Live sessions'},
  'اوس مهال ژوندۍ ناسته نشته.': {'fa': 'در حال حاضر نشست زنده‌ای نیست.', 'en': 'There are no live sessions right now.'},
  'د انجمن د انځور پته': {'fa': 'نشانی تصویر انجمن', 'en': 'Community avatar URL'},
  'د انجمن د سرليک انځور پته': {'fa': 'نشانی تصویر بنر انجمن', 'en': 'Community banner URL'},
  'د ترتیباتو لټون': {'fa': 'جستجوی تنظیمات', 'en': 'Search settings'},
  'ستاسو حساب': {'fa': 'حساب شما', 'en': 'Your account'},
  'امنیت او لاسرسی': {'fa': 'امنیت و دسترسی حساب', 'en': 'Security and account access'},
  'تایید نښه': {'fa': 'نشان تأیید', 'en': 'Verification'},
  'بڼه او کلیزه': {'fa': 'نمایش و تقویم', 'en': 'Display and calendar'},
  'ژبې': {'fa': 'زبان‌ها', 'en': 'Languages'},
  'حافظه او ډېټا': {'fa': 'مصرف داده و حافظه', 'en': 'Data usage and storage'},
  'نورې سرچینې': {'fa': 'منابع بیشتر', 'en': 'Additional resources'},
  'د پټ نوم بدلول': {'fa': 'تغییر گذرواژه', 'en': 'Change password'},
  'د ډېټا اېکسپورټ': {'fa': 'دریافت نسخه‌ای از داده‌ها', 'en': 'Export data'},
  'د حساب حذفول': {'fa': 'حذف حساب', 'en': 'Delete account'},
  'خاموش شوي او بند شوي حسابونه': {'fa': 'حساب‌های بی‌صدا و مسدودشده', 'en': 'Muted and blocked accounts'},
  'ستاسو د حساب په اړه': {'fa': 'درباره حساب شما', 'en': 'About your account'},
  'د اپلیکېشن ژبه': {'fa': 'زبان برنامه', 'en': 'App language'},
  'د منځپانګې ژبه جلا ده؛ د اپ ژبه د پوسټونو اصلي متن نه ژباړي.': {'fa': 'زبان محتوا جدا است؛ زبان برنامه متن اصلی پست‌ها را ترجمه نمی‌کند.', 'en': 'Content language is separate; changing the app language does not translate original posts.'},
  'د ویډیو اتومات چلېدل': {'fa': 'پخش خودکار ویدیو', 'en': 'Video autoplay'},
  'یوازې د Wi-Fi له لارې': {'fa': 'فقط از طریق Wi-Fi', 'en': 'Wi-Fi only'},
  'په موبایل ډاټا کې د پلی تڼۍ ووهئ.': {'fa': 'برای پخش با داده موبایل، دکمه پخش را بزنید.', 'en': 'Tap play to watch using cellular data.'},
  'Wi-Fi او موبایل ډاټا': {'fa': 'Wi-Fi و داده موبایل', 'en': 'Wi-Fi and cellular data'},
  'ویډیو په دواړو شبکو کې په اتومات ډول چلېږي.': {'fa': 'ویدیو در هر دو شبکه به‌صورت خودکار پخش می‌شود.', 'en': 'Videos autoplay on both network types.'},
  'د انځورونو حافظه': {'fa': 'حافظه تصاویر', 'en': 'Image cache'},
  'د حافظې معلومات': {'fa': 'اطلاعات حافظه', 'en': 'Cache information'},
  'مخکیني انځورونه': {'fa': 'تصاویر پیش‌نمایش', 'en': 'Preview images'},
  'په حافظه کې انځورونه': {'fa': 'تصاویر بارشده', 'en': 'Loaded images'},
  'د انځورونو حافظه پاکول': {'fa': 'پاک کردن حافظه تصاویر', 'en': 'Clear image cache'},
  'د مرستې مرکز': {'fa': 'مرکز راهنما', 'en': 'Help center'},
  'د کوکیز تګلاره': {'fa': 'سیاست کوکی‌ها', 'en': 'Cookie policy'},
  'قانوني معلومات': {'fa': 'اطلاعات حقوقی', 'en': 'Legal information'},
  'د اپ نسخه': {'fa': 'نسخه برنامه', 'en': 'App version'},
  'د نسخې معلومات لوستل کېږي...': {'fa': 'در حال خواندن اطلاعات نسخه...', 'en': 'Reading version information...'},
  'د خپل حساب معلومات په فایل کې صادر او له نورو اپونو سره یې شریک کړئ.': {'fa': 'اطلاعات حساب خود را در فایل صادر و با برنامه‌های دیگر هم‌رسانی کنید.', 'en': 'Export your account data to a file and share it with other apps.'},
  'اېکسپورټ کول': {'fa': 'دریافت داده‌ها', 'en': 'Export data'},
  'چمتو کېږي...': {'fa': 'در حال آماده‌سازی...', 'en': 'Preparing...'},
  'دا کار نه بېرته راګرځي. د حساب د حذف تایید کوئ؟': {'fa': 'این کار برگشت‌پذیر نیست. حذف حساب را تأیید می‌کنید؟', 'en': 'This action cannot be undone. Confirm account deletion?'},
  'د حساب حذفول به ستاسې حساب او اړوند معلومات لرې کړي.': {'fa': 'حذف حساب، حساب و اطلاعات مرتبط را پاک می‌کند.', 'en': 'Deleting your account removes your account and related information.'},
  'دوام / پټ نوم بدلول': {'fa': 'ادامه / تغییر گذرواژه', 'en': 'Continue / update password'},
  'پټ نوم مو بدل شو.': {'fa': 'گذرواژه شما تغییر کرد.', 'en': 'Your password was changed.'},
  'ژوندۍ': {'fa': 'زنده', 'en': 'LIVE'},
  'د خبرو خونه': {'fa': 'اتاق گفتگو', 'en': 'Space'},
  'ژوندۍ خپرونه': {'fa': 'پخش زنده', 'en': 'Live Video'},
  'پټ نوم مو هېر شوی؟': {'fa': 'گذرواژه را فراموش کرده‌اید؟', 'en': 'Forgot password?'},
  'وتل': {'fa': 'خروج', 'en': 'Log out'},
  'لاسرسی وړتیا': {'fa': 'دسترس‌پذیری', 'en': 'Accessibility'},
  'د لیکنې اندازه': {'fa': 'اندازه متن', 'en': 'Text size'},
  'دا د لیکنې اندازې یوه بېلګه ده. د سلایډر په ښکلولو سره په ټول اپ کې متن لوی یا واړه کېږي.': {'fa': 'این نمونه‌ای از اندازه متن است. با حرکت دادن لغزنده، متن در کل برنامه بزرگ یا کوچک می‌شود.', 'en': 'This is a text size preview. Moving the slider resizes text across the app.'},
  'اصلي اندازه': {'fa': 'اندازه پیش‌فرض', 'en': 'Default size'},
  'د حرکت کمول': {'fa': 'کاهش حرکت', 'en': 'Reduce motion'},
  'په اپ کې د انیمېشنونو او لېږدېدونکو اغېزو اندازه کمېږي.': {'fa': 'میزان انیمیشن‌ها و جلوه‌های انتقالی در برنامه کاهش می‌یابد.', 'en': 'Limits animations and transition effects in the app.'},
  'د رسنۍ او شبکې لنډمهاله ذخیره': {'fa': 'حافظه پنهان رسانه و شبکه', 'en': 'Media and network cache'},
  'ټوله ذخیره پاکول': {'fa': 'پاک کردن همه فضای ذخیره‌سازی', 'en': 'Clear all storage'},
  'ستاسو حساب، پوسټونه او امستنې نه ړنګېږي.': {'fa': 'حساب، پست‌ها و تنظیمات شما حذف نمی‌شوند.', 'en': 'Your account, posts and settings are not deleted.'},
  'ذخیره پاکه شوه.': {'fa': 'فضای ذخیره‌سازی پاک شد.', 'en': 'Storage cleared.'},
  'د حساب ډاټا': {'fa': 'داده‌های حساب', 'en': 'Account data'},
  'خوندي پوسټونه': {'fa': 'پست‌های محافظت‌شده', 'en': 'Protected posts'},
  'د حساب جوړېدو نېټه': {'fa': 'تاریخ ایجاد حساب', 'en': 'Account creation date'},
  'د پټ کوډ بدلول': {'fa': 'تغییر گذرنویسه', 'en': 'Change passcode'},
  'اوسنی پټ کوډ ولیکئ': {'fa': 'گذرنویسه فعلی را وارد کنید', 'en': 'Enter your current passcode'},
  'نوی پټ کوډ جوړ کړئ': {'fa': 'گذرنویسه جدید بسازید', 'en': 'Create a new passcode'},
  'پټ کوډ تایید کړئ': {'fa': 'گذرنویسه را تأیید کنید', 'en': 'Confirm your passcode'},
  'د دوام لپاره خپل اوسنی څلور رقمي پټ کوډ ولیکئ.': {'fa': 'برای ادامه، گذرنویسه چهاررقمی فعلی را وارد کنید.', 'en': 'Enter your current 4-digit passcode to continue.'},
  'دا کوډ ستاسو د پیغامونو د خوندیتوب لپاره کارول کېږي.': {'fa': 'این رمز برای محافظت از پیام‌های شما استفاده می‌شود.', 'en': 'This code is used to protect your messages.'},
  'د تایید لپاره همدا کوډ بیا ولیکئ.': {'fa': 'برای تأیید، همان رمز را دوباره وارد کنید.', 'en': 'Enter the same code again to confirm.'},
  'پټ کوډ مو په بریالیتوب بدل شو.': {'fa': 'گذرنویسه شما با موفقیت تغییر کرد.', 'en': 'Your passcode was changed successfully.'},
  'د پیغام غوښتنې': {'fa': 'درخواست‌های پذیرش پیام', 'en': 'Message requests'},
  'د خلاص سرچینې جوازونه': {'fa': 'مجوزهای متن‌باز', 'en': 'Open source licenses'},
  'اصلي پوسټ حذف شوی یا نور شتون نه لري.': {'fa': 'پست اصلی حذف شده یا دیگر در دسترس نیست.', 'en': 'The original post was deleted or is no longer available.'},
  'دا حساب محدود شوی دی.': {'fa': 'این حساب محدود شده است.', 'en': 'This account is restricted.'},
  'حساب غیرفعال شوی دی.': {'fa': 'حساب غیرفعال شده است.', 'en': 'This account is deactivated.'},


  'د فعالولو لپاره پټنوم': {'fa': 'گذرواژه برای فعال‌سازی', 'en': 'Password to enable'},
  'د بندولو لپاره پټنوم': {'fa': 'گذرواژه برای غیرفعال‌سازی', 'en': 'Password to disable'},
  'تأیید': {'fa': 'تأیید', 'en': 'Confirm'},
  'دوه‌پړاویز امنیت (ایمیل)': {'fa': 'امنیت دومرحله‌ای (ایمیل)', 'en': 'Two-factor authentication (Email)'},
  'دوه پړاویز امنیت (ایمیل)': {'fa': 'امنیت دومرحله‌ای (ایمیل)', 'en': 'Two-factor authentication (Email)'},
  'اړین: ۵۰۰ تعقیبوونکي، ۵ پوسټونه او ۱۰۰۰۰ لیدنې په ۳۰ ورځو کې.': {'fa': 'مورد نیاز: ۵۰۰ دنبال‌کننده، ۵ پست و ۱۰۰۰۰ بازدید در ۳۰ روز.', 'en': 'Required: 500 followers, 5 posts, and 10,000 views in 30 days.'},
  'پوسټونه (۳۰ ورځې)': {'fa': 'پست‌ها (۳۰ روز)', 'en': 'Posts (30 days)'},
  'لیدنې (۳۰ ورځې)': {'fa': 'بازدیدها (۳۰ روز)', 'en': 'Views (30 days)'},
  'تعاملات': {'fa': 'تعاملات', 'en': 'Engagements'},
  'عاید او پیسې': {'fa': 'درآمد و پرداخت‌ها', 'en': 'Revenue & payouts'},
  'ټول تایید شوی عاید': {'fa': 'کل درآمد تأییدشده', 'en': 'Total verified earnings'},
  'د ایستلو وړ اندازه': {'fa': 'مبلغ قابل برداشت', 'en': 'Withdrawable balance'},
  'فعال ګډونوال': {'fa': 'مشترکین فعال', 'en': 'Active subscribers'},
  'د پیسو ایستلو غوښتنه': {'fa': 'درخواست برداشت وجه', 'en': 'Request payout'},
  'اندازه په افغانیو': {'fa': 'مبلغ به افغانی', 'en': 'Amount in AFN'},
  'د ترلاسه کولو لاره': {'fa': 'روش دریافت', 'en': 'Payout method'},
  'بانکي حساب': {'fa': 'حساب بانکی', 'en': 'Bank account'},
  'د ترلاسه کولو معلومات': {'fa': 'مشخصات دریافت', 'en': 'Payout details'},
  'افغانۍ': {'fa': 'افغانی', 'en': 'AFN'},
  'د حسابونو بدلول': {'fa': 'تغییر حساب‌ها', 'en': 'Switch accounts'},
  'اړوند': {'fa': 'مرتبط', 'en': 'Relevant'},
  'حساب تعقیب شو.': {'fa': 'حساب دنبال شد.', 'en': 'Account followed.'},
  'تعقیب کړئ': {'fa': 'دنبال کردن', 'en': 'Follow'},
  'تعقیب شوی': {'fa': 'دنبال‌شده', 'en': 'Following'},
  'تعقیبوئ': {'fa': 'دنبال می‌کنید', 'en': 'Following'},
  'بېرته تعقیب': {'fa': 'دنبال کردن متقابل', 'en': 'Follow back'},
  'غوښتنه شوې': {'fa': 'درخواست‌شده', 'en': 'Requested'},
  'نشست‌ها و دستگاه‌های فعال': {'fa': 'نشست‌ها و دستگاه‌های فعال', 'en': 'Active sessions & devices'},
  'حساب‌های ذخیره‌شده': {'fa': 'حساب‌های ذخیره‌شده', 'en': 'Saved accounts'},

  'ورځ': {'fa': 'روز', 'en': 'd'},
  'خاموشې شوې کلمې': {'fa': 'کلمات بی‌صداشده', 'en': 'Muted words'},
  'د غلي شویو خبرتیاوو فلټر': {'fa': 'فیلتر اعلان‌های بی‌صدا', 'en': 'Muted notifications filter'},
  'د والدینو کنټرول': {'fa': 'کنترل والدین', 'en': 'Parental controls'},
  'هېواد (Country)': {'fa': 'کشور (Country)', 'en': 'Country'},
  'نښې / برچسبونه (Labels)': {'fa': 'برچسب‌ها (Labels)', 'en': 'Labels'},
  'د ټولنې یادونه ولیکئ': {'fa': 'یادداشت انجمن را بنویسید', 'en': 'Write a community note'},
  'د ټولنې یادونې': {'fa': 'یادداشت‌های انجمن', 'en': 'Community notes'},
  'ولېږئ': {'fa': 'ارسال کنید', 'en': 'Submit'},
  'اړین:': {'fa': 'مورد نیاز:', 'en': 'Required:'},
  'بله لاره': {'fa': 'روش دیگر', 'en': 'Other method'},
  'حالت:': {'fa': 'وضعیت:', 'en': 'Status:'},
  'حواله': {'fa': 'حواله', 'en': 'Bank transfer'},
  'د جوړوونکي ملاتړ': {'fa': 'حمایت از سازنده', 'en': 'Creator support'},
  'د جوړوونکي ګډون': {'fa': 'اشتراک سازنده', 'en': 'Creator subscription'},
  'د پیسو ایستلو تاریخچه': {'fa': 'تاریخچه برداشت‌ها', 'en': 'Payout history'},
  'د ګډون موده': {'fa': 'مدت اشتراک', 'en': 'Subscription duration'},
  'رسید به د ادارې له خوا په لاس وکتل شي. تر تایید مخکې پیسې عاید نه ګڼل کېږي.': {'fa': 'رسید به‌صورت دستی توسط مدیریت بررسی می‌شود. پیش از تأیید، مبلغ درآمد محسوب نمی‌شود.', 'en': 'Receipt is reviewed manually by admins before counting as earnings.'},
  'موبایل پیسې': {'fa': 'پول موبایل', 'en': 'Mobile money'},
  'یو ځل ملاتړ': {'fa': 'حمایت یک‌باره', 'en': 'One-time tip'},
  'خوندي خبرې اترې': {'fa': 'گفتگوی امن', 'en': 'Encrypted chat'},
  'د پټ کوډ بیا رغونه': {'fa': 'بازیابی گذرنویسه', 'en': 'Reset passcode'},

  'غږیز پیغام ·': {'fa': 'پیام صوتی ·', 'en': 'Voice message ·'},
  'نوی ۴ عددي پټ کوډ': {'fa': 'گذرنویسه ۴ رقمی جدید', 'en': 'New 4-digit passcode'},
  'پټ کوډ مو هېر شوی؟': {'fa': 'گذرنویسه خود را فراموش کرده‌اید؟', 'en': 'Forgot your passcode?'},
  'ایا غواړئ له دې ګروپ څخه ووځئ؟': {'fa': 'آیا می‌خواهید از این گروه خارج شوید؟', 'en': 'Leave this group?'},
  'ثبتول': {'fa': 'ثبت کردن', 'en': 'Save'},
  'د غړي اداره': {'fa': 'مدیریت عضو', 'en': 'Manage member'},
  'د ګروپ خاوند ټاکل': {'fa': 'تعیین مالک گروه', 'en': 'Make group owner'},
  'د ګروپ غړي': {'fa': 'اعضای گروه', 'en': 'Group members'},
  'د ګروپ نور انتخابونه': {'fa': 'گزینه‌های بیشتر گروه', 'en': 'More group options'},
  'د ګروپ نوم بدلول': {'fa': 'تغییر نام گروه', 'en': 'Rename group'},
  'دا ګروپ په پای تر پای ډول کوډ شوی دی.': {'fa': 'این گروه به‌صورت سرتاسری رمزگذاری شده است.', 'en': 'This group is end-to-end encrypted.'},
  'غبرګون وټاکئ': {'fa': 'واکنش را انتخاب کنید', 'en': 'Choose reaction'},
  'غړی لرې کول': {'fa': 'حذف عضو', 'en': 'Remove member'},
  'له ګروپ څخه وتل': {'fa': 'خروج از گروه', 'en': 'Leave group'},
  'نوی غړی ورزیاتول': {'fa': 'افزودن عضو جدید', 'en': 'Add member'},
  'نوی نوم': {'fa': 'نام جدید', 'en': 'New name'},
  'پیغام حذف کول': {'fa': 'حذف پیام', 'en': 'Delete message'},
  'پیغام ولیکئ…': {'fa': 'پیام بنویسید…', 'en': 'Write a message…'},
  'ځواب ورکول': {'fa': 'پاسخ دادن', 'en': 'Reply'},
  'ګروپ ته نوی غړی ورزیاتول': {'fa': 'افزودن عضو جدید به گروه', 'en': 'Add new member to group'},
  'د ماشوم لپاره کوډ جوړ کړه': {'fa': 'برای کودک کد بسازید', 'en': 'Create code for child'},
  'ستاسې حساب د والدینو تر کنټرول لاندې دی.': {'fa': 'حساب شما تحت کنترل والدین است.', 'en': 'Your account is under parental controls.'},
  'منم او نښلوم': {'fa': 'می‌پذیرم و متصل می‌شوم', 'en': 'Accept & link'},
  'نښلول پرې کړه': {'fa': 'قطع اتصال', 'en': 'Unlink'},
  'ورځنۍ دقیقې (۰ = بې حده)': {'fa': 'دقایق روزانه (۰ = نامحدود)', 'en': 'Daily minutes (0 = unlimited)'},
  'کوډ': {'fa': 'کد', 'en': 'Code'},
  'پېش‌لیکونه او هغه فایلونه چې اپ ورته اړتیا لري.': {'fa': 'پیش‌نویس‌ها و فایل‌هایی که برنامه به آن‌ها نیاز دارد.', 'en': 'Drafts and files needed by the app.'},
  'اصلي متن وښایاست': {'fa': 'نمایش متن اصلی', 'en': 'Show original'},
  'ژباړل کېږي...': {'fa': 'در حال ترجمه...', 'en': 'Translating...'},
  'ژباړه ونه شوه': {'fa': 'ترجمه انجام نشد', 'en': 'Translation failed'},
  'له {lang} ژباړل شوی': {'fa': 'ترجمه شده از {lang}', 'en': 'Translated from {lang}'},
  'انګلیسي': {'fa': 'انگلیسی', 'en': 'English'},
  'دري / فارسي': {'fa': 'دری / فارسی', 'en': 'Persian'},
  'ترکي': {'fa': 'ترکی', 'en': 'Turkish'},
  'فرانسوي': {'fa': 'فرانسوی', 'en': 'French'},
  'جرمني': {'fa': 'آلمانی', 'en': 'German'},
  'روسي': {'fa': 'روسی', 'en': 'Russian'},
  'هسپانوي': {'fa': 'اسپانیایی', 'en': 'Spanish'},
  'هندي': {'fa': 'هندی', 'en': 'Hindi'},
  'چینايي': {'fa': 'چینی', 'en': 'Chinese'},
  'بله ژبه': {'fa': 'زبان دیگر', 'en': 'another language'},
  'د اپ فونټونه (اډمین)': {'fa': 'فونت‌های برنامه (ادمین)', 'en': 'App Fonts (Admin)'},
  'د ټولو کارنانو لپاره ۵۰ فونټونه': {'fa': '۵۰ فونت برای همه کاربران', 'en': '50 fonts per language for all users'},
  'ټولو ژبو ته یې وټاکئ': {'fa': 'اعمال برای همه زبان‌ها', 'en': 'Apply to all languages'},
  'فونټ د ټولو کارنانو لپاره بدل شو': {'fa': 'فونت برای همه کاربران تغییر یافت', 'en': 'Font updated for all users'},
  'په فونټونو کې لټون...': {'fa': 'جستجو در فونت‌ها...', 'en': 'Search fonts...'},
  'ځواب ولیکئ': {'fa': 'پاسخ بنویسید', 'en': 'Write a reply'},
  'بیا پوسټ': {'fa': 'بازنشر', 'en': 'Repost'},
  'په دې پاڼه کې لومړیتوب خبرتیا نشته.': {'fa': 'در این صفحه اعلان اولویت‌داری وجود ندارد.', 'en': 'No priority notifications on this page.'},
  'ستاسې لپاره غوره شوی پوسټ': {'fa': 'پست برگزیده برای شما', 'en': 'Highlighted for you'},
  'د نوا خبرتیاوې': {'fa': 'اعلان‌های نوا', 'en': 'Nawa notifications'},
  'د ټولنیزو خبرتیاوو ډله': {'fa': 'گروه اعلان‌های اجتماعی', 'en': 'Social notifications'},
  'اوس تاسو تعقیبوي': {'fa': 'اکنون شما را دنبال می‌کند', 'en': 'followed you'},
  'خوښ شو': {'fa': 'پسندید', 'en': 'liked your post'},
  'ستاسو پوسټ ته ځواب ورکړ': {'fa': 'به پست شما پاسخ داد', 'en': 'replied to your post'},
  'نوی پیغام': {'fa': 'پیام جدید', 'en': 'New message'},
  'ستاسو پوسټ بیا خپور کړ': {'fa': 'پست شما را بازنشر کرد', 'en': 'reposted your post'},
  'ستاسو پوسټ نقل قول کړ': {'fa': 'پست شما را نقل‌قول کرد', 'en': 'quoted your post'},
  'ستاسې پوسټ یې خوښ کړ.': {'fa': 'پست شما را پسندید.', 'en': 'Liked your post.'},
  'ستاسې پوسټ ته یې تبصره یا ځواب ولیکه.': {'fa': 'به پست شما نظر یا پاسخ نوشت.', 'en': 'Replied to your post.'},
  'تاسې یې تعقیب کړئ.': {'fa': 'شما را دنبال کرد.', 'en': 'Followed you.'},
  'ستاسې د تعقیب غوښتنه یې ومنله.': {'fa': 'درخواست دنبال کردن شما را پذیرفت.', 'en': 'Accepted your follow request.'},
  'تاسې یې په یوه خپرونه کې یاد کړئ.': {'fa': 'شما را در یک پست منشن کرد.', 'en': 'Mentioned you in a post.'},
  'ستاسې پوسټ یې بیا خپور کړ.': {'fa': 'پست شما را بازنشر کرد.', 'en': 'Reposted your post.'},
  'تاسې ته نوې خبرتیا راغلې ده.': {'fa': 'اعلان جدیدی برای شما آمده است.', 'en': 'You have a new notification.'},



  'د آبي نښې پېژندنه': {'fa': 'نشان آبی برای حساب‌های واجد شرایط اشخاص یا سازمان‌ها است. نوا نام و تصویر نمایه، فعالیت واقعی، اطلاعات تماس تأییدشده و نبود نشانه‌های جعل یا هرزنامه را بررسی می‌کند. این نشان به معنای تأیید دیدگاه‌ها یا موضع حساب نیست.', 'en': 'The blue checkmark is for eligible individual or organization accounts. Nawa reviews the account name and profile photo, genuine activity, confirmed contact details, and signs of impersonation or spam. The checkmark does not mean Nawa endorses the account’s views.', 'ar': 'علامة التحقق الزرقاء للحسابات المؤهلة للأفراد أو المؤسسات. تراجع نوا الاسم وصورة الملف والنشاط الحقيقي ومعلومات الاتصال المؤكدة ومؤشرات الانتحال أو الرسائل المزعجة. ولا تعني العلامة أن نوا تؤيد آراء الحساب.', 'ur': 'نیلا تصدیقی نشان اہل افراد یا اداروں کے اکاؤنٹس کے لیے ہے۔ نوا نام، پروفائل تصویر، حقیقی سرگرمی، تصدیق شدہ رابطہ معلومات اور جعل سازی یا اسپام کی علامات کا جائزہ لیتا ہے۔ یہ نشان اکاؤنٹ کے خیالات کی توثیق نہیں کرتا۔'},
  'د طلایي نښې پېژندنه': {'fa': 'نشان طلایی فقط برای حساب اصلی یک کسب‌وکار، شرکت یا سازمان رسمی و غیرانتفاعی است؛ نه برای هر کارمند یا خبرنگار. سازمان باید هویت قانونی، نماینده مجاز و ارتباط روشن با وب‌سایت و ایمیل رسمی خود را ثابت کند. تصویر نمایه حساب اصلی سازمان مربعی است.', 'en': 'The gold checkmark is only for the primary account of an official business, company, or nonprofit organization—not for each employee or journalist. The organization must prove its legal identity, authorized representative, and connection to its official website and email domain. The organization profile uses a square avatar.', 'ar': 'العلامة الذهبية مخصصة للحساب الرئيسي لشركة أو مؤسسة رسمية أو غير ربحية، وليست لكل موظف أو صحفي. يجب على المؤسسة إثبات هويتها القانونية وممثلها المخول وارتباطها بموقعها وبريدها الرسميين. ويستخدم الحساب المؤسسي صورة ملف مربعة.', 'ur': 'سنہری نشان صرف کسی کاروبار، کمپنی یا سرکاری/غیر منافع بخش ادارے کے اصل اکاؤنٹ کے لیے ہے، ہر ملازم یا صحافی کے لیے نہیں۔ ادارے کو قانونی شناخت، مجاز نمائندے اور اپنی سرکاری ویب سائٹ و ای میل ڈومین سے تعلق ثابت کرنا ہوگا۔ ادارے کی پروفائل تصویر مربع ہوتی ہے۔'},
  'د خړې نښې پېژندنه': {'fa': 'نشان خاکستری برای حساب‌های رسمی نهادهای دولتی و چندجانبه و مقام‌های واجد شرایط است. این گروه می‌تواند وزارت‌ها، نهادهای دولتی، مجلس‌ها، سفارت‌ها، سازمان‌های بین‌المللی دولتی و مقام‌های ارشد واجد شرایط را شامل شود. عنوان شغلی و اختیار رسمی باید با اسناد معتبر بررسی شود.', 'en': 'The grey checkmark is for official government and multilateral organization accounts and eligible public officials. This may include ministries, government agencies, legislatures, embassies, international governmental organizations, and eligible senior officials. The person’s current office and authority must be verified with reliable evidence.', 'ar': 'العلامة الرمادية للحسابات الرسمية للجهات الحكومية والمتعددة الأطراف والمسؤولين المؤهلين. وقد تشمل الوزارات والهيئات الحكومية والمجالس التشريعية والسفارات والمنظمات الحكومية الدولية وكبار المسؤولين المؤهلين. يجب التحقق من المنصب والصلاحية الحالية بأدلة موثوقة.', 'ur': 'سرمئی نشان سرکاری اور کثیرالجہتی اداروں کے سرکاری اکاؤنٹس اور اہل عوامی عہدیداروں کے لیے ہے۔ اس میں وزارتیں، سرکاری محکمے، قانون ساز ادارے، سفارت خانے، بین الاقوامی سرکاری تنظیمیں اور اہل اعلیٰ عہدیدار شامل ہو سکتے ہیں۔ موجودہ عہدے اور اختیار کی قابلِ اعتماد ثبوت سے تصدیق ضروری ہے۔'},
  'د وابستګۍ نښې پېژندنه': {'fa': 'این وابستگی با تأیید مدیر مجاز سازمان برقرار می‌شود و همان مدیر می‌تواند آن را حذف کند.', 'en': 'An authorized organization admin can add or remove the affiliation.', 'ar': 'يمكن لمسؤول مخول في المؤسسة إضافة الانتساب أو إزالته.', 'ur': 'ادارے کا مجاز منتظم اس وابستگی کو شامل یا ختم کر سکتا ہے۔'},
  'د نوا کارکوونکي نښه': {'fa': 'این لوگوی نوا فقط وابستگی کاری با نوا را نشان می‌دهد؛ مدیر یا کارمند بودن به‌تنهایی هیچ نشان تأییدی رنگی ایجاد نمی‌کند.', 'en': 'This Nawa logo only identifies a work affiliation with Nawa. Being an admin or employee does not automatically grant any colored verification checkmark.', 'ar': 'يوضح شعار نوا علاقة العمل بنوا فقط. ولا تمنح صفة المدير أو الموظف تلقائياً أي علامة تحقق ملونة.', 'ur': 'نوا کا یہ لوگو صرف نوا کے ساتھ کام کی وابستگی ظاہر کرتا ہے۔ منتظم یا ملازم ہونا خودبخود کوئی رنگین تصدیقی نشان نہیں دیتا۔'},
  'د نوا آبي نښه اوس وړیا ده او د ادارې له ارزونې وروسته ورکول کېږي؛ د X آبي نښه د فعال ګډون له شرایطو سره تړلې ده.': {'fa': 'نشان آبی نوا در حال حاضر رایگان و پس از بررسی دستی اعطا می‌شود؛ نشان آبی X به اشتراک فعال وابسته است.', 'en': 'Nawa Blue is currently free and granted after manual review; X Blue is tied to an active subscription.', 'ar': 'العلامة الزرقاء في نوا مجانية حالياً وتُمنح بعد مراجعة يدوية؛ أما علامة X الزرقاء فمرتبطة باشتراك نشط.', 'ur': 'نوا کا نیلا نشان فی الحال مفت ہے اور دستی جانچ کے بعد دیا جاتا ہے؛ X کا نیلا نشان فعال سبسکرپشن سے منسلک ہے۔'},
  'طلایي نښه یوازې د سازمان اصلي حساب ته ده': {'fa': 'نشان طلایی فقط برای حساب اصلی سازمان است', 'en': 'Gold is only for the organization’s primary account', 'ar': 'العلامة الذهبية للحساب الرئيسي للمؤسسة فقط', 'ur': 'سنہری نشان صرف ادارے کے اصل اکاؤنٹ کے لیے ہے'},
  'خړه نښه د دولتي او څو اړخیزو ادارو لپاره ده': {'fa': 'نشان خاکستری برای نهادهای دولتی و چندجانبه است', 'en': 'Grey is for government and multilateral entities', 'ar': 'العلامة الرمادية للجهات الحكومية والمتعددة الأطراف', 'ur': 'سرمئی نشان سرکاری اور کثیرالجہتی اداروں کے لیے ہے'},
  'د سازمان کارکوونکی': {'fa': 'کارمند سازمان', 'en': 'Organization affiliate', 'ar': 'منتسب إلى المؤسسة', 'ur': 'ادارے سے وابستہ'},
  'عمومي کتنه': {'fa': 'نمای کلی', 'en': 'Overview', 'ar': 'نظرة عامة', 'ur': 'جائزہ'},
  'د تړاو تاریخچه': {'fa': 'تاریخچه وابستگی', 'en': 'Affiliation history', 'ar': 'سجل الانتساب', 'ur': 'وابستگی کی تاریخ'},
  'وابسته غړي': {'fa': 'اعضای وابسته', 'en': 'Affiliates', 'ar': 'الأعضاء المنتسبون', 'ur': 'وابستہ اراکین'},
  'د سازمان تایید شوي فعال وابسته غړي نشته.': {'fa': 'اعضای وابسته و فعال تأییدشده‌ای وجود ندارد.', 'en': 'No active verified affiliates yet.', 'ar': 'لا يوجد أعضاء منتسبون نشطون وموثقون حالياً.', 'ur': 'ابھی کوئی فعال تصدیق شدہ وابستہ رکن نہیں۔'},
  'د تړاو تاریخچه نشته.': {'fa': 'هنوز رویدادی در تاریخچه وابستگی ثبت نشده است.', 'en': 'No affiliation history yet.', 'ar': 'لا توجد أحداث في سجل الانتساب بعد.', 'ur': 'ابھی وابستگی کی تاریخ میں کوئی اندراج نہیں۔'},
  'بلنه ولېږل شوه': {'fa': 'دعوت ارسال شد', 'en': 'Invitation sent', 'ar': 'تم إرسال الدعوة', 'ur': 'دعوت بھیجی گئی'},
  'بلنه ومنل شوه': {'fa': 'دعوت پذیرفته شد', 'en': 'Invitation accepted', 'ar': 'تم قبول الدعوة', 'ur': 'دعوت قبول کی گئی'},
  'بلنه رد شوه': {'fa': 'دعوت رد شد', 'en': 'Invitation declined', 'ar': 'تم رفض الدعوة', 'ur': 'دعوت مسترد کی گئی'},
  'بلنه لغوه شوه': {'fa': 'دعوت لغو شد', 'en': 'Invitation cancelled', 'ar': 'تم إلغاء الدعوة', 'ur': 'دعوت منسوخ کی گئی'},
  'د بلنې موده پای ته ورسېده': {'fa': 'مهلت دعوت به پایان رسید', 'en': 'Invitation expired', 'ar': 'انتهت صلاحية الدعوة', 'ur': 'دعوت کی مدت ختم ہو گئی'},
  'له سازمانه لرې شو': {'fa': 'از سازمان حذف شد', 'en': 'Removed from organization', 'ar': 'تمت إزالته من المؤسسة', 'ur': 'ادارے سے ہٹا دیا گیا'},
  'له سازمانه ووت': {'fa': 'سازمان را ترک کرد', 'en': 'Left the organization', 'ar': 'غادر المؤسسة', 'ur': 'ادارہ چھوڑ دیا'},
  'د سازمان رول بدل شو': {'fa': 'نقش سازمانی تغییر کرد', 'en': 'Organization role changed', 'ar': 'تم تغيير الدور المؤسسي', 'ur': 'ادارے کا کردار تبدیل ہوا'},
  'د ترسره کوونکي': {'fa': 'انجام‌دهنده:', 'en': 'Actor:', 'ar': 'المنفذ:', 'ur': 'عمل کرنے والا:'},

  'دولتي اداره': {'fa': 'نهاد دولتی', 'en': 'Government entity', 'ar': 'جهة حكومية', 'ur': 'سرکاری ادارہ'},
  'څو اړخیزه اداره': {'fa': 'نهاد چندجانبه', 'en': 'Multilateral organization', 'ar': 'منظمة متعددة الأطراف', 'ur': 'کثیرالجہتی ادارہ'},
  'د څو اړخیزې ادارې چارواکی': {'fa': 'مقام سازمان چندجانبه', 'en': 'Multilateral organization official', 'ar': 'مسؤول في منظمة متعددة الأطراف', 'ur': 'کثیرالجہتی ادارے کا عہدیدار'},
  'رسمي سازمان / شرکت': {'fa': 'سازمان یا شرکت رسمی', 'en': 'Official organization / business', 'ar': 'مؤسسة أو شركة رسمية', 'ur': 'سرکاری ادارہ / کاروبار'},
  'د هویت او وابستګۍ نښې جلا دي': {'fa': 'نشان هویت و نشان وابستگی دو مورد جدا هستند.', 'en': 'Verification checkmarks and affiliation badges are separate.', 'ar': 'علامات التحقق وشارات الانتساب منفصلتان.', 'ur': 'تصدیقی نشان اور وابستگی کا نشان الگ ہیں۔'},
  'سازماني تړاو': {'fa': 'وابستگی سازمانی', 'en': 'Organization affiliation', 'ar': 'الانتساب المؤسسي', 'ur': 'ادارہ جاتی وابستگی'},
  'د سازماني تړاو بدلون ثبت شو.': {'fa': 'تغییر وابستگی سازمانی ثبت شد.', 'en': 'Organization affiliation updated.', 'ar': 'تم تحديث الانتساب المؤسسي.', 'ur': 'ادارہ جاتی وابستگی اپ ڈیٹ ہو گئی۔'},
  'ردول': {'fa': 'رد کردن', 'en': 'Decline', 'ar': 'رفض', 'ur': 'مسترد کریں'},
  'منل': {'fa': 'پذیرفتن', 'en': 'Accept', 'ar': 'قبول', 'ur': 'قبول کریں'},
  'د سازمان اصلي حساب': {'fa': 'حساب اصلی سازمان', 'en': 'Organization owner account', 'ar': 'الحساب الرئيسي للمؤسسة', 'ur': 'ادارے کا اصل اکاؤنٹ'},
  'له دې سازمان سره تړلی حساب': {'fa': 'حساب وابسته به این سازمان', 'en': 'Affiliated with this organization', 'ar': 'مرتبط بهذه المؤسسة', 'ur': 'اس ادارے سے وابستہ اکاؤنٹ'},
  'راتلونکې بلنې': {'fa': 'دعوت‌های دریافتی', 'en': 'Incoming invitations', 'ar': 'الدعوات الواردة', 'ur': 'موصول ہونے والی دعوتیں'},
  'اوس د سازمان بلنه نشته.': {'fa': 'در حال حاضر دعوت سازمانی ندارید.', 'en': 'There are no organization invitations right now.', 'ar': 'لا توجد دعوات مؤسسية حالياً.', 'ur': 'اس وقت ادارے کی کوئی دعوت نہیں۔'},
  'د کارکوونکي نوې بلنه': {'fa': 'دعوت کارمند جدید', 'en': 'Invite a new affiliate', 'ar': 'دعوة عضو جديد', 'ur': 'نئے رکن کو دعوت دیں'},
  'د کارن نوم': {'fa': 'نام کاربری', 'en': 'Username', 'ar': 'اسم المستخدم', 'ur': 'صارف نام'},
  'یادونه (اختیاري)': {'fa': 'یادداشت (اختیاری)', 'en': 'Note (optional)', 'ar': 'ملاحظة (اختيارية)', 'ur': 'نوٹ (اختیاری)'},
  'بلنه لېږل': {'fa': 'ارسال دعوت', 'en': 'Send invitation', 'ar': 'إرسال الدعوة', 'ur': 'دعوت بھیجیں'},
  'اوسني غړي': {'fa': 'اعضای فعلی', 'en': 'Current members', 'ar': 'الأعضاء الحاليون', 'ur': 'موجودہ اراکین'},
  'د سازمان غړي نشته.': {'fa': 'هنوز عضوی در سازمان نیست.', 'en': 'No organization members yet.', 'ar': 'لا يوجد أعضاء في المؤسسة بعد.', 'ur': 'ابھی ادارے کا کوئی رکن نہیں۔'},
  'د ځواب په تمه بلنې': {'fa': 'دعوت‌های در انتظار پاسخ', 'en': 'Pending invitations', 'ar': 'الدعوات بانتظار الرد', 'ur': 'جواب کی منتظر دعوتیں'},
  'اوس لېږل شوې بلنه د ځواب په تمه نشته.': {'fa': 'دعوت در انتظار پاسخی وجود ندارد.', 'en': 'There are no pending invitations.', 'ar': 'لا توجد دعوات بانتظار الرد.', 'ur': 'کوئی دعوت جواب کی منتظر نہیں۔'},
  'له سازمانه لرې کول': {'fa': 'حذف از سازمان', 'en': 'Remove from organization', 'ar': 'إزالة من المؤسسة', 'ur': 'ادارے سے ہٹائیں'},
  'بلنه لغوه کول': {'fa': 'لغو دعوت', 'en': 'Cancel invitation', 'ar': 'إلغاء الدعوة', 'ur': 'دعوت منسوخ کریں'},
  'له سازمانه وتل': {'fa': 'ترک سازمان', 'en': 'Leave organization', 'ar': 'مغادرة المؤسسة', 'ur': 'ادارہ چھوڑیں'},
  'له سازمانه به د کارکوونکي وابستګي ختمه شي. شخصي بلوټیک به نه بدلېږي.': {'fa': 'با خروج از سازمان، وابستگی کاری شما پایان می‌یابد؛ نشان تأیید شخصی تغییر نمی‌کند.', 'en': 'Leaving removes your work affiliation; your personal verification checkmark does not change.', 'ar': 'ستؤدي المغادرة إلى إنهاء الانتساب الوظيفي؛ ولن تتغير علامة التحقق الشخصية.', 'ur': 'ادارہ چھوڑنے سے ملازم کی وابستگی ختم ہو گی؛ ذاتی تصدیقی نشان تبدیل نہیں ہوگا۔'},
  'لغوه': {'fa': 'لغو', 'en': 'Cancel', 'ar': 'إلغاء', 'ur': 'منسوخ کریں'},
  'د سازمان وابستګي د شخصي آبي، طلایي یا خړ بلوټیک څخه جلا ده.': {'fa': 'وابستگی سازمانی از نشان تأیید شخصی آبی، طلایی یا خاکستری جدا است.', 'en': 'Organization affiliation is separate from your personal blue, gold, or grey checkmark.', 'ar': 'الانتساب المؤسسي منفصل عن علامة التحقق الشخصية الزرقاء أو الذهبية أو الرمادية.', 'ur': 'ادارے سے وابستگی آپ کے ذاتی نیلے، سنہری یا سرمئی تصدیقی نشان سے الگ ہے۔'},
  'سازماني مدیر ټاکل': {'fa': 'تعیین مدیر سازمان', 'en': 'Make organization admin', 'ar': 'تعيين مسؤول للمؤسسة', 'ur': 'ادارے کا منتظم بنائیں'},
  'له مدیرۍ عادي غړي ته راکمول': {'fa': 'کاهش نقش به عضو عادی', 'en': 'Remove admin role', 'ar': 'إزالة صلاحية المسؤول', 'ur': 'منتظم کا کردار ختم کریں'},
  'لومړیتوب': {'fa': 'اولویت', 'en': 'Priority'},
  'اساسي': {'fa': 'پایه', 'en': 'Basic'},
  'بشپړ لاسرسی': {'fa': 'دسترسی کامل', 'en': 'Full access'},
  'ځانګړی دولتي': {'fa': 'سفارشی دولتی', 'en': 'Government custom'},
  'عادي': {'fa': 'معمولی', 'en': 'Standard'},
  'VIP': {'fa': 'ویژه', 'en': 'VIP'},
  'هېڅ': {'fa': 'هیچ‌کدام', 'en': 'None'},
  'مسلکي': {'fa': 'حرفه‌ای', 'en': 'Pro'},
  'پلان': {'fa': 'طرح', 'en': 'Plan'},
  'نه ټاکل شوې': {'fa': 'تعیین نشده', 'en': 'Not set'},
  'بې‌حده': {'fa': 'نامحدود', 'en': 'Unlimited'},
  'اعظمي وابسته غړي': {'fa': 'حداکثر اعضای وابسته', 'en': 'Maximum affiliates'},
  'نوی کارن نوم': {'fa': 'نام کاربری جدید', 'en': 'New handle'},
  'یادونه': {'fa': 'یادداشت', 'en': 'Note'},
  'د سازماني ګټو مدیریت': {'fa': 'مدیریت مزایای سازمان', 'en': 'Organization benefits administration'},
  'د هویت بیاکتنه': {'fa': 'بازبینی هویت', 'en': 'Identity re-review'},
  'د ځان‌ښودنې راپورونه': {'fa': 'گزارش‌های جعل هویت', 'en': 'Impersonation reports'},
  'د کارن نوم غوښتنې': {'fa': 'درخواست‌های نام کاربری', 'en': 'Handle requests'},
  'د فعال Gold/Gray سازمانونه نشته.': {'fa': 'سازمان Gold/Gray فعالی وجود ندارد.', 'en': 'No active Gold/Gray organizations.'},
  'د بیاکتنې غوښتنه نشته.': {'fa': 'درخواست بازبینی وجود ندارد.', 'en': 'No re-review requests.'},
  'د ځان‌ښودنې خلاص راپور نشته.': {'fa': 'گزارش باز جعل هویت وجود ندارد.', 'en': 'No open impersonation reports.'},
  'د کارن نوم خلاصې غوښتنې نشته.': {'fa': 'درخواست باز نام کاربری وجود ندارد.', 'en': 'No open handle requests.'},
  'ګټې خوندي کړئ': {'fa': 'ذخیره مزایا', 'en': 'Save benefits'},
  'ګټې لغوه کړئ': {'fa': 'لغو مزایا', 'en': 'Cancel benefits'},
  'سمول': {'fa': 'ویرایش', 'en': 'Edit'},
  'بیاکتنه تایید کړئ': {'fa': 'تأیید بازبینی', 'en': 'Approve re-review'},
  'بیاکتنه رد کړئ': {'fa': 'رد بازبینی', 'en': 'Reject re-review'},
  'کتل شوی': {'fa': 'بررسی شد', 'en': 'Reviewed'},
  'له پامه غورځول': {'fa': 'نادیده گرفتن', 'en': 'Dismiss'},
  'غوښتنه ومنئ': {'fa': 'پذیرفتن درخواست', 'en': 'Approve request'},
  'غوښتنه رد کړئ': {'fa': 'رد درخواست', 'en': 'Reject request'},
  'د ملاتړ کچه': {'fa': 'سطح پشتیبانی', 'en': 'Support tier'},
  'د څارنې کچه': {'fa': 'سطح پایش', 'en': 'Radar tier'},
  'د ونډې یا کریډیټ شمېر ناسم دی.': {'fa': 'مقدار سهمیه یا اعتبار نامعتبر است.', 'en': 'Quota or credit amount is invalid.'},
  'ګټې خوندي شوې.': {'fa': 'مزایا ذخیره شد.', 'en': 'Benefits saved.'},
  'دا اقدام د سازمان سهمیې او پاتې کریډیټ صفر کوي.': {'fa': 'این اقدام سهمیه‌های سازمان و اعتبار باقی‌مانده را صفر می‌کند.', 'en': 'This action sets the organization quotas and remaining credits to zero.'},
  "د ځای د ښودلو انتخاب خوندي شو.": {"ps":"د ځای د ښودلو انتخاب خوندي شو.","fa":"گزینه نمایش مکان ذخیره شد.","en":"Location display preference saved.","ar":"تم حفظ تفضيل عرض الموقع.","ur":"مقام دکھانے کی ترجیح محفوظ ہو گئی۔"},
  "سیمه / لویه وچه": {"ps":"سیمه / لویه وچه","fa":"منطقه / قاره","en":"Region / Continent","ar":"المنطقة / القارة","ur":"علاقہ / براعظم"},
  "د ځای د ښودلو بڼه": {"ps":"د ځای د ښودلو بڼه","fa":"نحوه نمایش مکان","en":"Location display","ar":"طريقة عرض الموقع","ur":"مقام دکھانے کا انداز"},
  "VPN یا Proxy د موقعیت د کره‌والي اغېزمنولای شي؛ دا معلومات اټکلي کېدای شي.": {"ps":"VPN یا Proxy د موقعیت د کره‌والي اغېزمنولای شي؛ دا معلومات اټکلي کېدای شي.","fa":"VPN یا پراکسی می‌تواند بر دقت مکان تأثیر بگذارد؛ این اطلاعات ممکن است تقریبی باشند.","en":"A VPN or proxy may affect location accuracy; this information can be approximate.","ar":"قد تؤثر الشبكة الافتراضية الخاصة أو الوكيل في دقة الموقع؛ وقد تكون هذه المعلومات تقريبية.","ur":"VPN یا پراکسی مقام کی درستگی پر اثر انداز ہو سکتی ہے؛ یہ معلومات اندازاً ہو سکتی ہیں۔"},
  "Apps & Sessions": {"ps":"اپلېکېشنونه او ناستې","fa":"برنامه‌ها و نشست‌ها","en":"Apps & Sessions","ar":"التطبيقات والجلسات","ur":"ایپس اور سیشنز"},
  "د ننوتلو وسایل او فعالې ناستې": {"ps":"د ننوتلو وسایل او فعالې ناستې","fa":"دستگاه‌های ورود و نشست‌های فعال","en":"Devices and active sessions","ar":"الأجهزة والجلسات النشطة","ur":"لاگ اِن ڈیوائسز اور فعال سیشنز"},
  "اوسنۍ وسیله": {"ps":"اوسنۍ وسیله","fa":"دستگاه فعلی","en":"Current device","ar":"الجهاز الحالي","ur":"موجودہ ڈیوائس"},
  "اوسنۍ ناسته ونه موندل شوه": {"ps":"اوسنۍ ناسته ونه موندل شوه","fa":"نشست فعلی پیدا نشد","en":"Current session not found","ar":"لم يتم العثور على الجلسة الحالية","ur":"موجودہ سیشن نہیں ملا"},
  "پخوانۍ او نورې ناستې": {"ps":"پخوانۍ او نورې ناستې","fa":"نشست‌های قبلی و دیگر","en":"Other and previous sessions","ar":"الجلسات الأخرى والسابقة","ur":"دیگر اور سابقہ سیشنز"},
  "نورې فعالې ناستې نشته": {"ps":"نورې فعالې ناستې نشته","fa":"نشست فعال دیگری وجود ندارد","en":"No other active sessions","ar":"لا توجد جلسات نشطة أخرى","ur":"کوئی دوسرے فعال سیشن نہیں"},
  "له نورو ټولو ناستو وتل": {"ps":"له نورو ټولو ناستو وتل","fa":"خروج از همه نشست‌های دیگر","en":"Log out of all other sessions","ar":"تسجيل الخروج من جميع الجلسات الأخرى","ur":"دیگر تمام سیشنز سے لاگ آؤٹ کریں"},
  "نور ټول موبایلونه او براوزرونه به له حسابه ووځي؛ دا وسیله به پرانیستې پاتې شي.": {"ps":"نور ټول موبایلونه او براوزرونه به له حسابه ووځي؛ دا وسیله به پرانیستې پاتې شي.","fa":"همه موبایل‌ها و مرورگرهای دیگر از حساب خارج می‌شوند؛ این دستگاه فعال می‌ماند.","en":"All other phones and browsers will be signed out; this device will stay signed in.","ar":"سيتم تسجيل الخروج من الهواتف والمتصفحات الأخرى، وسيبقى هذا الجهاز متصلاً.","ur":"دیگر تمام فونز اور براؤزرز لاگ آؤٹ ہو جائیں گے؛ یہ ڈیوائس لاگ اِن رہے گی۔"},
  "دا وسیله به له حسابه ونه وځي.": {"ps":"دا وسیله به له حسابه ونه وځي.","fa":"این دستگاه از حساب خارج نخواهد شد.","en":"This device will stay signed in.","ar":"سيبقى هذا الجهاز مسجلاً للدخول.","ur":"یہ ڈیوائس لاگ اِن رہے گی۔"},
  "د ننوتلو نېټه: ": {"ps":"د ننوتلو نېټه: ","fa":"تاریخ ورود: ","en":"Login date: ","ar":"تاريخ تسجيل الدخول: ","ur":"لاگ اِن کی تاریخ: "},
  "د حساب د تایید لپاره پټنوم": {"ps":"د حساب د تایید لپاره پټنوم","fa":"گذرواژه برای تأیید حساب","en":"Password to confirm account","ar":"كلمة المرور لتأكيد الحساب","ur":"اکاؤنٹ کی تصدیق کے لیے پاس ورڈ"},
  'د مقالو خپرول د Gold/Gray پلانونو لپاره دي': {'ps':'د مقالو خپرول د Gold/Gray پلانونو لپاره دي','fa':'انتشار مقاله برای طرح‌های Gold/Gray است','en':'Publishing Articles requires a Gold or Gray plan','ar':'يتطلب نشر المقالات خطة Gold أو Gray','ur':'مضامین شائع کرنے کے لیے Gold یا Gray پلان ضروری ہے'},
  'خپرې شوې مقالې د ټولو لپاره د لوستلو وړ دي.': {'ps':'خپرې شوې مقالې د ټولو لپاره د لوستلو وړ دي.','fa':'مقاله‌های منتشرشده برای همه قابل خواندن هستند.','en':'Published articles are readable by everyone.','ar':'المقالات المنشورة متاحة للقراءة للجميع.','ur':'شائع شدہ مضامین ہر شخص پڑھ سکتا ہے۔'},
  'Radar Search د Gold/Gray پلانونو لپاره دی': {'ps':'Radar Search د Gold/Gray پلانونو لپاره دی','fa':'جستجوی Radar برای طرح‌های Gold/Gray است','en':'Radar Search is available on Gold/Gray plans','ar':'بحث Radar متاح لخطط Gold وGray','ur':'Radar Search صرف Gold/Gray پلانز پر دستیاب ہے'},
  'د پرمختللي لټون لپاره Gold یا Gray فعال کړئ.': {'ps':'د پرمختللي لټون لپاره Gold یا Gray فعال کړئ.','fa':'برای جستجوی پیشرفته، Gold یا Gray را فعال کنید.','en':'Activate Gold or Gray to use advanced search.','ar':'فعّل Gold أو Gray لاستخدام البحث المتقدم.','ur':'جدید تلاش کے لیے Gold یا Gray فعال کریں۔'},
  'رسید وګورئ': {'ps':'رسید وګورئ','fa':'مشاهده رسید','en':'View receipt','ar':'عرض الإيصال','ur':'رسید دیکھیں'},
  "Report a problem": {"ps":"ستونزه راپور کړئ","fa":"گزارش مشکل","en":"Report a problem","ar":"الإبلاغ عن مشكلة","ur":"مسئلہ رپورٹ کریں"},
  "د هېواد یا سیمې د ناسم ښودلو راپور ورکړئ.": {"ps":"د هېواد یا سیمې د ناسم ښودلو راپور ورکړئ.","fa":"گزارش نمایش نادرست کشور یا منطقه.","en":"Report an incorrect country or region display.","ar":"الإبلاغ عن عرض غير صحيح للبلد أو المنطقة.","ur":"ملک یا علاقے کے غلط دکھائے جانے کی رپورٹ کریں۔"},
  'premiumArticleGoldGrayOnly': {'ps':'د مقالو خپرول د هرې فعالې تایید شوې نښې لپاره دي. خپرې شوې مقالې د ټولو لپاره عامې دي.','fa':'انتشار مقاله برای همه نشان‌های تأیید فعال در دسترس است؛ مقاله‌های منتشرشده عمومی‌اند.','en':'Article publishing is available to every active verified badge tier. Published articles are public.','ar':'نشر المقالات متاح لجميع الشارات الموثقة النشطة؛ والمقالات المنشورة عامة.','ur':'مضامین کی اشاعت تمام فعال تصدیقی بیجز کے لیے دستیاب ہے؛ شائع شدہ مضامین عام ہیں۔'},
  'premiumRadarGoldGrayOnly': {'ps':'Radar Search د ټولو فعالو تایید شوو نښو لپاره دی.','fa':'جستجوی Radar برای همه نشان‌های تأیید فعال در دسترس است.','en':'Radar Search is available to every active verified badge tier.','ar':'بحث Radar متاح لجميع الشارات الموثقة النشطة.','ur':'Radar Search تمام فعال تصدیقی بیجز کے لیے دستیاب ہے۔'},
  'premiumArticlesPublicNote': {'ps':'خپرې شوې مقالې د ټولو لپاره د لوستلو وړ دي؛ ټولې فعالې تایید شوې نښې د خپرولو اجازه لري.','fa':'مقاله‌های منتشرشده برای همه قابل خواندن‌اند؛ همه نشان‌های تأیید فعال اجازه انتشار دارند.','en':'Published articles are public; all active verified badge tiers can publish.','ar':'المقالات المنشورة متاحة للجميع؛ ويمكن لجميع الشارات الموثقة النشر.','ur':'شائع شدہ مضامین سب کے لیے ہیں؛ تمام فعال تصدیقی بیجز کو اشاعت کی اجازت ہے۔'},
  'له نېټې': {'ps':'له نېټې','fa':'از تاریخ','en':'Since','ar':'من تاريخ','ur':'اس تاریخ سے'},
  'تر نېټې': {'ps':'تر نېټې','fa':'تا تاریخ','en':'Until','ar':'حتى تاريخ','ur':'اس تاریخ تک'},
  'د پوښ انځور HTTPS لینک (اختیاري)': {'ps':'د پوښ انځور HTTPS لینک (اختیاري)','fa':'پیوند HTTPS تصویر جلد (اختیاری)','en':'Cover image HTTPS URL (optional)','ar':'رابط صورة الغلاف HTTPS (اختياري)','ur':'کور تصویر HTTPS لنک (اختیاری)'},
  'پرانیستل': {'ps':'پرانیستل','fa':'باز کردن','en':'Open','ar':'فتح','ur':'کھولیں'},
  'ګالري ته خوندي کول': {'ps':'ګالري ته خوندي کول','fa':'ذخیره در گالری','en':'Save to gallery','ar':'حفظ في المعرض','ur':'گیلری میں محفوظ کریں'},
};

const Map<String, Map<String, String>> _arUrTranslations = {
  'د سازمان ګټې او ونډې': {'ar': 'مزايا المؤسسة والحصص', 'ur': 'ادارے کے فوائد اور کوٹے'},
  'ورځنۍ ونډه': {'ar': 'الحصة اليومية', 'ur': 'روزانہ کوٹہ'},
  'میاشتنۍ ونډه': {'ar': 'الحصة الشهرية', 'ur': 'ماہانہ کوٹہ'},
  'کلنۍ ونډه': {'ar': 'الحصة السنوية', 'ur': 'سالانہ کوٹہ'},
  'کارول شوي': {'ar': 'المستخدم', 'ur': 'استعمال شدہ'},
  'د سازمان د اعلان کریډیټ': {'ar': 'رصيد إعلانات المؤسسة', 'ur': 'ادارے کے اشتہاری کریڈٹ'},
  'د کریډیټ د پای نېټه': {'ar': 'تاريخ انتهاء الرصيد', 'ur': 'کریڈٹ کی میعاد ختم ہونے کی تاریخ'},
  'د سازمان د کارن نوم غوښتنه': {'ar': 'طلب اسم مستخدم للمؤسسة', 'ur': 'ادارے کے صارف نام کی درخواست'},
  'د ځان‌ښودنې راپور': {'ar': 'بلاغ انتحال صفة المؤسسة', 'ur': 'ادارے کی نقالی کی رپورٹ'},
  'د راپور شوي حساب کارن نوم': {'ar': 'اسم مستخدم الحساب المُبلّغ عنه', 'ur': 'رپورٹ شدہ اکاؤنٹ کا صارف نام'},
  'د سازمان په نوم سپانسر کول': {'ar': 'ترويج بإشارة المؤسسة', 'ur': 'ادارے کی جانب سے سپانسر کریں'},
  'د سازمان د سپانسر کولو غوښتنه تایید ته واستول شوه.': {'ar': 'أُرسل طلب الترويج برعاية المؤسسة للمراجعة.', 'ur': 'ادارے کی جانب سے تشہیر کی درخواست جائزے کے لیے بھیج دی گئی۔'},
  'د هویت تایید اختیاري کول': {'ar': 'الموافقة الاختيارية على التحقق من الهوية', 'ur': 'شناخت کی تصدیق کے لیے رضامندی'},
  'د هویت تایید په جلا توګه اختیاري دی؛ د نښې غوښتنه په خپله د دې اجازه نه ده.': {'ar': 'التحقق من الهوية اختياري ومنفصل؛ طلب الشارة لا يعني الموافقة عليه.', 'ur': 'شناخت کی تصدیق الگ اور اختیاری ہے؛ بیج کی درخواست رضامندی نہیں ہے۔'},
  'اساسي': {'ar': 'أساسي', 'ur': 'بنیادی'},
  'بشپړ لاسرسی': {'ar': 'وصول كامل', 'ur': 'مکمل رسائی'},
  'ځانګړی دولتي': {'ar': 'مخصص حكومي', 'ur': 'سرکاری حسبِ ضرورت'},
  'عادي': {'ar': 'عادي', 'ur': 'معیاری'},
  'VIP': {'ar': 'VIP', 'ur': 'VIP'},
  'هېڅ': {'ar': 'لا شيء', 'ur': 'کوئی نہیں'},
  'مسلکي': {'ar': 'احترافي', 'ur': 'پرو'},
  'پلان': {'ar': 'الخطة', 'ur': 'منصوبہ'},
  'نه ټاکل شوې': {'ar': 'غير محدد', 'ur': 'متعین نہیں'},
  'بې‌حده': {'ar': 'غير محدود', 'ur': 'لامحدود'},
  'اعظمي وابسته غړي': {'ar': 'الحد الأقصى للأعضاء المنتسبين', 'ur': 'وابستہ اراکین کی زیادہ سے زیادہ حد'},
  'نوی کارن نوم': {'ar': 'اسم مستخدم جديد', 'ur': 'نیا ہینڈل'},
  'یادونه': {'ar': 'ملاحظة', 'ur': 'نوٹ'},
  'د سازماني ګټو مدیریت': {'ar': 'إدارة مزايا المؤسسة', 'ur': 'ادارے کے فوائد کا انتظام'},
  'د هویت بیاکتنه': {'ar': 'إعادة مراجعة الهوية', 'ur': 'شناخت کا دوبارہ جائزہ'},
  'د ځان‌ښودنې راپورونه': {'ar': 'بلاغات انتحال الهوية', 'ur': 'نقالی کی رپورٹس'},
  'د کارن نوم غوښتنې': {'ar': 'طلبات اسم المستخدم', 'ur': 'ہینڈل کی درخواستیں'},
  'د فعال Gold/Gray سازمانونه نشته.': {'ar': 'لا توجد مؤسسات Gold/Gray نشطة.', 'ur': 'کوئی فعال Gold/Gray ادارہ نہیں۔'},
  'د بیاکتنې غوښتنه نشته.': {'ar': 'لا توجد طلبات إعادة مراجعة.', 'ur': 'دوبارہ جائزے کی کوئی درخواست نہیں۔'},
  'د ځان‌ښودنې خلاص راپور نشته.': {'ar': 'لا توجد بلاغات انتحال مفتوحة.', 'ur': 'نقالی کی کوئی کھلی رپورٹ نہیں۔'},
  'د کارن نوم خلاصې غوښتنې نشته.': {'ar': 'لا توجد طلبات اسم مستخدم مفتوحة.', 'ur': 'ہینڈل کی کوئی کھلی درخواست نہیں۔'},
  'ګټې خوندي کړئ': {'ar': 'حفظ المزايا', 'ur': 'فوائد محفوظ کریں'},
  'ګټې لغوه کړئ': {'ar': 'إلغاء المزايا', 'ur': 'فوائد منسوخ کریں'},
  'سمول': {'ar': 'تعديل', 'ur': 'ترمیم'},
  'بیاکتنه تایید کړئ': {'ar': 'الموافقة على إعادة المراجعة', 'ur': 'دوبارہ جائزہ منظور کریں'},
  'بیاکتنه رد کړئ': {'ar': 'رفض إعادة المراجعة', 'ur': 'دوبارہ جائزہ مسترد کریں'},
  'کتل شوی': {'ar': 'تمت المراجعة', 'ur': 'جائزہ مکمل'},
  'له پامه غورځول': {'ar': 'تجاهل', 'ur': 'نظرانداز کریں'},
  'غوښتنه ومنئ': {'ar': 'قبول الطلب', 'ur': 'درخواست منظور کریں'},
  'غوښتنه رد کړئ': {'ar': 'رفض الطلب', 'ur': 'درخواست مسترد کریں'},
  'د ملاتړ کچه': {'ar': 'مستوى الدعم', 'ur': 'سپورٹ کی سطح'},
  'د څارنې کچه': {'ar': 'مستوى الرصد', 'ur': 'نگرانی کی سطح'},
  'د ونډې یا کریډیټ شمېر ناسم دی.': {'ar': 'قيمة الحصة أو الرصيد غير صحيحة.', 'ur': 'کوٹے یا کریڈٹ کی رقم درست نہیں۔'},
  'ګټې خوندي شوې.': {'ar': 'تم حفظ المزايا.', 'ur': 'فوائد محفوظ کر دیے گئے۔'},
  'دا اقدام د سازمان سهمیې او پاتې کریډیټ صفر کوي.': {'ar': 'سيؤدي هذا الإجراء إلى تصفير حصص المؤسسة والرصيد المتبقي.', 'ur': 'اس عمل سے ادارے کے کوٹے اور باقی کریڈٹ صفر ہو جائیں گے۔'},
  'کور': {'ar': 'الرئيسية', 'ur': 'ہوم'},
  'کشف': {'ar': 'استكشف', 'ur': 'تلاش'},
  'لټون': {'ar': 'بحث', 'ur': 'تلاش'},
  'لنډې ویډیوګانې': {'ar': 'فيديوهات قصيرة', 'ur': 'مختصر ویڈیوز'},
  'خبرتیاوې': {'ar': 'الإشعارات', 'ur': 'اطلاعات'},
  'پیغامونه': {'ar': 'الرسائل', 'ur': 'پیغامات'},
  'ستاسو لپاره': {'ar': 'لك', 'ur': 'آپ کے لیے'},
  'تعقیب': {'ar': 'تتابعهم', 'ur': 'فالوونگ'},
  'پوسټ کول': {'ar': 'نشر', 'ur': 'پوسٹ کریں'},
  'پېش‌لیکونه': {'ar': 'المسودات', 'ur': 'مسودے'},
  'څه پېښېږي؟': {'ar': 'ماذا يحدث؟', 'ur': 'کیا ہو رہا ہے؟'},
  'څه خبره لرئ؟': {'ar': 'ماذا يحدث؟', 'ur': 'کیا ہو رہا ہے؟'},
  'پروفایل': {'ar': 'الملف الشخصي', 'ur': 'پروفائل'},
  'خوندي شوي': {'ar': 'المحفوظات', 'ur': 'محفوظ شدہ'},
  'امستنې': {'ar': 'الإعدادات', 'ur': 'ترتیبات'},
  'تنظیمات': {'ar': 'الإعدادات', 'ur': 'ترتیبات'},
  'ننوتل': {'ar': 'تسجيل الدخول', 'ur': 'لاگ ان'},
  'وتل': {'ar': 'تسجيل الخروج', 'ur': 'لاگ آؤٹ'},
  'ټول': {'ar': 'الكل', 'ur': 'سب'},
  'اولویت': {'ar': 'الأولوية', 'ur': 'ترجیح'},
  'لومړیتوب': {'ar': 'الأولوية', 'ur': 'ترجیح'},
  'یادونې': {'ar': 'الإشارات', 'ur': 'تذکرے'},
  'پوسټونه': {'ar': 'المنشورات', 'ur': 'پوسٹس'},
  'ځوابونه': {'ar': 'الردود', 'ur': 'جوابات'},
  'تعقیبوونکي': {'ar': 'المتابعون', 'ur': 'فالوورز'},
  'تعقیب کړئ': {'ar': 'متابعة', 'ur': 'فالو کریں'},
  'تعقیب شوی': {'ar': 'متابَع', 'ur': 'فالو کیا گیا'},
  'پیغام': {'ar': 'رسالة', 'ur': 'پیغام'},
  'حساب بند شوی دی': {'ar': 'الحساب موقوف', 'ur': 'اکاؤنٹ معطل ہے'},
  'ژبه': {'ar': 'اللغة', 'ur': 'زبان'},
  'د تایید نښې او امتیازات': {'ar': 'شارات التوثيق والمزايا', 'ur': 'تصدیقی بیجز اور فوائد'},
  'د ویډیو انتخابونه': {'ar': 'خيارات الفيديو', 'ur': 'ویڈیو کے اختیارات'},
  'کیفیت': {'ar': 'الجودة', 'ur': 'کوالٹی'},
  'په خپله بلې ویډیو ته تګ': {'ar': 'التشغيل التلقائي للفيديو التالي', 'ur': 'اگلی ویڈیو خودکار چلائیں'},
  'پوسټ ته تګ': {'ar': 'الانتقال إلى المنشور', 'ur': 'پوسٹ پر جائیں'},
  'آفلاین ته اضافه کول': {'ar': 'إضافة إلى وضع عدم الاتصال', 'ur': 'آف لائن میں شامل کریں'},
  'زما خوښ نه شو': {'ar': 'غير مهتم بهذا', 'ur': 'اس میں دلچسپی نہیں'},
  'راپور ورکول': {'ar': 'الإبلاغ عن المنشور', 'ur': 'پوسٹ کی رپورٹ کریں'},
  'نور وپلټئ': {'ar': 'اكتشف المزيد', 'ur': 'مزید دریافت کریں'},
  'خپل ځواب ولیکئ...': {'ar': 'انشر ردك...', 'ur': 'اپنا جواب پوسٹ کریں...'},
  'پښتو': {'ar': 'البشتو', 'ur': 'پشتو'},
  'دري': {'ar': 'الدرية', 'ur': 'دری'},
  'عربي': {'ar': 'العربية', 'ur': 'عربی'},
  'اردو': {'ar': 'الأردية', 'ur': 'اردو'},

  'ټولنې': {'ar': 'المجتمعات', 'ur': 'کمیونٹیز'},
  'د خبرو خونې': {'ar': 'مساحات الصوت', 'ur': 'اسپیسز'},
  'د پنځوونکو سټوډیو': {'ar': 'استوديو المنشئين', 'ur': 'کریئیٹر اسٹوڈیو'},
  'تنظیمات او محرمیت': {'ar': 'الإعدادات والخصوصية', 'ur': 'ترتیبات اور رازداری'},
  'د جوړوونکي ډشبورډ': {'ar': 'لوحة تحكم المنشئين', 'ur': 'کریئیٹر ڈیش بورڈ'},
  'بڼه': {'ar': 'المظهر', 'ur': 'ظاہری شکل'},
  'تایید / اشتراک': {'ar': 'التوثيق / الاشتراك', 'ur': 'تصدیق / سبسکرپشن'},
  'تایید / پریمیم': {'ar': 'التوثيق / بريميوم', 'ur': 'تصدیق / پریمیم'},
  'تایید شئ': {'ar': 'احصل على التوثيق', 'ur': 'تصدیق حاصل کریں'},
  'تایید ترلاسه کړئ': {'ar': 'احصل على التوثيق', 'ur': 'تصدیق حاصل کریں'},
  'آفلاین ویډیوګانې': {'ar': 'الفيديوهات دون اتصال', 'ur': 'آف لائن ویڈیوز'},
  'آفلاین ویډیوګانو ته اضافه کول': {'ar': 'إضافة إلى الفيديوهات دون اتصال', 'ur': 'آف لائن ویڈیوز میں شامل کریں'},
  'لا هېڅ آفلاین ویډیو نه ده خوندي شوې.': {'ar': 'لم يتم حفظ أي فيديو دون اتصال بعد.', 'ur': 'ابھی تک کوئی آف لائن ویڈیو محفوظ نہیں کی گئی۔'},
  'د ام‌بي سپمول (Data Saver)': {'ar': 'توفير البيانات (Data Saver)', 'ur': 'ڈیٹا سیور (Data Saver)'},
  'په مبایل ډېټا کې د ویډیو اتومات چلېدل بندوي او انټرنېټ سپموي.': {'ar': 'يوقف التشغيل التلقائي للفيديو على بيانات الجوال ويوفر الإنترنت.', 'ur': 'موبائل ڈیٹا پر ویڈیو آٹو پلے روکتا ہے اور انٹرنیٹ بچاتا ہے۔'},
  'د ذخیرې مدیریت': {'ar': 'إدارة التخزين', 'ur': 'اسٹوریج کا انتظام'},
  'خوندي کول': {'ar': 'حفظ', 'ur': 'محفوظ کریں'},
  'بندول': {'ar': 'إغلاق', 'ur': 'بند کریں'},
  'لغو': {'ar': 'إلغاء', 'ur': 'منسوخ'},
  'پوسټ لېږل کېږي...': {'ar': 'جارٍ إرسال المنشور...', 'ur': 'پوسٹ بھیجی جا رہی ہے...'},
  'پوسټ خپور شو': {'ar': 'تم نشر المنشور', 'ur': 'پوسٹ شائع ہو گئی'},
  'اپلوډ ناکام شو': {'ar': 'فشل التحميل', 'ur': 'اپ لوڈ ناکام ہو گیا'},
  'ویډیو اپلوډېږي...': {'ar': 'جارٍ تحميل الفيديو...', 'ur': 'ویڈیو اپ لوڈ ہو رہی ہے...'},
  'نوی پوسټ': {'ar': 'منشور جديد', 'ur': 'نئی پوسٹ'},
  'ژوندۍ ویډیو': {'ar': 'بث مباشر بالفيديو', 'ur': 'لائیو ویڈیو'},
  'خبرو خونه (Space)': {'ar': 'مساحة صوتية (Space)', 'ur': 'آڈیو اسپیس (Space)'},
  'ټول پوسټ کول': {'ar': 'نشر الكل', 'ur': 'سب پوسٹ کریں'},
  'پېش‌لیک خوندي کول': {'ar': 'حفظ المسودة', 'ur': 'ڈرافٹ محفوظ کریں'},
  'په پېش‌لیک کې خوندي شي؟': {'ar': 'هل تريد الحفظ في المسودات؟', 'ur': 'کیا ڈرافٹ میں محفوظ کریں؟'},
  'په ډاټا کې د پلی تڼۍ ووهئ': {'ar': 'انقر للتشغيل على بيانات الجوال', 'ur': 'موبائل ڈیٹا پر چلانے کے لیے ٹیپ کریں'},
  'د ویډیو لینک کاپي کول': {'ar': 'نسخ رابط الفيديو', 'ur': 'ویڈیو لنک کاپی کریں'},
  'د ویډیو نور انتخابونه': {'ar': 'المزيد من خيارات الفيديو', 'ur': 'مزید ویڈیو اختیارات'},
  'د ویډیو سرعت': {'ar': 'سرعة الفيديو', 'ur': 'ویڈیو کی رفتار'},
  'ویډیو ډاونلوډ': {'ar': 'تنزيل الفيديو', 'ur': 'ویڈیو ڈاؤن لوڈ کریں'},
  'ویډیو اخیستل': {'ar': 'تسجيل فيديو', 'ur': 'ویڈیو ریکارڈ کریں'},
  'پوسټ کول (Quote Video)': {'ar': 'اقتباس الفيديو', 'ur': 'ویڈیو کوٹ کریں'},
  'نقل قول': {'ar': 'اقتباس', 'ur': 'کوٹ'},
  'سمون': {'ar': 'تعديل', 'ur': 'ترمیم'},
  'شېر': {'ar': 'مشاركة', 'ur': 'شیئر'},
  'شېر کول': {'ar': 'مشاركة', 'ur': 'شیئر کریں'},
  'پروفایل شریکول': {'ar': 'مشاركة الملف الشخصي', 'ur': 'پروفائل شیئر کریں'},
  'د پروفایل QR کوډ': {'ar': 'رمز QR للملف الشخصي', 'ur': 'پروفائل QR کوڈ'},
  'ستاسو د پروفایل QR کوډ': {'ar': 'رمز QR الخاص بملفك الشخصي', 'ur': 'آپ کا پروفائل QR کوڈ'},
  'د پروفایل انځور بدلول': {'ar': 'تغيير صورة الملف الشخصي', 'ur': 'پروفائل تصویر تبدیل کریں'},
  'د سرپوښ انځور بدلول': {'ar': 'تغيير صورة الغلاف', 'ur': 'کور تصویر تبدیل کریں'},
  'د پوسټ انتخابونه': {'ar': 'خيارات المنشور', 'ur': 'پوسٹ کے اختیارات'},
  'د پوسټ فعالیت': {'ar': 'نشاط المنشور', 'ur': 'پوسٹ کی سرگرمی'},
  'پوسټ حذف کول': {'ar': 'حذف المنشور', 'ur': 'پوسٹ حذف کریں'},
  'پین کول': {'ar': 'تثبيت', 'ur': 'پن کریں'},
  'پین شوی پوسټ': {'ar': 'منشور مثبت', 'ur': 'پن کی گئی پوسٹ'},
  'سنجاق شوی پوسټ': {'ar': 'منشور مثبت', 'ur': 'پن کی گئی پوسٹ'},
  'سپانسر شوی پوسټ': {'ar': 'منشور ممول', 'ur': 'سپانسرڈ پوسٹ'},
  'د ځواب اجازه': {'ar': 'من يمكنه الرد', 'ur': 'جواب کی اجازت'},
  'د ځوابونو ترتیب': {'ar': 'ترتيب الردود', 'ur': 'جوابات کی ترتیب'},
  'نوي لومړی': {'ar': 'الأحدث أولاً', 'ur': 'تازہ ترین پہلے'},
  'زاړه لومړی': {'ar': 'الأقدم أولاً', 'ur': 'پرانے پہلے'},
  'یوازې ټاکل شوي حسابونه ځواب ورکولی شي': {'ar': 'يمكن للحسابات المحددة فقط الرد', 'ur': 'صرف منتخب اکاؤنٹس جواب دے سکتے ہیں'},
  'مهال‌وېش': {'ar': 'الجدولة', 'ur': 'شیڈول'},
  'مهال‌وېش شوي پوسټونه': {'ar': 'المنشورات المجدولة', 'ur': 'شیڈول پوسٹس'},
  'مهال‌وېش ړنګول': {'ar': 'مسح الجدولة', 'ur': 'شیڈول ختم کریں'},
  'نظرپوښتنه': {'ar': 'استطلاع', 'ur': 'پول'},
  'نظرسنجي': {'ar': 'استطلاع', 'ur': 'پول'},
  'نظرسنجي جوړول': {'ar': 'إنشاء استطلاع', 'ur': 'پول بنائیں'},
  'بل انتخاب': {'ar': 'خيار آخر', 'ur': 'ایک اور انتخاب'},
  'د لړۍ بله برخه زیاتول': {'ar': 'إضافة جزء آخر للسلسلة', 'ur': 'تھریڈ میں اگلا حصہ شامل کریں'},
  'کسان نښه کول': {'ar': 'الإشارة إلى أشخاص', 'ur': 'لوگوں کو ٹیگ کریں'},
  'ځای ورزیات کړئ': {'ar': 'إضافة موقع', 'ur': 'مقام شامل کریں'},
  'ځای لرې کول': {'ar': 'إزالة الموقع', 'ur': 'مقام ہٹائیں'},
  'مالي ملګرتیا': {'ar': 'شراكة مدفوعة', 'ur': 'مالی شراکت داری'},
  'په مصنوعي ځیرکتیا جوړ شوی': {'ar': 'مُنشأ بالذكاء الاصطناعي', 'ur': 'اے آئی سے تیار کردہ'},
  'د منځپانګې روڼتیا': {'ar': 'إفصاح المحتوى', 'ur': 'مواد کی شفافیت'},
  'د رڼا او تیاره حالت بدلول': {'ar': 'تبديل الوضع الفاتح والداكن', 'ur': 'لائٹ/ڈارک موڈ تبدیل کریں'},
  'د بڼې ټاکل': {'ar': 'اختيار المظهر', 'ur': 'تھیم منتخب کریں'},
  'تور': {'ar': 'داكن', 'ur': 'ڈارک'},
  'تور او سپین': {'ar': 'أسود وأبيض', 'ur': 'سیاہ اور سفید'},
  'اصلي': {'ar': 'الافتراضي', 'ur': 'ڈیفالٹ'},
  'د محتوا ژبې': {'ar': 'لغات المحتوى', 'ur': 'مواد کی زبانیں'},
  'نوی انجمن': {'ar': 'مجتمع جديد', 'ur': 'نئی کمیونٹی'},
  'زما ټولنې': {'ar': 'مجتمعاتي', 'ur': 'میری کمیونٹیز'},
  'د انجمن مدیریت': {'ar': 'إدارة المجتمع', 'ur': 'کمیونٹی کا انتظام'},
  'د انجمن اصول سمول': {'ar': 'تعديل قواعد المجتمع', 'ur': 'کمیونٹی کے اصول ترمیم کریں'},
  'د انجمن اصول بدلول': {'ar': 'تغيير قواعد المجتمع', 'ur': 'کمیونٹی کے اصول تبدیل کریں'},
  'اصول': {'ar': 'القواعد', 'ur': 'اصول'},
  'غوښتنه لېږل': {'ar': 'إرسال طلب', 'ur': 'درخواست بھیجیں'},
  'غوښتنه د تایید په تمه ده': {'ar': 'الطلب بانتظار الموافقة', 'ur': 'درخواست منظوری کی منتظر ہے'},
  'د خبرو خونه پیلول (Space)': {'ar': 'بدء مساحة صوتية (Space)', 'ur': 'آڈیو اسپیس شروع کریں'},
  'د خبرو خونه جوړول': {'ar': 'إنشاء مساحة صوتية', 'ur': 'اسپیس بنائیں'},
  'د خبرو خونې جوړول': {'ar': 'إنشاء مساحة صوتية', 'ur': 'اسپیس بنائیں'},
  'د خبرو خونه تنظیمات': {'ar': 'إعدادات المساحة', 'ur': 'اسپیس کی ترتیبات'},
  'د مایک غوښتنه': {'ar': 'طلب الميكروفون', 'ur': 'مائیک کی درخواست'},
  'د مایک تنظیمات': {'ar': 'إعدادات الميكروفون', 'ur': 'مائیک کی ترتیبات'},
  'مایکروفون پرانیستل': {'ar': 'فتح الميكروفون', 'ur': 'مائیک کھولیں'},
  'مایکروفون بندول': {'ar': 'كتم الميكروفون', 'ur': 'مائیک بند کریں'},
  'کمره پرانیستل': {'ar': 'تشغيل الكاميرا', 'ur': 'کیمرہ آن کریں'},
  'کمره بندول': {'ar': 'إيقاف الكاميرا', 'ur': 'کیمرہ بند کریں'},
  'ویناوال ټاکل': {'ar': 'تعيين كمتحدث', 'ur': 'اسپیکر بنائیں'},
  'شریک کوربه ټاکل': {'ar': 'تعيين كمضيف مشارك', 'ur': 'شریک میزبان بنائیں'},
  'اورېدونکی': {'ar': 'مستمع', 'ur': 'سامع'},
  'اورېدونکی کول': {'ar': 'تحويل إلى مستمع', 'ur': 'سامع بنائیں'},
  'اورېدل پیل کړئ': {'ar': 'ابدأ الاستماع', 'ur': 'سننا شروع کریں'},
  'په پټه اورېدل': {'ar': 'الاستماع بشكل مجهول', 'ur': 'خفیہ طور پر سنیں'},
  'له خونې ایستل': {'ar': 'إزالة من الغرفة', 'ur': 'کمرے سے نکالیں'},
  'بېرته خونې ته': {'ar': 'العودة إلى الغرفة', 'ur': 'کمرے میں واپس'},
  'کوچنی کول': {'ar': 'تصغير', 'ur': 'چھوٹا کریں'},
  'اوس روان دي': {'ar': 'مباشر الآن', 'ur': 'ابھی لائیو'},
  'ژوندۍ خپرونه پیلول': {'ar': 'بدء البث المباشر', 'ur': 'لائیو نشریات شروع کریں'},
  'ژوندۍ خبرې': {'ar': 'دردشة مباشرة', 'ur': 'لائیو چیٹ'},
  'نوی ګروپي چټ': {'ar': 'دردشة جماعية جديدة', 'ur': 'نئی گروپ چیٹ'},
  'ګروپي چټ جوړول': {'ar': 'إنشاء دردشة جماعية', 'ur': 'گروپ چیٹ بنائیں'},
  'د پیغامونو تنظیمات': {'ar': 'إعدادات الرسائل', 'ur': 'پیغامات کی ترتیبات'},
  'خوندي خبرې فعالول': {'ar': 'تفعيل الدردشة المشفرة', 'ur': 'انکرپٹڈ چیٹ فعال کریں'},
  'نوي پیغامونه د پای تر پای کوډولو سره لېږل کېږي.': {'ar': 'تُرسل الرسائل الجديدة بتشفير تام بين الطرفين.', 'ur': 'نئے پیغامات اینڈ ٹو اینڈ انکرپشن کے ساتھ بھیجے جاتے ہیں۔'},
  'غبرګون': {'ar': 'تفاعل', 'ur': 'ردعمل'},
  'غبرګونونه': {'ar': 'التفاعلات', 'ur': 'ردعمل'},
  'سمه ده': {'ar': 'حسناً', 'ur': 'ٹھیک ہے'},
  'بیا خپرول': {'ar': 'إعادة نشر', 'ur': 'ری پوسٹ'},
  'خوښول': {'ar': 'إعجاب', 'ur': 'پسند'},
  'لیدنې': {'ar': 'المشاهدات', 'ur': 'مناظر'},
  'بازدید': {'ar': 'مشاهدة', 'ur': 'ویو'},
  'بېرته': {'ar': 'رجوع', 'ur': 'واپس'},
  'لرې کول': {'ar': 'إزالة', 'ur': 'ہٹائیں'},
  'ړنګول': {'ar': 'حذف', 'ur': 'حذف کریں'},
  'ورزیاتول': {'ar': 'إضافة', 'ur': 'شامل کریں'},
  'فعالول': {'ar': 'تفعيل', 'ur': 'فعال کریں'},
  'بند': {'ar': 'مغلق', 'ur': 'بند'},
  'پیل کول': {'ar': 'بدء', 'ur': 'شروع کریں'},
  'پرانیستل': {'ar': 'فتح', 'ur': 'کھولیں'},
  'ساتل': {'ar': 'حفظ', 'ur': 'محفوظ رکھیں'},
  'وساتئ': {'ar': 'احفظ', 'ur': 'محفوظ کریں'},
  'بدلونونه وساتئ': {'ar': 'حفظ التغييرات', 'ur': 'تبدیلیاں محفوظ کریں'},
  'لږ صبر وکړئ...': {'ar': 'يرجى الانتظار قليلاً...', 'ur': 'براہ کرم تھوڑا انتظار کریں...'},
  'تېرېدل': {'ar': 'تخطي', 'ur': 'چھوڑ دیں'},
  'جوړول': {'ar': 'إنشاء', 'ur': 'بنائیں'},
  'نوی فولډر': {'ar': 'مجلد جديد', 'ur': 'نیا فولڈر'},
  'فولډر ته': {'ar': 'نقل إلى مجلد', 'ur': 'فولڈر میں منتقل کریں'},
  'له فولډر څخه لرې کول': {'ar': 'إزالة من المجلد', 'ur': 'فولڈر سے ہٹائیں'},
  'پوسټونه ونه موندل شول.': {'ar': 'لم يتم العثور على منشورات.', 'ur': 'کوئی پوسٹ نہیں ملی۔'},
  'تاسو تعقیبوي': {'ar': 'يتابعك', 'ur': 'آپ کو فالو کرتا ہے'},
  'تعقیبوونکي او تعقیب شوي': {'ar': 'المتابِعون والمتابَعون', 'ur': 'فالوورز اور فالوونگ'},
  'کارن نوم (Username)': {'ar': 'اسم المستخدم', 'ur': 'صارف نام'},
  'د کارن نوم': {'ar': 'اسم المستخدم', 'ur': 'صارف نام'},
  'برېښنالیک (Email)': {'ar': 'البريد الإلكتروني', 'ur': 'ای میل'},
  'ټیلیفون': {'ar': 'الهاتف', 'ur': 'فون'},
  'هېواد': {'ar': 'البلد', 'ur': 'ملک'},
  'پټ نوم بدلول': {'ar': 'تغيير كلمة المرور', 'ur': 'پاس ورڈ تبدیل کریں'},
  'د حساب حالت:': {'ar': 'حالة الحساب:', 'ur': 'اکاؤنٹ کی حالت:'},
  'د حساب خبرتیاوې': {'ar': 'إشعارات الحساب', 'ur': 'اکاؤنٹ کی اطلاعات'},
  'د اپ تازه کول': {'ar': 'تحديث التطبيق', 'ur': 'ایپ اپ ڈیٹ کریں'},
  'د انځور سمون': {'ar': 'تعديل الصورة', 'ur': 'تصویر میں ترمیم'},
  'انځور اخیستل': {'ar': 'التقاط صورة', 'ur': 'تصویر لیں'},
  'انځورونه وټاکئ': {'ar': 'اختر صوراً', 'ur': 'تصاویر منتخب کریں'},
  'له ګالرۍ ټاکل': {'ar': 'الاختيار من المعرض', 'ur': 'گیلری سے منتخب کریں'},
  'کاپي عکس لینک': {'ar': 'نسخ رابط الصورة', 'ur': 'تصویر کا لنک کاپی کریں'},
  'لینک کاپي': {'ar': 'نسخ الرابط', 'ur': 'لنک کاپی کریں'},
  'لېست': {'ar': 'قائمة', 'ur': 'فہرست'},
  'تر اوسه لېست نشته.': {'ar': 'لا توجد قوائم بعد.', 'ur': 'ابھی تک کوئی فہرست نہیں ہے۔'},
  'تر اوسه غړی نشته': {'ar': 'لا يوجد أعضاء بعد', 'ur': 'ابھی تک کوئی رکن نہیں ہے'},
  'تر اوسه ګډونوال نشته.': {'ar': 'لا يوجد مشاركون بعد.', 'ur': 'ابھی تک کوئی شریک نہیں ہے۔'},
  'زما پوسټونه': {'ar': 'منشوراتي', 'ur': 'میری پوسٹس'},
  'پوسټ پورته کول': {'ar': 'ترويج المنشور', 'ur': 'پوسٹ بوسٹ کریں'},
  'د جوړوونکو پیسې': {'ar': 'أرباح المنشئين', 'ur': 'کریئیٹر کمائی'},
  'د پیسو ایستلو غوښتنې': {'ar': 'طلبات السحب', 'ur': 'رقم نکالنے کی درخواستیں'},
  'طلایي تایید / سوداګري': {'ar': 'التوثيق الذهبي / الأعمال', 'ur': 'گولڈ ویریفکیشن / کاروبار'},
  'طلایي تایید / سوداګري ته ارتقا': {'ar': 'الترقية إلى التوثيق الذهبي / الأعمال', 'ur': 'گولڈ / کاروبار میں اپ گریڈ کریں'},
  'نور پوه شئ / ارتقا': {'ar': 'اعرف المزيد / الترقية', 'ur': 'مزید جانیں / اپ گریڈ'},
  'اوس غوښتنه وکړئ': {'ar': 'قدّم طلباً الآن', 'ur': 'ابھی درخواست دیں'},
  '۱ ساعت': {'ar': 'ساعة واحدة', 'ur': '1 گھنٹہ'},
  '۱ ورځ': {'ar': 'يوم واحد', 'ur': '1 دن'},
  '۳ ورځې': {'ar': '3 أيام', 'ur': '3 دن'},
  '۷ ورځې': {'ar': '7 أيام', 'ur': '7 دن'},

  'د فعالولو لپاره پټنوم': {'ar': 'كلمة المرور للتفعيل', 'ur': 'فعال کرنے کے لیے پاس ورڈ'},
  'د بندولو لپاره پټنوم': {'ar': 'كلمة المرور للتعطيل', 'ur': 'بند کرنے کے لیے پاس ورڈ'},
  'تأیید': {'ar': 'تأكيد', 'ur': 'تصدیق'},
  'دوه‌پړاویز امنیت (ایمیل)': {'ar': 'المصادقة الثنائية (البريد الإلكتروني)', 'ur': 'دو مرحلہ تصدیق (ای میل)'},
  'دوه پړاویز امنیت (ایمیل)': {'ar': 'المصادقة الثنائية (البريد الإلكتروني)', 'ur': 'دو مرحلہ تصدیق (ای میل)'},
  'د عاید شرایط لا نه دي پوره': {'ar': 'شروط الأهلية للربح غير مكتملة بعد', 'ur': 'کمائی کی شرائط ابھی پوری نہیں ہوئیں'},
  'پوسټونه (۳۰ ورځې)': {'ar': 'المنشورات (30 يوماً)', 'ur': 'پوسٹس (30 دن)'},
  'لیدنې (۳۰ ورځې)': {'ar': 'المشاهدات (30 يوماً)', 'ur': 'مناظر (30 دن)'},
  'تعاملات': {'ar': 'التفاعلات', 'ur': 'تعاملات'},
  'عاید او پیسې': {'ar': 'الأرباح والمدفوعات', 'ur': 'کمائی اور ادائیگیاں'},
  'ټول تایید شوی عاید': {'ar': 'إجمالي الأرباح المؤكدة', 'ur': 'کل تصدیق شدہ کمائی'},
  'د ایستلو وړ اندازه': {'ar': 'الرصيد القابل للسحب', 'ur': 'نکالنے کے قابل رقم'},
  'فعال ګډونوال': {'ar': 'المشتركون النشطون', 'ur': 'فعال سبسکرائبرز'},
  'د پیسو ایستلو غوښتنه': {'ar': 'طلب سحب الأرباح', 'ur': 'رقم نکالنے کی درخواست'},
  'اندازه په افغانیو': {'ar': 'المبلغ بالأفغاني', 'ur': 'رقم افغانی میں'},
  'د ترلاسه کولو لاره': {'ar': 'طريقة الاستلام', 'ur': 'وصولی کا طریقہ'},
  'بانکي حساب': {'ar': 'حساب بنكي', 'ur': 'بینک اکاؤنٹ'},
  'د ترلاسه کولو معلومات': {'ar': 'بيانات الاستلام', 'ur': 'وصولی کی تفصیلات'},
  'افغانۍ': {'ar': 'أفغاني', 'ur': 'افغانی'},
  'د حسابونو بدلول': {'ar': 'تبديل الحسابات', 'ur': 'اکاؤنٹس تبدیل کریں'},
  'تبصرې او ځوابونه': {'ar': 'التعليقات والردود', 'ur': 'تبصرے اور جوابات'},
  'اړوند': {'ar': 'الأكثر صلة', 'ur': 'متعلقہ'},
  'پوسټ': {'ar': 'منشور', 'ur': 'پوسٹ'},
  'تبصره حذفول': {'ar': 'حذف التعليق', 'ur': 'تبصرہ حذف کریں'},
  'راپور': {'ar': 'إبلاغ', 'ur': 'رپورٹ'},
  'پروفایل ونه موندل شو': {'ar': 'لم يتم العثور على الملف الشخصي', 'ur': 'پروفائل نہیں ملا'},
  'تعقیبوئ': {'ar': 'تتابعه', 'ur': 'فالو کر رہے ہیں'},
  'بېرته تعقیب': {'ar': 'رد المتابعة', 'ur': 'واپس فالو کریں'},
  'غوښتنه شوې': {'ar': 'تم الطلب', 'ur': 'درخواست بھیجی گئی'},
  'غوښتنه لېږل شوې': {'ar': 'تم إرسال الطلب', 'ur': 'درخواست بھیج دی گئی'},

  'ورځ': {'ar': 'يوم', 'ur': 'دن'},
  'همدا اوس': {'ar': 'الآن', 'ur': 'ابھی'},
  'خاموشې شوې کلمې': {'ar': 'الكلمات المكتومة', 'ur': 'خاموش الفاظ'},
  'د غلي شویو خبرتیاوو فلټر': {'ar': 'مرشح الإشعارات المكتومة', 'ur': 'خاموش اطلاعات فلٹر'},
  'د والدینو کنټرول': {'ar': 'الرقابة الأبوية', 'ur': 'والدین کا کنٹرول'},
  'هېواد (Country)': {'ar': 'البلد', 'ur': 'ملک'},
  'نښې / برچسبونه (Labels)': {'ar': 'التسميات', 'ur': 'لیبلز'},
  'د ټولنې یادونه ولیکئ': {'ar': 'اكتب ملاحظة مجتمع', 'ur': 'کمیونٹی نوٹ لکھیں'},
  'د ټولنې یادونې': {'ar': 'ملاحظات المجتمع', 'ur': 'کمیونٹی نوٹس'},
  'ولېږئ': {'ar': 'إرسال', 'ur': 'بھیجیں'},
  'اړین:': {'ar': 'مطلوب:', 'ur': 'ضروری:'},
  'بله لاره': {'ar': 'طريقة أخرى', 'ur': 'دوسرا طریقہ'},
  'حالت:': {'ar': 'الحالة:', 'ur': 'حالت:'},
  'حواله': {'ar': 'تحويل بنكي', 'ur': 'بینک ٹرانسفر'},
  'د جوړوونکي ملاتړ': {'ar': 'دعم المنشئ', 'ur': 'کریئیٹر سپورٹ'},
  'د جوړوونکي ګډون': {'ar': 'اشتراك المنشئ', 'ur': 'کریئیٹر سبسکرپشن'},
  'د پیسو ایستلو تاریخچه': {'ar': 'سجل السحوبات', 'ur': 'رقم نکالنے کی تاریخ'},
  'د ګډون موده': {'ar': 'مدة الاشتراك', 'ur': 'سبسکرپشن کی مدت'},
  'موبایل پیسې': {'ar': 'محفظة الجوال', 'ur': 'موبائل پیسہ'},
  'یو ځل ملاتړ': {'ar': 'دعم لمرة واحدة', 'ur': 'ایک بار سپورٹ'},
  'خوندي خبرې اترې': {'ar': 'دردشة آمنة', 'ur': 'محفوظ چیٹ'},
  'د پټ کوډ بیا رغونه': {'ar': 'إعادة تعيين رمز المرور', 'ur': 'پاس کوڈ ری سیٹ'},
  'دوام': {'ar': 'متابعة', 'ur': 'جاری رکھیں'},
  'غږیز پیغام ·': {'ar': 'رسالة صوتية ·', 'ur': 'وائس میسج ·'},
  'نوی ۴ عددي پټ کوډ': {'ar': 'رمز مرور جديد من 4 أرقام', 'ur': 'نیا 4 ہندسوں کا پاس کوڈ'},
  'پټ کوډ مو هېر شوی؟': {'ar': 'نسيت رمز المرور؟', 'ur': 'پاس کوڈ بھول گئے؟'},
  'ایا غواړئ له دې ګروپ څخه ووځئ؟': {'ar': 'هل تريد مغادرة هذه المجموعة؟', 'ur': 'کیا آپ اس گروپ سے نکلنا چاہتے ہیں؟'},
  'ثبتول': {'ar': 'حفظ', 'ur': 'محفوظ کریں'},
  'د غړي اداره': {'ar': 'إدارة العضو', 'ur': 'رکن کا انتظام'},
  'د ګروپ خاوند ټاکل': {'ar': 'تعيين مالك المجموعة', 'ur': 'گروپ کا مالک بنائیں'},
  'د ګروپ غړي': {'ar': 'أعضاء المجموعة', 'ur': 'گروپ کے ارکان'},
  'د ګروپ نور انتخابونه': {'ar': 'المزيد من خيارات المجموعة', 'ur': 'گروپ کے مزید اختیارات'},
  'د ګروپ نوم بدلول': {'ar': 'تغيير اسم المجموعة', 'ur': 'گروپ کا نام تبدیل کریں'},
  'دا ګروپ په پای تر پای ډول کوډ شوی دی.': {'ar': 'هذه المجموعة مشفرة تاماً بين الطرفين.', 'ur': 'یہ گروپ اینڈ ٹو اینڈ انکرپٹڈ ہے۔'},
  'غبرګون وټاکئ': {'ar': 'اختر تفاعلاً', 'ur': 'ردعمل منتخب کریں'},
  'غړی لرې کول': {'ar': 'إزالة عضو', 'ur': 'رکن ہٹائیں'},
  'له ګروپ څخه وتل': {'ar': 'مغادرة المجموعة', 'ur': 'گروپ چھوڑیں'},
  'نوی غړی ورزیاتول': {'ar': 'إضافة عضو جديد', 'ur': 'نیا رکن شامل کریں'},
  'نوی نوم': {'ar': 'اسم جديد', 'ur': 'نیا نام'},
  'پیغام حذف کول': {'ar': 'حذف الرسالة', 'ur': 'پیغام حذف کریں'},
  'پیغام ولیکئ…': {'ar': 'اكتب رسالة…', 'ur': 'پیغام لکھیں…'},
  'ځواب ورکول': {'ar': 'رد', 'ur': 'جواب دیں'},
  'ګروپ ته نوی غړی ورزیاتول': {'ar': 'إضافة عضو جديد إلى المجموعة', 'ur': 'گروپ میں نیا رکن شامل کریں'},
  'د ماشوم لپاره کوډ جوړ کړه': {'ar': 'إنشاء رمز للطفل', 'ur': 'بچے کے لیے کوڈ بنائیں'},
  'ستاسې حساب د والدینو تر کنټرول لاندې دی.': {'ar': 'حسابك تحت الرقابة الأبوية.', 'ur': 'آپ کا اکاؤنٹ والدین کے کنٹرول میں ہے۔'},
  'منم او نښلوم': {'ar': 'أوافق وأربط', 'ur': 'قبول کریں اور جوڑیں'},
  'نښلول پرې کړه': {'ar': 'إلغاء الربط', 'ur': 'رابطہ منقطع کریں'},
  'ورځنۍ دقیقې (۰ = بې حده)': {'ar': 'الدقائق اليومية (0 = غير محدود)', 'ur': 'روزانہ منٹ (0 = لامحدود)'},
  'کوډ': {'ar': 'الرمز', 'ur': 'کوڈ'},
  'پېش‌لیکونه او هغه فایلونه چې اپ ورته اړتیا لري.': {'ar': 'المسودات والملفات التي يحتاجها التطبيق.', 'ur': 'ڈرافٹس اور فائلیں جن کی ایپ کو ضرورت ہے۔'},
  'اصلي متن وښایاست': {'ar': 'عرض النص الأصلي', 'ur': 'اصل متن دکھائیں'},
  'ژباړل کېږي...': {'ar': 'جارٍ الترجمة...', 'ur': 'ترجمہ ہو رہا ہے...'},
  'ژباړه ونه شوه': {'ar': 'تعذرت الترجمة', 'ur': 'ترجمہ نہیں ہو سکا'},
  'له {lang} ژباړل شوی': {'ar': 'مترجم من {lang}', 'ur': '{lang} سے ترجمہ شدہ'},
  'انګلیسي': {'ar': 'الإنجليزية', 'ur': 'انگریزی'},
  'دري / فارسي': {'ar': 'الفارسية', 'ur': 'فارسی'},
  'ترکي': {'ar': 'التركية', 'ur': 'ترکی'},
  'فرانسوي': {'ar': 'الفرنسية', 'ur': 'فرانسیسی'},
  'جرمني': {'ar': 'الألمانية', 'ur': 'جرمن'},
  'روسي': {'ar': 'الروسية', 'ur': 'روسی'},
  'هسپانوي': {'ar': 'الإسبانية', 'ur': 'ہسپانوی'},
  'هندي': {'ar': 'الهندية', 'ur': 'ہندی'},
  'چینايي': {'ar': 'الصينية', 'ur': 'چینی'},
  'بله ژبه': {'ar': 'لغة أخرى', 'ur': 'دوسری زبان'},
  'د اپ فونټونه (اډمین)': {'ar': 'خطوط التطبيق (المشرف)', 'ur': 'ایپ فونٹس (ایڈمن)'},
  'د ټولو کارنانو لپاره ۵۰ فونټونه': {'ar': '50 خطاً لجميع المستخدمين', 'ur': 'تمام صارفین کے لیے 50 فونٹس'},
  'ټولو ژبو ته یې وټاکئ': {'ar': 'تطبيق على جميع اللغات', 'ur': 'تمام زبانوں پر لاگو کریں'},
  'فونټ د ټولو کارنانو لپاره بدل شو': {'ar': 'تم تغيير الخط لجميع المستخدمين', 'ur': 'تمام صارفین کے لیے فونٹ تبدیل ہو گیا'},
  'په فونټونو کې لټون...': {'ar': 'ابحث في الخطوط...', 'ur': 'فونٹس میں تلاش کریں...'},
  'ځواب': {'ar': 'رد', 'ur': 'جواب'},
  'ځواب ولیکئ': {'ar': 'اكتب رداً', 'ur': 'جواب لکھیں'},
  'بیا پوسټ': {'ar': 'إعادة نشر', 'ur': 'ری پوسٹ'},
  'نورې خبرتیاوې': {'ar': 'المزيد من الإشعارات', 'ur': 'مزید اطلاعات'},
  'په دې پاڼه کې لومړیتوب خبرتیا نشته.': {'ar': 'لا توجد إشعارات ذات أولوية في هذه الصفحة.', 'ur': 'اس صفحے پر کوئی ترجیحی اطلاع نہیں ہے۔'},
  'ستاسې لپاره غوره شوی پوسټ': {'ar': 'منشور مميز لك', 'ur': 'آپ کے لیے منتخب پوسٹ'},
  'نوا': {'ar': 'نوا', 'ur': 'نوا'},
  'د نوا خبرتیاوې': {'ar': 'إشعارات نوا', 'ur': 'نوا کی اطلاعات'},
  'د ټولنیزو خبرتیاوو ډله': {'ar': 'الإشعارات الاجتماعية', 'ur': 'سماجی اطلاعات'},
  'اوس تاسو تعقیبوي': {'ar': 'بدأ بمتابعتك', 'ur': 'نے آپ کو فالو کیا'},
  'خوښ شو': {'ar': 'أعجب بمنشورك', 'ur': 'نے آپ کی پوسٹ پسند کی'},
  'ستاسو پوسټ ته ځواب ورکړ': {'ar': 'رد على منشورك', 'ur': 'نے آپ کی پوسٹ پر جواب دیا'},
  'نوی پیغام': {'ar': 'رسالة جديدة', 'ur': 'نیا پیغام'},
  'ستاسو پوسټ بیا خپور کړ': {'ar': 'أعاد نشر منشورك', 'ur': 'نے آپ کی پوسٹ ری پوسٹ کی'},
  'ستاسو پوسټ نقل قول کړ': {'ar': 'اقتبس منشورك', 'ur': 'نے آپ کی پوسٹ کوٹ کی'},
  'ستاسې پوسټ یې خوښ کړ.': {'ar': 'أعجب بمنشورك.', 'ur': 'آپ کی پوسٹ پسند کی۔'},
  'ستاسې پوسټ ته یې تبصره یا ځواب ولیکه.': {'ar': 'رد على منشورك.', 'ur': 'آپ کی پوسٹ پر تبصرہ یا جواب لکھا۔'},
  'تاسې یې تعقیب کړئ.': {'ar': 'بدأ بمتابعتك.', 'ur': 'آپ کو فالو کیا۔'},
  'ستاسې د تعقیب غوښتنه یې ومنله.': {'ar': 'قبل طلب متابعتك.', 'ur': 'آپ کی فالو درخواست قبول کر لی۔'},
  'تاسې یې په یوه خپرونه کې یاد کړئ.': {'ar': 'ذكرك في منشور.', 'ur': 'ایک پوسٹ میں آپ کا ذکر کیا۔'},
  'ستاسې پوسټ یې بیا خپور کړ.': {'ar': 'أعاد نشر منشورك.', 'ur': 'آپ کی پوسٹ ری پوسٹ کی۔'},
  'تاسې ته نوې خبرتیا راغلې ده.': {'ar': 'لديك إشعار جديد.', 'ur': 'آپ کے لیے نئی اطلاع آئی ہے۔'},
  'ستاسې پوسټ یې خوښ کړ': {'ar': 'أعجبه منشورك', 'ur': 'آپ کی پوسٹ کو پسند کیا'},
  'ستاسې پوسټ یې بیا خپور کړ': {'ar': 'أعاد نشر منشورك', 'ur': 'آپ کی پوسٹ دوبارہ پوسٹ کی'},
  'ستاسې پوسټ یې اقتباس کړ': {'ar': 'اقتبس من منشورك', 'ur': 'آپ کی پوسٹ کا اقتباس لیا'},
  'ستاسې پوسټ ته یې ځواب ورکړ': {'ar': 'ردّ على منشورك', 'ur': 'آپ کی پوسٹ کا جواب دیا'},
  'تاسې یې تعقیب کړل': {'ar': 'بدأ بمتابعتك', 'ur': 'آپ کو فالو کیا'},
  'ستاسې د تعقیب غوښتنه ومنل شوه': {'ar': 'تمت الموافقة على طلب متابعتك', 'ur': 'آپ کی فالو کی درخواست منظور ہو گئی'},
  'تاسې یې یاد کړي یاست': {'ar': 'أشار إليك', 'ur': 'آپ کا ذکر کیا'},
  'تاسې ته یې پیغام ولېږه': {'ar': 'أرسل إليك رسالة', 'ur': 'آپ کو پیغام بھیجا'},
  'نوا ته ښه راغلاست': {'ar': 'مرحبًا بك في نوا', 'ur': 'نوا میں خوش آمدید'},
  'د حساب د تایید په اړه پرېکړه وشوه': {'ar': 'صدر قرار بشأن توثيق حسابك', 'ur': 'آپ کے اکاؤنٹ کی تصدیق پر فیصلہ ہو گیا'},
  'د حساب په اړه مهمه خبرتیا': {'ar': 'إشعار مهم بشأن حسابك', 'ur': 'آپ کے اکاؤنٹ کے بارے میں اہم اطلاع'},
  'ټولې لوستل شوې نښه کول': {'ar': 'تحديد الكل كمقروء', 'ur': 'سب کو پڑھا ہوا نشان زد کریں'},
  'او': {'ar': 'و', 'ur': 'اور'},
  'نور': {'ar': 'آخرين', 'ur': 'دیگر'},
  'یو کارن': {'ar': 'مستخدم', 'ur': 'ایک صارف'},
  'بیا هڅه': {'ar': 'أعد المحاولة', 'ur': 'دوبارہ کوشش کریں'},
  'لنډه پېژندنه': {'ar': 'نبذة تعريفية', 'ur': 'تعارف'},
  'نوم': {'ar': 'الاسم', 'ur': 'نام'},
  'وېبپاڼه': {'ar': 'موقع ويب', 'ur': 'ویب سائٹ'},
  'ځای': {'ar': 'المكان', 'ur': 'مقام'},
  '۱۰۰۰ افغانۍ / میاشت': {
    'ar': '١٬٠٠٠ أفغاني / شهر',
    'ur': '۱،۰۰۰ افغانی / ماہ',
  },
  '۱۲۰۰۰ افغانۍ / کال': {
    'ar': '١٢٬٠٠٠ أفغاني / سنة',
    'ur': '۱۲،۰۰۰ افغانی / سال',
  },
  '۶۰۰۰ افغانۍ / کال': {
    'ar': '٦٬٠٠٠ أفغاني / سنة',
    'ur': '۶،۰۰۰ افغانی / سال',
  },
  '۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)': {
    'ar': '١٬٠٠٠ أفغاني / شهر (٣٠ يوماً)',
    'ur': '۱،۰۰۰ افغانی / ماہ (۳۰ دن)',
  },
  'د پوسټ وده — ۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)': {
    'ar': 'ترويج المنشور — ١٬٠٠٠ أفغاني / شهر (٣٠ يوماً)',
    'ur': 'پوسٹ کو فروغ دیں — ۱،۰۰۰ افغانی / ماہ (۳۰ دن)',
  },
  'د پوسټ Boost — ۱۰۰۰ افغانۍ / میاشت (۳۰ ورځې)': {
    'ar': 'ترويج المنشور — ١٬٠٠٠ أفغاني / شهر (٣٠ يوماً)',
    'ur': 'پوسٹ کو فروغ دیں — ۱،۰۰۰ افغانی / ماہ (۳۰ دن)',
  },
  'د ۱۰۰۰ افغانۍ د یوې میاشتې فیس له اعلان ورکوونکي څخه په بهرني ډول تایید کړئ؛ د اپ دننه تادیه نه ترسره کېږي. ایا تادیه تایید ده؟': {
    'ar': 'تحقق من دفع ١٬٠٠٠ أفغاني عن شهر واحد خارج التطبيق؛ لا تتوفر المدفوعات داخل التطبيق. هل تم تأكيد الدفع؟',
    'ur': 'ایک ماہ کی ۱،۰۰۰ افغانی فیس کی تصدیق ایپ سے باہر کریں؛ ایپ میں ادائیگی دستیاب نہیں۔ کیا ادائیگی کی تصدیق ہو گئی ہے؟',
  },
  'د بانک د تادیې رسید اپلوډ کړئ (حتمي)': {
    'ar': 'ارفع إيصال الدفع المصرفي (مطلوب)',
    'ur': 'بینک ادائیگی کی رسید اپ لوڈ کریں (لازمی)',
  },
  'رسید ټاکل شوی؛ بدلول': {
    'ar': 'تم اختيار الإيصال؛ تغيير',
    'ur': 'رسید منتخب؛ تبدیل کریں',
  },
  'طلایي — ۱۰۰۰ افغانۍ / میاشت یا ۱۲۰۰۰ / کال': {
    'ar': 'ذهبي — ١٬٠٠٠ أفغاني / شهر أو ١٢٬٠٠٠ / سنة',
    'ur': 'سنہری — ۱،۰۰۰ افغانی / ماہ یا ۱۲،۰۰۰ / سال',
  },
  'خړه — ۵۰۰ افغانۍ / میاشت یا ۶۰۰۰ / کال': {
    'ar': 'رمادي — ٥٠٠ أفغاني / شهر أو ٦٬٠٠٠ / سنة',
    'ur': 'سرمئی — ۵۰۰ افغانی / ماہ یا ۶،۰۰۰ / سال',
  },
  '۵۰۰ افغانۍ / میاشت': {
    'ar': '٥٠٠ أفغاني / شهر',
    'ur': '۵۰۰ افغانی / ماہ',
  },
  '۱۲۰۰۰ افغانۍ / کال · رسنۍ او خبریالان': {
    'ar': '١٢٬٠٠٠ أفغاني / سنة · وسائل الإعلام والصحفيون',
    'ur': '۱۲،۰۰۰ افغانی / سال · میڈیا اور صحافی',
  },
  '۶۰۰۰ افغانۍ / کال · دولتي چارواکي': {
    'ar': '٦٬٠٠٠ أفغاني / سنة · المسؤولون الحكوميون',
    'ur': '۶،۰۰۰ افغانی / سال · سرکاری عہدیداران',
  },
  'تاریخچه': {'ps': 'تاریخچه', 'fa': 'تاریخچه', 'en': 'History', 'ar': 'السجل', 'ur': 'تاریخچہ'},
  'نښه شوي پوسټونه': {'ps': 'خوندي شوي', 'fa': 'نشانک‌ها', 'en': 'Bookmarks', 'ar': 'الإشارات المرجعية', 'ur': 'محفوظ شدہ'},
  'خوښ شوي پوسټونه': {'ps': 'خوښونې', 'fa': 'پسندها', 'en': 'Likes', 'ar': 'الإعجابات', 'ur': 'پسندیدگیاں'},
  'کتل شوې ویډیوګانې': {'ps': 'کتل شوې ویډیوګانې', 'fa': 'ویدیوهای تماشا‌شده', 'en': 'Watched videos', 'ar': 'الفيديوهات التي تمت مشاهدتها', 'ur': 'دیکھی گئی ویڈیوز'},
  'لوستل شوي پوسټونه': {'ps': 'لوستل شوي مقالې / پوسټونه', 'fa': 'مقاله‌ها و نوشته‌های خوانده‌شده', 'en': 'Read Articles/Posts', 'ar': 'المقالات والمنشورات المقروءة', 'ur': 'پڑھے گئے مضامین / پوسٹس'},
  'تر اوسه مو خوښونه نه دي ثبت کړي.': {'ps': 'تر اوسه مو هېڅ پوسټ نه دی خوښ کړی.', 'fa': 'هنوز هیچ نوشته‌ای را نپسندیده‌اید.', 'en': 'You have not liked any posts yet.', 'ar': 'لم تسجل إعجابك بأي منشور بعد.', 'ur': 'آپ نے ابھی تک کوئی پوسٹ پسند نہیں کی۔'},
  'تر اوسه مو ویډیو نه ده کتلي.': {'ps': 'تر اوسه مو هېڅ ویډیو نه ده کتلي.', 'fa': 'هنوز ویدیویی تماشا نکرده‌اید.', 'en': 'You have not watched any videos yet.', 'ar': 'لم تشاهد أي فيديو بعد.', 'ur': 'آپ نے ابھی تک کوئی ویڈیو نہیں دیکھی۔'},
  'تر اوسه مو پوسټ نه دی لوستی.': {'ps': 'تر اوسه مو هېڅ پوسټ یا مقاله نه ده لوستې.', 'fa': 'هنوز مقاله یا نوشته‌ای نخوانده‌اید.', 'en': 'You have not read any articles or posts yet.', 'ar': 'لم تقرأ أي مقال أو منشور بعد.', 'ur': 'آپ نے ابھی تک کوئی مضمون یا پوسٹ نہیں پڑھی۔'},
  'تر اوسه مو پوسټ نه دی خوندي کړی.': {'ps': 'تر اوسه مو هېڅ پوسټ نه دی خوندي کړی.', 'fa': 'هنوز هیچ نوشته‌ای ذخیره نکرده‌اید.', 'en': 'You have not bookmarked any posts yet.', 'ar': 'لم تحفظ أي منشور بعد.', 'ur': 'آپ نے ابھی تک کوئی پوسٹ محفوظ نہیں کی۔'},
  'Edit message': {'ps':'پیغام سمول','fa':'ویرایش پیام','en':'Edit message','ar':'تعديل الرسالة','ur':'پیغام میں ترمیم کریں'},
  'Edited': {'ps':'سم شوی','fa':'ویرایش‌شده','en':'Edited','ar':'تم التعديل','ur':'ترمیم شدہ'},
  'Delete for me': {'ps':'یوازې زما لپاره حذف','fa':'حذف فقط برای من','en':'Delete for me','ar':'حذف من أجلي','ur':'صرف میرے لیے حذف کریں'},
  'Delete message': {'ps':'پیغام حذفول','fa':'حذف پیام','en':'Delete message','ar':'حذف الرسالة','ur':'پیغام حذف کریں'},
  'Pin message': {'ps':'پیغام سنجاقول','fa':'سنجاق کردن پیام','en':'Pin message','ar':'تثبيت الرسالة','ur':'پیغام پن کریں'},
  'Unpin message': {'ps':'د پیغام سنجاق لرې کول','fa':'برداشتن سنجاق پیام','en':'Unpin message','ar':'إلغاء تثبيت الرسالة','ur':'پیغام سے پن ہٹائیں'},
  'Copy text': {'ps':'متن کاپي کول','fa':'کپی متن','en':'Copy text','ar':'نسخ النص','ur':'متن کاپی کریں'},
  'Mark as read': {'ps':'د لوستل شوي په توګه نښه','fa':'علامت‌گذاری به‌عنوان خوانده‌شده','en':'Mark as read','ar':'تحديد كمقروء','ur':'پڑھا ہوا نشان زد کریں'},
  'Mark as unread': {'ps':'د نه لوستل شوي په توګه نښه','fa':'علامت‌گذاری به‌عنوان خوانده‌نشده','en':'Mark as unread','ar':'تحديد كغير مقروء','ur':'ان پڑھ نشان زد کریں'},
  'Pinned message': {'ps':'سنجاق شوی پیغام','fa':'پیام سنجاق‌شده','en':'Pinned message','ar':'رسالة مثبتة','ur':'پن کیا گیا پیغام'},
  'Edit message text': {'ps':'د پیغام متن سم کړئ','fa':'متن پیام را ویرایش کنید','en':'Edit message text','ar':'تعديل نص الرسالة','ur':'پیغام کا متن تبدیل کریں'},
  'Message updated': {'ps':'پیغام سم شو','fa':'پیام ویرایش شد','en':'Message updated','ar':'تم تعديل الرسالة','ur':'پیغام میں ترمیم ہو گئی'},
  'Text copied': {'ps':'متن کاپي شو','fa':'متن کپی شد','en':'Text copied','ar':'تم نسخ النص','ur':'متن کاپی ہو گیا'},
  'Message deleted for you': {'ps':'پیغام یوازې ستاسې له خبرو حذف شو','fa':'پیام فقط برای شما حذف شد','en':'Message deleted for you','ar':'تم حذف الرسالة من محادثتك فقط','ur':'پیغام صرف آپ کی گفتگو سے حذف ہوا'},
  'Delete this message?': {'ps':'دا پیغام حذف کړئ؟','fa':'این پیام حذف شود؟','en':'Delete this message?','ar':'هل تريد حذف هذه الرسالة؟','ur':'کیا یہ پیغام حذف کریں؟'},
  'Delete this message only for you?': {'ps':'دا پیغام یوازې له خپلو خبرو حذف کړئ؟','fa':'این پیام فقط از گفتگوی شما حذف شود؟','en':'Delete this message only for you?','ar':'هل تريد حذف الرسالة من محادثتك فقط؟','ur':'کیا یہ پیغام صرف آپ کی گفتگو سے حذف کریں؟'},
  'Message pinned': {'ps':'پیغام سنجاق شو','fa':'پیام سنجاق شد','en':'Message pinned','ar':'تم تثبيت الرسالة','ur':'پیغام پن ہو گیا'},
  'Message unpinned': {'ps':'د پیغام سنجاق لرې شو','fa':'سنجاق پیام برداشته شد','en':'Message unpinned','ar':'تم إلغاء تثبيت الرسالة','ur':'پیغام سے پن ہٹا دیا گیا'},


};

String tr(String source, [String? language]) {
  final lang = language ?? AppLanguage.current;
  if (lang == 'ps') {
    return _translations[source]?['ps'] ?? _extraTranslations[source]?['ps'] ?? source;
  }
  if (lang == 'ar' || lang == 'ur') {
    final au = _arUrTranslations[source]?[lang] ??
        _translations[source]?[lang] ?? _extraTranslations[source]?[lang];
    if (au != null && au.isNotEmpty) return au;
    // No Arabic/Urdu entry yet: English is a better fallback than leaving Pashto source text.
    return _translations[source]?['en'] ?? _extraTranslations[source]?['en'] ?? source;
  }
  return _translations[source]?[lang] ?? _extraTranslations[source]?[lang] ?? source;
}

String _toastFallback(String language) {
  switch (language) {
    case 'fa':
      return 'خطایی رخ داد. لطفاً دوباره تلاش کنید.';
    case 'ar':
      return 'حدث خطأ ما. يرجى المحاولة مرة أخرى.';
    case 'ur':
      return 'کچھ غلط ہو گیا۔ براہ کرم دوبارہ کوشش کریں۔';
    case 'en':
      return 'Something went wrong. Please try again.';
    default:
      return 'یوه ستونزه رامنځته شوه. مهرباني وکړئ بیا هڅه وکړئ.';
  }
}

/// Localizes an Overlay toast from its source text or an already-translated
/// English/Pashto value, using the currently selected app language.
String localizeToastText(String message, [String? language]) {
  final lang = (language ?? AppLanguage.current) == 'prs'
      ? 'fa'
      : (language ?? AppLanguage.current);
  final value = message.trim();
  if (value.isEmpty) return value;
  final dictionaries = <Map<String, Map<String, String>>>[
    _translations,
    _extraTranslations,
    _arUrTranslations,
  ];

  for (final dictionary in dictionaries) {
    final direct = dictionary[value];
    if (direct != null) {
      final localized = direct[lang];
      if (localized != null && localized.isNotEmpty) return localized;
      if (lang == 'ps') return value;
      return _toastFallback(lang);
    }
  }

  for (final dictionary in dictionaries) {
    for (final entry in dictionary.entries) {
      if (entry.value.values.any((candidate) => candidate.trim() == value)) {
        final localized = entry.value[lang];
        if (localized != null && localized.isNotEmpty) return localized;
        if (lang == 'ps') return entry.key;
        return _toastFallback(lang);
      }
    }
  }

  var bestPrefix = '';
  String? bestTranslation;
  for (final dictionary in dictionaries) {
    for (final entry in dictionary.entries) {
      final candidates = <String>{entry.key, ...entry.value.values};
      for (final candidate in candidates) {
        if (candidate.isEmpty || candidate.length <= bestPrefix.length ||
            !value.startsWith(candidate)) continue;
        final localized = entry.value[lang] ?? (lang == 'ps' ? entry.key : null);
        if (localized == null || localized.isEmpty) continue;
        bestPrefix = candidate;
        bestTranslation = localized;
      }
    }
  }
  if (bestTranslation != null) {
    return '$bestTranslation${value.substring(bestPrefix.length)}';
  }

  final hasRtl = RegExp(r'[\u0600-\u06FF]').hasMatch(value);
  if (lang == 'en' && !hasRtl) return value;
  if (lang == 'ps' && hasRtl) return value;
  return _toastFallback(lang);
}
String localizeDigits(String value, [String? language]) {
  if ((language ?? AppLanguage.current) == 'en') return value;
  const digits = '۰۱۲۳۴۵۶۷۸۹';
  return value.replaceAllMapped(
    RegExp(r'[0-9]'),
    (match) => digits[int.parse(match[0]!)],
  );
}

class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.locale,
    this.strutStyle,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final Locale? locale;
  final StrutStyle? strutStyle;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: AppLanguage.notifier,
        builder: (context, language, _) => material.Text(
          tr(data, language),
          style: style,
          textAlign: textAlign,
          textDirection: textDirection,
          maxLines: maxLines,
          overflow: overflow,
          softWrap: softWrap,
          locale: locale ?? Locale(language),
          strutStyle: strutStyle,
          semanticsLabel: semanticsLabel,
          textWidthBasis: textWidthBasis,
          textHeightBehavior: textHeightBehavior,
          selectionColor: selectionColor,
        ),
      );
}

class VideoAutoplayPreference {
  VideoAutoplayPreference._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _key = 'rasanay_video_autoplay_cellular_v1';

  static Future<bool> read() async =>
      await _storage.read(key: _key) == 'true';

  static Future<void> write(bool enabled) =>
      _storage.write(key: _key, value: enabled ? 'true' : 'false');
}

/// Device-local private activity history, partitioned by the signed-in account.
/// Bookmarks remain server-backed and are intentionally not stored here.
class LocalHistoryStore {
  LocalHistoryStore._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static Map<String, dynamic>? _activeUser;
  static const Set<String> _types = {'likes', 'watched', 'read'};

  static void setActiveUser(Map<String, dynamic>? user) {
    _activeUser = user == null ? null : Map<String, dynamic>.from(user);
  }

  static String? _storageKey(Map<String, dynamic>? user) {
    if (user == null) return null;
    final identity = (user['id'] ?? user['uid'] ?? user['h'] ?? user['handle'] ?? '')
        .toString().trim().toLowerCase();
    if (identity.isEmpty) return null;
    final encoded = base64Url.encode(utf8.encode(identity)).replaceAll('=', '');
    return 'rasanay_local_history_v1_$encoded';
  }

  static Future<Map<String, dynamic>> _read(Map<String, dynamic>? user) async {
    final key = _storageKey(user);
    if (key == null) return <String, dynamic>{};
    try {
      final raw = await _storage.read(key: key);
      if (raw == null || raw.isEmpty) return <String, dynamic>{};
      final value = jsonDecode(raw);
      if (value is! Map) return <String, dynamic>{};
      return <String, dynamic>{
        for (final type in _types) type: value[type] is List ? value[type] : <dynamic>[],
      };
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<List<Map<String, dynamic>>> entries(Map<String, dynamic>? user, String type) async {
    if (!_types.contains(type)) return <Map<String, dynamic>>[];
    final raw = (await _read(user))[type];
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList(growable: false);
  }

  static Future<void> record(Map<String, dynamic>? user, String type, Map<String, dynamic> post, {String? videoUrl}) async {
    if (!_types.contains(type)) return;
    final key = _storageKey(user);
    final id = (post['id'] ?? post['pid'] ?? '').toString().trim();
    if (key == null || id.isEmpty) return;
    try {
      final value = await _read(user);
      final items = (value[type] as List? ?? const <dynamic>[])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
      items.removeWhere((item) => item['id']?.toString() == id);
      final entry = <String, dynamic>{
        'id': id, 'at': DateTime.now().millisecondsSinceEpoch,
        'post': Map<String, dynamic>.from(post),
      };
      if (videoUrl != null && videoUrl.isNotEmpty) entry['video'] = videoUrl;
      items.insert(0, entry);
      value[type] = items.take(75).toList();
      await _storage.write(key: key, value: jsonEncode(value));
    } catch (_) {
      // History writes must never interrupt posting or playback.
    }
  }

  static Future<void> remove(Map<String, dynamic>? user, String type, String postId) async {
    if (!_types.contains(type) || postId.trim().isEmpty) return;
    final key = _storageKey(user);
    if (key == null) return;
    try {
      final value = await _read(user);
      value[type] = (value[type] as List? ?? const <dynamic>[])
          .whereType<Map>().map((item) => Map<String, dynamic>.from(item))
          .where((item) => item['id']?.toString() != postId).toList();
      await _storage.write(key: key, value: jsonEncode(value));
    } catch (_) {}
  }

  static Future<void> recordActive(String type, String postId, {String? videoUrl}) async {
    final user = _activeUser;
    if (user == null || postId.trim().isEmpty) return;
    await record(user, type, <String, dynamic>{'id': postId}, videoUrl: videoUrl);
  }
}

class SavedAccountStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _accountsKey = 'rasanay_saved_accounts_v1';
  static const String _activeKey = 'rasanay_active_account_v1';

  /// Set when Android Keystore/EncryptedSharedPreferences cannot decrypt its
  /// old values (for example BAD_DECRYPT after reinstall or backup restore).
  /// main() checks this before restoring any cached profile.
  static bool storageRecoveryRequired = false;
  static Future<void> Function()? onStorageRecovery;
  static Future<void>? _storageRecovery;

  static Future<void> _recoverCorruptStorage(PlatformException error) async {
    storageRecoveryRequired = true;
    _storageRecovery ??= _purgeCorruptStorage();
    await _storageRecovery;
  }

  static Future<void> _purgeCorruptStorage() async {
    try {
      await _storage.deleteAll();
    } on PlatformException {
      // The Keystore data may already be unusable. Never expose the native
      // BadPaddingException/BAD_DECRYPT message to the login UI.
    } catch (_) {}
    try {
      await onStorageRecovery?.call();
    } catch (_) {}
  }

  static Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } on PlatformException catch (error) {
      await _recoverCorruptStorage(error);
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException catch (error) {
      await _recoverCorruptStorage(error);
    } catch (_) {}
  }

  static Future<void> _delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on PlatformException catch (error) {
      await _recoverCorruptStorage(error);
    } catch (_) {}
  }

  static Future<String?> activeHandle() => _read(_activeKey);

  static Future<List<Map<String, dynamic>>> all() async {
    final raw = await _read(_accountsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.whereType<Map>().map((row) =>
          row.map((key, value) => MapEntry(key.toString(), value))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(Map<String, dynamic> user, {String? sessionKey}) async {
    final handle = (user['h'] ?? '').toString().trim().toLowerCase();
    if (handle.isEmpty) return;
    final items = await all();
    items.removeWhere((row) => (row['handle'] ?? '').toString().toLowerCase() == handle);
    items.insert(0, {
      'handle': handle,
      'name': (user['n'] ?? handle).toString(),
      'session_key': sessionKey ?? handle,
      'avatar': (user['avatar'] ?? '').toString(),
      'role': (user['role'] ?? '').toString(),
      'v': user['v'] ?? user['verified'] ?? false,
      'verified_tier': user['verified_tier'] ?? 'blue',
      'mini_badge': user['mini_badge'] ?? '',
      'organization_logo': user['organization_logo'] ?? '',
      'is_spokesperson': user['is_spokesperson'] ?? false,
      'organization_name': user['organization_name'] ?? '',
    });
    await _write(_accountsKey, jsonEncode(items));
    await setActive(sessionKey ?? handle);
  }

  static Future<void> setActive(String sessionKey) =>
      _write(_activeKey, sessionKey.toLowerCase());

  /// Clears only the active pointer, preserving saved account choices for
  /// the login chooser after a server-side session expires.
  static Future<void> clearActive() => _delete(_activeKey);

  static Future<void> remove(String handle) async {
    final items = await all();
    var sessionKey = handle.toLowerCase();
    for (final row in items) {
      if ((row['handle'] ?? '').toString().toLowerCase() == handle.toLowerCase()) {
        sessionKey = (row['session_key'] ?? handle).toString().toLowerCase();
        break;
      }
    }
    items.removeWhere((row) => (row['handle'] ?? '').toString().toLowerCase() == handle.toLowerCase());
    await _write(_accountsKey, jsonEncode(items));
    if ((await activeHandle())?.toLowerCase() == sessionKey) {
      if (items.isEmpty) {
        await _delete(_activeKey);
      } else {
        await setActive((items.first['session_key'] ?? items.first['handle']).toString());
      }
    }
  }
}

bool _verifiedBool(dynamic value) =>
    value == true || value == 1 || value == '1';

int _verifiedTimestamp(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString()) ?? 0;
}

class AppEntitlements {
  const AppEntitlements({
    required this.verifiedTier,
    required this.isStaff,
    required this.canLongPost,
    required this.maxPostCharacters,
    required this.canUploadLongVideo,
    required this.maxVideoSeconds,
    required this.canDownloadVideo,
    required this.canEditPosts,
    required this.maxPostEditsPerHour,
    required this.postEditWindowSeconds,
    required this.priorityReplies,
    required this.priorityNotifications,
    required this.canSponsorPosts,
    required this.canManageOrganization,
    required this.noCommercialAds,
    required this.canManageNawaInnovations,
    required this.reducedAds,
  });

  final String verifiedTier;
  final bool isStaff;
  final bool canLongPost;
  final int maxPostCharacters;
  final bool canUploadLongVideo;
  final int maxVideoSeconds;
  final bool canDownloadVideo;
  final bool canEditPosts;
  final int maxPostEditsPerHour;
  final int postEditWindowSeconds;
  final bool priorityReplies;
  final bool priorityNotifications;
  final bool canSponsorPosts;
  final bool canManageOrganization;
  final bool noCommercialAds;
  final bool canManageNawaInnovations;
  final bool reducedAds;

  factory AppEntitlements.fromUser(Map<String, dynamic>? user) {
    if (user == null) {
      return const AppEntitlements(
        verifiedTier: 'none', isStaff: false, canLongPost: false,
        maxPostCharacters: 280, canUploadLongVideo: false,
        maxVideoSeconds: 60, canDownloadVideo: false,
        canEditPosts: false, maxPostEditsPerHour: 0,
        postEditWindowSeconds: 0, priorityReplies: false,
        priorityNotifications: false, canSponsorPosts: false,
        canManageOrganization: false, noCommercialAds: false,
        canManageNawaInnovations: false, reducedAds: false,
      );
    }
    final raw = user['entitlements'];
    final values = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    dynamic read(String key) => values.containsKey(key) ? values[key] : user[key];
    bool flag(String key, bool fallback) {
      final value = read(key);
      return value == null ? fallback : _verifiedBool(value);
    }
    int number(String key, int fallback) {
      final value = read(key);
      return value == null ? fallback : (value is num ? value.toInt() : int.tryParse('$value') ?? fallback);
    }
    final role = (user['role'] ?? '').toString().toLowerCase();
    final handle = (user['h'] ?? user['handle'] ?? '').toString().toLowerCase();
    final staff = role == 'admin' || role == 'moderator' || role == 'staff' ||
        const {'afghan_rasanay', 'afghanrasanay', 'nawa'}.contains(handle);
    final tier = (values['verified_tier'] ?? user['verified_tier'] ?? 'none').toString().toLowerCase();
    final accountStatus = (user['account_status'] ?? 'active').toString().toLowerCase();
    final accountActive = !_verifiedBool(user['_restricted']) &&
        (accountStatus.isEmpty || accountStatus == 'active');
    final reviewPending = (user['verification_review_status'] ?? '').toString() == 'pending_re_review';
    final hasBadge = !reviewPending &&
        (tier != 'none' || _verifiedBool(user['v'] ?? user['verified']));
    final badgeEligible = accountActive && (staff || hasBadge);
    final paidOrganizationTier = !reviewPending && (tier == 'gold' || tier == 'gray');
    final organizationSponsoredBlue = !reviewPending &&
        tier == 'blue' && (user['badge_source'] ?? '').toString() == 'org_sponsored';
    final canSponsor = accountActive && (staff || (!reviewPending && (tier == 'blue' || tier == 'gold')));
    return AppEntitlements(
      verifiedTier: tier,
      isStaff: flag('is_staff', staff),
      canLongPost: flag('can_long_post', badgeEligible),
      maxPostCharacters: number('max_post_characters', badgeEligible ? 25000 : 280).clamp(280, 25000).toInt(),
      canUploadLongVideo: flag('can_upload_long_video', badgeEligible),
      maxVideoSeconds: number('max_video_seconds', badgeEligible ? 600 : 60).clamp(60, 600).toInt(),
      canDownloadVideo: flag('can_download_video', badgeEligible),
      canEditPosts: flag('can_edit_posts', badgeEligible),
      maxPostEditsPerHour: number('max_post_edits_per_hour', badgeEligible ? 5 : 0).clamp(0, 5).toInt(),
      postEditWindowSeconds: number('post_edit_window_seconds', badgeEligible ? 3600 : 0).clamp(0, 3600).toInt(),
      priorityReplies: flag('priority_replies', badgeEligible),
      priorityNotifications: flag('priority_notifications', badgeEligible),
      canSponsorPosts: flag('can_sponsor_posts', canSponsor),
      canManageOrganization: flag('can_manage_organization', _verifiedBool(user['can_manage_organization'])),
      noCommercialAds: flag(
        'no_commercial_ads',
        accountActive && (staff ? false : (paidOrganizationTier || organizationSponsoredBlue)),
      ),
      canManageNawaInnovations: accountActive,
      // Blue receives fewer commercial sponsored cards; official org-sponsored Blue accounts are ad-free in the main feed.
      reducedAds: flag(
        'reduced_ads',
        accountActive && (staff || (!reviewPending && tier == 'blue' && !organizationSponsoredBlue)),
      ),
    );
  }
}

class CreatorReadiness {
  const CreatorReadiness({
    required this.ageKnown,
    required this.age18Plus,
    required this.accountActive,
    required this.metricsReady,
    required this.creatorMonetizationReady,
    required this.followers,
    required this.posts30d,
    required this.views30d,
  });

  final bool ageKnown;
  final bool age18Plus;
  final bool accountActive;
  final bool metricsReady;
  final bool creatorMonetizationReady;
  final int followers;
  final int posts30d;
  final int views30d;

  factory CreatorReadiness.fromMap(Map<String, dynamic>? value) {
    final map = value ?? const <String, dynamic>{};
    bool flag(String key) => _verifiedBool(map[key]);
    int count(String key) {
      final raw = map[key];
      return raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
    }
    final ageKnown = flag('age_known');
    final age18Plus = ageKnown && (flag('age_18_plus') || flag('is_18_plus'));
    final accountActive = flag('account_active');
    final metricsReady = flag('metrics_ready');
    return CreatorReadiness(
      ageKnown: ageKnown,
      age18Plus: age18Plus,
      accountActive: accountActive,
      metricsReady: metricsReady,
      creatorMonetizationReady: flag('creator_monetization_ready') && age18Plus && accountActive && metricsReady,
      followers: count('followers'),
      posts30d: count('posts_30d'),
      views30d: count('views_30d'),
    );
  }
}

int verifiedPostLimit(Map<String, dynamic>? user) =>
    AppEntitlements.fromUser(user).maxPostCharacters;

class VerifiedName extends StatelessWidget {
  factory VerifiedName.fromUser(
    Map<String, dynamic> user, {
    TextStyle? style,
    TextOverflow? overflow,
    bool singleLine = false,
  }) => VerifiedName(
        name: (user['n'] ?? user['name'] ?? '').toString(),
        verified: _verifiedBool(user['v'] ?? user['verified']),
        verifiedTier: (user['verified_tier'] ?? user['verifiedTier'] ?? 'blue').toString(),
        miniBadge: (user['mini_badge'] ?? user['miniBadge'] ?? '').toString(),
        miniBadgeLogo: (_verifiedBool(user['is_affiliated_brand'] ?? user['isAffiliatedBrand'])
            ? (user['organization_parent_logo'] ?? '')
            : (user['organization_logo'] ?? user['miniBadgeLogo'] ?? '')).toString(),
        isAffiliatedBrand: _verifiedBool(user['is_affiliated_brand'] ?? user['isAffiliatedBrand']),
        organizationAffiliated: _verifiedBool(user['organization_affiliated'] ?? user['organizationAffiliated']),
        parentOrganizationName: (user['organization_parent_name'] ?? user['parentOrganizationName'] ?? '').toString(),
        parentOrganizationHandle: (user['organization_parent_handle'] ?? user['parentOrganizationHandle'] ?? '').toString(),
        verifiedSince: _verifiedTimestamp(user['verified_since'] ?? user['verifiedSince']),
        badgeReason: (user['verified_reason'] ?? user['badge_reason'] ?? user['verification_reason'] ?? '').toString(),
        badgeExpiresAt: _verifiedTimestamp(user['badge_expires_at'] ?? user['verified_until'] ?? user['badgeExpiresAt']),
        idVerified: _verifiedBool(user['id_verified'] ?? user['idVerified']),
        isSpokesperson: _verifiedBool(user['is_spokesperson'] ?? user['isSpokesperson']),
        automatedAccount: _verifiedBool(user['automated_account'] ?? user['automatedAccount']),
        parodyAccount: _verifiedBool(user['parody_account'] ?? user['parodyAccount']),
        privateAccount: _verifiedBool(user['private'] ?? user['private_account'] ?? user['privateAccount']),
        organizationName: (_verifiedBool(user['is_affiliated_brand'] ?? user['isAffiliatedBrand'])
            ? (user['organization_parent_name'] ?? '')
            : (user['organization_name'] ?? user['organizationName'] ?? '')).toString(),
        style: style,
        overflow: overflow,
        singleLine: singleLine,
      );

  const VerifiedName({
    super.key,
    required this.name,
    required this.verified,
    this.verifiedTier = 'blue',
    this.miniBadge = '',
    this.miniBadgeLogo = '',
    this.isAffiliatedBrand = false,
    this.organizationAffiliated = false,
    this.parentOrganizationName = '',
    this.parentOrganizationHandle = '',
    this.verifiedSince = 0,
    this.badgeReason = '',
    this.badgeExpiresAt = 0,
    this.idVerified = false,
    this.isSpokesperson = false,
    this.automatedAccount = false,
    this.parodyAccount = false,
    this.privateAccount = false,
    this.organizationName = '',
    this.style,
    this.overflow,
    this.singleLine = false,
  });
  final String name;
  final bool verified;
  final String verifiedTier;
  final String miniBadge;
  final String miniBadgeLogo;
  final bool isAffiliatedBrand;
  final bool organizationAffiliated;
  final String parentOrganizationName;
  final String parentOrganizationHandle;
  final int verifiedSince;
  final String badgeReason;
  final int badgeExpiresAt;
  final bool idVerified;
  final bool isSpokesperson;
  final bool automatedAccount;
  final bool parodyAccount;
  final bool privateAccount;
  final String organizationName;
  final TextStyle? style;
  final TextOverflow? overflow;
  final bool singleLine;

  String get _organizationBadgeTitle => isAffiliatedBrand
      ? (parentOrganizationName.isEmpty ? tr('د سازمان فرعي برانډ') : parentOrganizationName)
      : (organizationName.isEmpty ? tr('د سازمان کارکوونکی') : organizationName);

  Color get _tierColor {
    switch (verifiedTier) {
      case 'gold':
        return const Color(0xFFD4AF37);
      case 'gray':
        return const Color(0xFF829AAB);
      default:
        return const Color(0xFF1D9BF0);
    }
  }

  void _showAffiliationInfo(BuildContext context, {bool staff = false}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.apartment_outlined, color: Color(0xFFD4AF37)),
              const SizedBox(width: 9),
              Expanded(child: Text(staff ? tr('د نوا کارکوونکی') : _organizationBadgeTitle,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            ]),
            const SizedBox(height: 12),
            Text(staff ? tr('د نوا کارکوونکي نښه یوازې د نوا کاري تړاو ښيي او رنګه تایید نه ورکوي.') : tr('سازماني تړاو د کار یا غړیتوب اړیکه ښيي؛ دا په خپله د شخصي هویت تایید نه دی.'),
              style: const TextStyle(height: 1.5)),
            if (!staff && parentOrganizationHandle.isNotEmpty) ...[
              const SizedBox(height: 8),
              Directionality(textDirection: TextDirection.ltr, child: Text('@$parentOrganizationHandle')),
            ],
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
          Text(name, style: style, overflow: overflow,
            maxLines: singleLine ? 1 : null, softWrap: !singleLine),
          if (verified)
            Builder(builder: (badgeContext) {
              final isOrganizationTier = verifiedTier == 'gold';
              final isPublicSectorTier = verifiedTier == 'gray';
              final badgeTitle = isOrganizationTier
                  ? tr('طلایي تایید')
                  : isPublicSectorTier
                      ? tr('خړ تایید')
                      : tr('آبي تایید');
              final fallbackReason = isAffiliatedBrand && parentOrganizationHandle.isNotEmpty
                  ? tr('د دې سازمان فرعي برانډ؛ له ') + '@' + parentOrganizationHandle
                  : miniBadge == 'organization'
                      ? (parentOrganizationHandle.isNotEmpty
                          ? tr('له سازمان سره تړلی حساب: ') + '@' + parentOrganizationHandle
                          : tr('له سازمان سره تړلی حساب: ') + organizationName)
                      : isOrganizationTier
                          ? tr('د سازمان د ثبت او د استازي اسناد ارزول شوي.')
                          : isPublicSectorTier
                              ? tr('رسمي دولتي یا څو اړخیز حساب د ادارې له خوا تایید شوی.')
                              : tr('د عامه هویت او مسلکي فعالیت شواهد د ادارې له خوا ارزول شوي.');
              final verifiedReason = badgeReason.trim().isNotEmpty
                  ? badgeReason.trim()
                  : fallbackReason;
              return Tooltip(
                message: tr('تایید شوی حساب'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    showModalBottomSheet<void>(
                      context: badgeContext,
                      showDragHandle: true,
                      isScrollControlled: true,
                      backgroundColor: Theme.of(badgeContext).brightness == Brightness.dark ? Colors.black : Colors.white,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      builder: (sheetContext) => SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Icon(Icons.verified_rounded, color: _tierColor, size: 25),
                                const SizedBox(width: 9),
                                Expanded(child: Text(badgeTitle,
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                              ]),
                              const SizedBox(height: 13),
                              Text(verifiedReason, softWrap: true, style: const TextStyle(fontSize: 14, height: 1.45)),
                              if (verifiedSince > 0) ...[
                                const SizedBox(height: 13),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.calendar_month_outlined),
                                  title: Text(tr('تایید شوی له')),
                                  subtitle: Text(MaterialLocalizations.of(sheetContext).formatMonthYear(
                                    DateTime.fromMillisecondsSinceEpoch(
                                      verifiedSince < 1000000000000 ? verifiedSince * 1000 : verifiedSince,
                                    ),
                                  )),
                                ),
                              ],
                              if (badgeExpiresAt > 0) ...[
                                const SizedBox(height: 8),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.event_busy_outlined),
                                  title: Text(tr('د نښې د پای نېټه')),
                                  subtitle: Text(MaterialLocalizations.of(sheetContext).formatMediumDate(
                                    DateTime.fromMillisecondsSinceEpoch(
                                      badgeExpiresAt < 1000000000000 ? badgeExpiresAt * 1000 : badgeExpiresAt,
                                    ),
                                  )),
                                ),
                              ],
                              const SizedBox(height: 3),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  idVerified
                                      ? Icons.verified_user_outlined
                                      : Icons.info_outline_rounded,
                                  color: idVerified
                                      ? const Color(0xFF1D9BF0)
                                      : Theme.of(sheetContext).hintColor,
                                ),
                                title: Text(tr('د هویت د تایید حالت')),
                                subtitle: Text(
                                  idVerified
                                      ? tr('د هویت تایید شوی')
                                      : tr('د هویت تایید شوی نه دی'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(Icons.verified, color: _tierColor, size: 17),
                  ),
                ),
              );
            }),
          if (miniBadge == 'staff')
            Tooltip(
              message: tr('د نوا کارکوونکی'),
              child: InkWell(
                borderRadius: BorderRadius.circular(5),
                onTap: () => _showAffiliationInfo(context, staff: true),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.asset('assets/images/nawa_logo.png', width: 16, height: 16, fit: BoxFit.cover),
                ),
              ),
            ),
          if (miniBadge == 'organization' || miniBadge == 'organization_brand' ||
              organizationAffiliated || isAffiliatedBrand)
            Tooltip(
              message: _organizationBadgeTitle,
              child: InkWell(
                borderRadius: BorderRadius.circular(5),
                onTap: () => _showAffiliationInfo(context),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: miniBadgeLogo.isEmpty
                        ? Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(.14),
                              border: Border.all(color: const Color(0xFFD4AF37), width: 1),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(Icons.apartment_outlined, size: 11, color: Color(0xFFD4AF37)),
                          )
                        : Image.network(
                            miniBadgeLogo,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xFFD4AF37).withOpacity(.14),
                              alignment: Alignment.center,
                              child: const Icon(Icons.apartment_outlined, size: 11, color: Color(0xFFD4AF37)),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          if (privateAccount)
            Tooltip(
              message: tr('شخصي حساب'),
              child: const Icon(Icons.lock_outline_rounded, size: 15, color: Color(0xFF71767B)),
            ),
          if (automatedAccount)
            Tooltip(
              message: tr('اتومات حساب'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFF1D9BF0).withOpacity(.10), borderRadius: BorderRadius.circular(5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.smart_toy_outlined, size: 11, color: Color(0xFF1D9BF0)),
                  const SizedBox(width: 3),
                  Text(tr('اتومات حساب'), style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF1D9BF0))),
                ]),
              ),
            ),
          if (parodyAccount)
            Tooltip(
              message: tr('طنزي / مینه‌وال حساب'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFF8A63D2).withOpacity(.10), borderRadius: BorderRadius.circular(5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.theater_comedy_outlined, size: 11, color: Color(0xFF8A63D2)),
                  const SizedBox(width: 3),
                  Text(tr('طنزي / مینه‌وال حساب'), style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF8A63D2))),
                ]),
              ),
            ),
          if (isSpokesperson)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF536471).withOpacity(.12),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                tr('ویاند'),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF536471),
                ),
              ),
            ),
        ];
    if (singleLine) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [Flexible(child: children.first), ...children.skip(1)],
      );
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 3,
      runSpacing: 2,
      children: children,
    );
  }
}

int _gregorianToJdn(int year, int month, int day) {
  final a = (14 - month) ~/ 12;
  final y = year + 4800 - a;
  final m = month + 12 * a - 3;
  return day + ((153 * m + 2) ~/ 5) + 365 * y + (y ~/ 4) -
      (y ~/ 100) + (y ~/ 400) - 32045;
}

int _jalaliMarch(int jy) {
  const breaks = [-61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181,
    1210, 1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178];
  final gy = jy + 621;
  var leapJ = -14;
  var jp = breaks.first;
  var jump = 0;
  for (var i = 1; i < breaks.length; i++) {
    final jm = breaks[i];
    jump = jm - jp;
    if (jy < jm) break;
    leapJ += (jump ~/ 33) * 8 + ((jump % 33) ~/ 4);
    jp = jm;
  }
  final n = jy - jp;
  leapJ += (n ~/ 33) * 8 + (((n % 33) + 3) ~/ 4);
  if (jump % 33 == 4 && jump - n == 4) leapJ++;
  final leapG = (gy ~/ 4) - ((((gy ~/ 100) + 1) * 3) ~/ 4) - 150;
  return 20 + leapJ - leapG;
}

({int year, int month, int day}) _toJalali(DateTime value) {
  var year = value.year - 621;
  var start = _gregorianToJdn(year + 621, 3, _jalaliMarch(year));
  final current = _gregorianToJdn(value.year, value.month, value.day);
  if (current < start) {
    year--;
    start = _gregorianToJdn(year + 621, 3, _jalaliMarch(year));
  }
  var offset = current - start;
  if (offset < 186) {
    return (year: year, month: 1 + offset ~/ 31, day: offset % 31 + 1);
  }
  offset -= 186;
  return (year: year, month: 7 + offset ~/ 30, day: offset % 30 + 1);
}

({int year, int month, int day}) _toHijri(DateTime date) {
  final jdn = _gregorianToJdn(date.year, date.month, date.day);
  int yearStart(int year) =>
      1948440 + 354 * (year - 1) + ((3 + 11 * year) ~/ 30);
  int monthStart(int year, int month) =>
      yearStart(year) + (59 * (month - 1) + 1) ~/ 2;
  var year = ((jdn - 1948440) * 30 ~/ 10631) + 1;
  while (yearStart(year + 1) <= jdn) { year++; }
  while (yearStart(year) > jdn) { year--; }
  var month = 1;
  for (var m = 1; m <= 12; m++) {
    if (monthStart(year, m) <= jdn) { month = m; } else { break; }
  }
  return (year: year, month: month, day: jdn - monthStart(year, month) + 1);
}

String formatCalendarDate(
  dynamic value, {
  String? calendar,
  bool includeYear = true,
}) {
  DateTime? date;
  if (value is DateTime) {
    date = value;
  } else if (value is num) {
    final raw = value.toInt();
    date = DateTime.fromMillisecondsSinceEpoch(raw < 1000000000000 ? raw * 1000 : raw);
  } else if (value is String && value.trim().isNotEmpty) {
    final raw = value.trim();
    date = DateTime.tryParse(raw) ?? DateTime.tryParse(raw + 'T00:00:00Z');
  }
  if (date == null) return tr('معلومات نه دي ورکړل شوي');
  final selectedCalendar = calendar ?? AppCalendar.current;
  late int year;
  late int month;
  late int day;
  late List<String> months;
  if (selectedCalendar == 'shamsi') {
    final converted = _toJalali(date);
    year = converted.year;
    month = converted.month;
    day = converted.day;
    months = AppLanguage.current == 'en'
        ? const ['Farvardin','Ordibehesht','Khordad','Tir','Mordad','Shahrivar','Mehr','Aban','Azar','Dey','Bahman','Esfand']
        : AppLanguage.current == 'fa'
            ? const ['فروردین','اردیبهشت','خرداد','تیر','مرداد','شهریور','مهر','آبان','آذر','دی','بهمن','اسفند']
            : const ['وری','غویی','غبرګولی','چنګاښ','زمری','وږی','تله','لړم','لیندۍ','مرغومی','سلواغه','کب'];
  } else if (selectedCalendar == 'qamari') {
    final converted = _toHijri(date);
    year = converted.year;
    month = converted.month;
    day = converted.day;
    months = AppLanguage.current == 'en'
        ? const ['Muharram','Safar','Rabi I','Rabi II','Jumada I','Jumada II','Rajab','Sha’ban','Ramadan','Shawwal','Dhu al-Qadah','Dhu al-Hijjah']
        : const ['محرم','صفر','ربیع‌الاول','ربیع‌الثاني','جمادی‌الاول','جمادی‌الثاني','رجب','شعبان','رمضان','شوال','ذوالقعده','ذوالحجه'];
  } else {
    year = date.year;
    month = date.month;
    day = date.day;
    months = AppLanguage.current == 'en'
        ? const ['January','February','March','April','May','June','July','August','September','October','November','December']
        : AppLanguage.current == 'fa'
            ? const ['جنوری','فبروری','مارچ','اپریل','می','جون','جولای','آگست','سپتمبر','اکتبر','نوامبر','دسمبر']
            : const ['جنوري','فبروري','مارچ','اپرېل','مې','جون','جولای','اګست','سپتمبر','اکتوبر','نومبر','دسمبر'];
  }
  final output = localizeDigits(day.toString().padLeft(2, '0')) + ' ' + months[month - 1];
  return includeYear ? output + ' ' + localizeDigits(year.toString()) : output;
}

String _shortRelativeDate(DateTime value, String language) {
  if (AppCalendar.current != 'gregorian') {
    return formatCalendarDate(value, includeYear: false);
  }
  const englishMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  const pashtoMonths = [
    'جنوري', 'فبروري', 'مارچ', 'اپرېل', 'مې', 'جون',
    'جولای', 'اګست', 'سپتمبر', 'اکتوبر', 'نوامبر', 'ډسمبر',
  ];
  const dariMonths = [
    'جنوری', 'فبروری', 'مارچ', 'اپریل', 'می', 'جون',
    'جولای', 'آگست', 'سپتامبر', 'اکتبر', 'نوامبر', 'دسامبر',
  ];
  final day = localizeDigits(value.day.toString(), language);
  if (language == 'en') return '${englishMonths[value.month - 1]} $day';
  final month = language == 'fa'
      ? dariMonths[value.month - 1]
      : pashtoMonths[value.month - 1];
  return '$day $month';
}

/// Compact X-style relative time for feeds, replies, notifications and chat.
String formatCompactRelativeTime(dynamic input, {DateTime? now}) {
  final language = AppLanguage.current == 'prs' ? 'fa' : AppLanguage.current;
  DateTime? date;
  if (input is DateTime) {
    date = input.toLocal();
  } else if (input is num) {
    final stamp = input.toInt();
    if (stamp > 0) {
      date = DateTime.fromMillisecondsSinceEpoch(
        stamp < 1000000000000 ? stamp * 1000 : stamp,
      ).toLocal();
    }
  } else {
    final raw = input?.toString().trim() ?? '';
    final stamp = int.tryParse(raw);
    if (stamp != null && stamp > 0) {
      date = DateTime.fromMillisecondsSinceEpoch(
        stamp < 1000000000000 ? stamp * 1000 : stamp,
      ).toLocal();
    } else if (raw.isNotEmpty) {
      date = DateTime.tryParse(raw)?.toLocal();
    }
  }
  if (date == null) return '';
  final current = (now ?? DateTime.now()).toLocal();
  final elapsed = current.difference(date);
  if (elapsed.isNegative || elapsed.inSeconds < 5) {
    return language == 'en' ? 'now' : language == 'fa' ? 'اکنون' : 'اوس';
  }
  final number = (int value) => localizeDigits('$value', language);
  if (elapsed.inSeconds < 60) {
    if (language == 'en') return '${number(elapsed.inSeconds)}s';
    return '${number(elapsed.inSeconds)} ث';
  }
  final isolated = (int value) => language == 'en'
      ? number(value)
      : '\u2066${number(value)}\u2069';
  if (elapsed.inMinutes < 60) {
    if (language == 'en') return '${number(elapsed.inMinutes)}m';
    return '${isolated(elapsed.inMinutes)} د';
  }
  if (elapsed.inHours < 24) {
    if (language == 'en') return '${number(elapsed.inHours)}h';
    return '${isolated(elapsed.inHours)} س';
  }
  if (elapsed.inDays < 7) {
    if (language == 'en') return '${number(elapsed.inDays)}d';
    final unit = language == 'fa' ? 'روز' : (elapsed.inDays == 1 ? 'ورځ' : 'ورځې');
    return '${number(elapsed.inDays)} $unit';
  }
  if (elapsed.inDays < 90) {
    final weeks = elapsed.inDays ~/ 7;
    if (language == 'en') return '${number(weeks)}w';
    return '${isolated(weeks)} ${language == 'fa' ? 'هفته' : 'اونۍ'}';
  }
  return _shortRelativeDate(date, language);
}

OverlayEntry? _appToast;

/// Light, non-blocking notice at the top of the screen.
String localizeErrorMessage(String message) {
  final value = message.trim();
  final lower = value.toLowerCase();
  if (lower.contains('you are being rate-limited') ||
      lower.contains('you are being rate limited') ||
      lower.contains('too many requests') ||
      lower.contains('error 1015') ||
      lower.contains('http 429') ||
      lower.contains('cloudflare')) {
    return 'غوښتنې ډېرې شوې، مهرباني وکړئ څو ثانیې وروسته بیا هڅه وکړئ.';
  }
  final translated = tr(value);
  if (translated != value) return translated;
  final hasRtl = RegExp(r'[\u0600-\u06FF]').hasMatch(value);
  final hasLatin = RegExp(r'[A-Za-z]').hasMatch(value);
  if (AppLanguage.current == 'en' && hasRtl) {
    return 'Something went wrong. Please try again.';
  }
  if (AppLanguage.current == 'ps' && hasLatin && !hasRtl) {
    return 'یوه ستونزه رامنځته شوه. مهرباني وکړئ بیا هڅه وکړئ.';
  }
  return message;
}

bool _looksLikeErrorToast(String message) => RegExp(
  r'(?:error|failed|could not|unable|invalid|denied|exception|timeout|timed out|خطا|خطایی|ستونزه|نه شو|نشد|ناموفق|نامعتبر|ځنډېږي|اړیکه وګورئ|بیا هڅه وکړئ)',
  caseSensitive: false,
).hasMatch(message);

String _localizedToastMessage(
  String message,
  String language, {
  bool preserveUnknown = false,
}) {
  final localized = localizeToastText(message, language);
  if (preserveUnknown && localized == _toastFallback(language)) {
    return message;
  }
  return localized;
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(milliseconds: 3500),
  bool? isError,
  bool preserveMessage = false,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  final previous = _appToast;
  _appToast = null;
  previous?.remove();

  late final OverlayEntry entry;
  void removeEntry() {
    if (!identical(_appToast, entry)) return;
    _appToast = null;
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (_) => _TopActionToast(
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
      isError: isError ?? _looksLikeErrorToast(message),
      preserveMessage: preserveMessage,
      onDismiss: removeEntry,
    ),
  );
  _appToast = entry;
  overlay.insert(entry);
}

class _TopActionToast extends StatefulWidget {
  const _TopActionToast({
    required this.message,
    required this.duration,
    required this.onDismiss,
    this.actionLabel,
    this.onAction,
    this.isError = false,
    this.preserveMessage = false,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final bool isError;
  final bool preserveMessage;
  final VoidCallback onDismiss;

  @override
  State<_TopActionToast> createState() => _TopActionToastState();
}

class _TopActionToastState extends State<_TopActionToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _timer;
  double _dragX = 0;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 230),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -.7),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ));
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    unawaited(_controller.forward());
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_closing) return;
    _closing = true;
    _timer?.cancel();
    if (mounted) await _controller.reverse();
    if (mounted) widget.onDismiss();
  }

  void _runAction() {
    if (_closing) return;
    widget.onAction?.call();
    unawaited(_dismiss());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLanguage.notifier,
      builder: (context, language, _) {
        final message = _localizedToastMessage(
          widget.message,
          language,
          preserveUnknown: widget.preserveMessage,
        );
        final light = Theme.of(context).brightness == Brightness.light;
        final error = widget.isError;
        final errorColor = light ? const Color(0xFFB83A42) : const Color(0xFFFF858B);
        final panelColor = error
            ? (light ? const Color(0xFFFFF4F3) : const Color(0xFF342426))
            : (light ? const Color(0xFFF7F9F9) : const Color(0xFF262A2F));
        final actionLabel = widget.actionLabel == null
            ? null
            : localizeToastText(widget.actionLabel!, language);
        final ink = light ? const Color(0xFF0F1419) : Colors.white;
        final hasAction = actionLabel != null && widget.onAction != null;
        return Positioned(
          top: 8, left: 16, right: 16,
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: true, bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 268),
                  child: SlideTransition(
                    position: _slide,
                    child: FadeTransition(
                      opacity: _fade,
                      child: Transform.translate(
                        offset: Offset(_dragX, 0),
                        child: GestureDetector(
                          onHorizontalDragUpdate: (details) {
                            setState(() => _dragX += details.delta.dx);
                          },
                          onHorizontalDragEnd: (details) {
                            final velocity = details.primaryVelocity ?? 0;
                            if (_dragX.abs() >= 56 || velocity.abs() >= 420) {
                              unawaited(_dismiss());
                            } else {
                              setState(() => _dragX = 0);
                            }
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: BackdropFilter(
                              filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                                decoration: BoxDecoration(
                                  color: panelColor.withOpacity(.94),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: error
                                        ? errorColor.withOpacity(.28)
                                        : ink.withOpacity(.14),
                                    width: .8,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(.30),
                                      blurRadius: 22,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Directionality(
                                  textDirection: language == 'en'
                                      ? TextDirection.ltr
                                      : TextDirection.rtl,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(children: [
                                        Container(
                                          width: 24, height: 24,
                                          decoration: BoxDecoration(
                                            color: error
                                                ? errorColor.withOpacity(.12)
                                                : Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            error ? Icons.error_outline : Icons.check_rounded,
                                            size: 16,
                                            color: error ? errorColor : const Color(0xFF2F3336),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: material.Text(
                                            message,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.start,
                                            style: TextStyle(
                                              color: ink,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ),
                                      ]),
                                      if (hasAction) ...[
                                        const SizedBox(height: 10),
                                        SizedBox(
                                          width: double.infinity,
                                          height: 40,
                                          child: FilledButton(
                                            onPressed: _runAction,
                                            style: FilledButton.styleFrom(
                                              backgroundColor: ink.withOpacity(light ? .08 : .18),
                                              foregroundColor: ink,
                                              elevation: 0,
                                              padding: const EdgeInsets.symmetric(horizontal: 16),
                                              side: BorderSide(color: Colors.white.withOpacity(.10), width: .7),
                                              shape: const StadiumBorder(),
                                              minimumSize: const Size.fromHeight(40),
                                            ),
                                            child: material.Text(
                                              actionLabel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

double clampNawaVideoAspectRatio(double aspectRatio) {
  if (!aspectRatio.isFinite || aspectRatio <= 0) return 16 / 9;
  return aspectRatio.clamp(0.5, 2.0).toDouble();
}

SystemUiOverlayStyle nawaSystemUiOverlayStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: dark
        ? const Color(0xBF0B0E11)
        : const Color(0xBFFFFFFF),
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  );
}

/// Ranks short-form videos using private, device-local interaction history.
/// Missing history never prevents a recency/engagement-based fallback order.
List<Map<String, dynamic>> rankNawaReels(
  List<Map<String, dynamic>> posts, {
  List<Map<String, dynamic>> watchedEntries = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> likedEntries = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> readEntries = const <Map<String, dynamic>>[],
  DateTime? now,
}) {
  if (posts.length < 2) return List<Map<String, dynamic>>.from(posts);

  final authorAffinity = <String, double>{};
  final topicAffinity = <String, double>{};
  final hashtagAffinity = <String, double>{};

  String normalize(dynamic value) =>
      (value ?? '').toString().trim().toLowerCase().replaceFirst(RegExp(r'^#+'), '');

  void addHistory(List<Map<String, dynamic>> entries, double weight) {
    for (final entry in entries) {
      final rawPost = entry['post'];
      final post = rawPost is Map
          ? Map<String, dynamic>.from(rawPost)
          : entry;
      final user = post['user'] is Map
          ? Map<String, dynamic>.from(post['user'] as Map)
          : <String, dynamic>{};
      final author = normalize(
        post['user_id'] ?? post['author_id'] ?? user['id'] ?? user['uid'] ?? user['h'],
      );
      if (author.isNotEmpty) {
        authorAffinity.update(author, (value) => value + weight,
            ifAbsent: () => weight);
      }

      final rawTopic = post['topic'] ?? post['topic_id'] ?? post['topic_slug'];
      final topic = rawTopic is Map
          ? normalize(rawTopic['slug'] ?? rawTopic['id'] ?? rawTopic['name'])
          : normalize(rawTopic);
      if (topic.isNotEmpty) {
        topicAffinity.update(topic, (value) => value + weight,
            ifAbsent: () => weight);
      }

      final tags = <String>{};
      for (final field in ['hashtags', 'tags']) {
        final rawTags = post[field];
        if (rawTags is List) {
          for (final rawTag in rawTags) {
            final tag = normalize(rawTag is Map
                ? rawTag['tag'] ?? rawTag['name'] ?? rawTag['text']
                : rawTag);
            if (tag.isNotEmpty) tags.add(tag);
          }
        } else if (rawTags is String && rawTags.isNotEmpty) {
          for (final match in RegExp(r'#([A-Za-z0-9_\u0600-\u06FF]+)')
              .allMatches(rawTags)) {
            final tag = normalize(match.group(1));
            if (tag.isNotEmpty) tags.add(tag);
          }
        }
      }
      final body = normalize(post['text'] ?? post['body'] ?? post['caption']);
      for (final match in RegExp(r'#([A-Za-z0-9_\u0600-\u06FF]+)')
          .allMatches(body)) {
        final tag = normalize(match.group(1));
        if (tag.isNotEmpty) tags.add(tag);
      }
      for (final tag in tags) {
        hashtagAffinity.update(tag, (value) => value + weight,
            ifAbsent: () => weight);
      }
    }
  }

  addHistory(watchedEntries, 3.0);
  addHistory(likedEntries, 4.0);
  addHistory(readEntries, 1.25);

  double metric(dynamic value) {
    if (value is num) return value.toDouble().clamp(0, 1e12).toDouble();
    return (double.tryParse((value ?? '').toString()) ?? 0)
        .clamp(0, 1e12)
        .toDouble();
  }

  int timestampMs(Map<String, dynamic> post) {
    final raw = post['activity_at'] ?? post['created_at'] ?? post['t'];
    if (raw is DateTime) return raw.millisecondsSinceEpoch;
    final number = int.tryParse((raw ?? '').toString());
    if (number != null) {
      return number > 0 && number < 10000000000 ? number * 1000 : number;
    }
    return DateTime.tryParse((raw ?? '').toString())
            ?.millisecondsSinceEpoch ??
        0;
  }

  final currentMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
  final ranked = <({int index, double score, int stamp})>[];
  for (var index = 0; index < posts.length; index++) {
    final post = posts[index];
    final user = post['user'] is Map
        ? Map<String, dynamic>.from(post['user'] as Map)
        : <String, dynamic>{};
    final author = normalize(
      post['user_id'] ?? post['author_id'] ?? user['id'] ?? user['uid'] ?? user['h'],
    );
    final rawTopic = post['topic'] ?? post['topic_id'] ?? post['topic_slug'];
    final topic = rawTopic is Map
        ? normalize(rawTopic['slug'] ?? rawTopic['id'] ?? rawTopic['name'])
        : normalize(rawTopic);
    final tags = <String>{};
    for (final field in ['hashtags', 'tags']) {
      final rawTags = post[field];
      if (rawTags is List) {
        for (final rawTag in rawTags) {
          final tag = normalize(rawTag is Map
              ? rawTag['tag'] ?? rawTag['name'] ?? rawTag['text']
              : rawTag);
          if (tag.isNotEmpty) tags.add(tag);
        }
      } else if (rawTags is String && rawTags.isNotEmpty) {
        for (final match in RegExp(r'#([A-Za-z0-9_\u0600-\u06FF]+)')
            .allMatches(rawTags)) {
          final tag = normalize(match.group(1));
          if (tag.isNotEmpty) tags.add(tag);
        }
      }
    }
    final body = normalize(post['text'] ?? post['body'] ?? post['caption']);
    for (final match in RegExp(r'#([A-Za-z0-9_\u0600-\u06FF]+)')
        .allMatches(body)) {
      final tag = normalize(match.group(1));
      if (tag.isNotEmpty) tags.add(tag);
    }

    final authorScore = authorAffinity[author] ?? 0;
    final topicScore = topicAffinity[topic] ?? 0;
    var tagScore = 0.0;
    for (final tag in tags) {
      tagScore += hashtagAffinity[tag] ?? 0;
    }
    final likes = metric(post['likes'] ?? post['like_count']);
    final reposts = metric(post['rts'] ?? post['reposts']);
    final views = metric(post['views'] ?? post['view_count']);
    // Sublinear engagement weighting without release-source logging calls.
    final engagement = math.sqrt(1 + likes) * .55 +
        math.sqrt(1 + reposts) * .85 +
        math.sqrt(1 + views) * .18;
    final stamp = timestampMs(post);
    final ageDays = stamp <= 0
        ? 30.0
        : math.max(0.0, (currentMs - stamp) / 86400000.0).toDouble();
    final recency = 3.0 / (1.0 + ageDays / 4.0);
    final affinity = authorScore * 5.5 + topicScore * 3.2 + tagScore * 2.1;
    ranked.add((
      index: index,
      score: affinity + recency + engagement,
      stamp: stamp,
    ));
  }
  ranked.sort((a, b) {
    final scoreOrder = b.score.compareTo(a.score);
    if (scoreOrder != 0) return scoreOrder;
    final dateOrder = b.stamp.compareTo(a.stamp);
    return dateOrder != 0 ? dateOrder : a.index.compareTo(b.index);
  });
  return ranked.map((entry) => posts[entry.index]).toList(growable: false);
}

/// Feed tiles cap portrait videos at 3:4–4:5 and normalize landscape to 16:9.
double nawaFeedVideoAspectRatio(double sourceAspectRatio) {
  if (!sourceAspectRatio.isFinite || sourceAspectRatio <= 0) return 16 / 9;
  if (sourceAspectRatio < 0.95) {
    return sourceAspectRatio.clamp(0.75, 0.8).toDouble();
  }
  if (sourceAspectRatio <= 1.08) return 1.0;
  return 16 / 9;
}

bool nawaVideoDurationWithinLimit(Duration duration, int maxSeconds) =>
    duration > Duration.zero &&
    maxSeconds > 0 &&
    duration.inMilliseconds <= maxSeconds * Duration.millisecondsPerSecond;

final _cloudVideo = RegExp(r'^(https://res\.cloudinary\.com/[^/]+/video/upload/)(.+)$');

String? cloudinaryPoster(String? url) {
  final m = _cloudVideo.firstMatch(url ?? '');
  if (m == null) return null;
  final path = m[2]!.replaceFirst(RegExp(r'\.\w+(\?.*)?$'), '');
  // First-frame JPEG poster loads independently from the stream.
  return '${m[1]}so_0,f_jpg,q_auto,w_720/$path.jpg';
}

Uri cloudinaryPlayback(Uri uri, {bool mobileData = false}) {
  if (uri.scheme.toLowerCase() != 'https' ||
      uri.host.toLowerCase() != 'res.cloudinary.com') {
    return uri;
  }

  final segments = uri.pathSegments;
  final uploadIndex = segments.indexOf('upload');
  if (uploadIndex < 0) return uri;

  // PHP may already add transformations before the version segment.
  final versionIndex = segments.indexWhere((segment) {
    if (!segment.startsWith('v')) return false;
    return int.tryParse(segment.substring(1)) != null;
  });
  final transformEnd = versionIndex > uploadIndex
      ? versionIndex
      : uploadIndex + 1;
  if (transformEnd >= segments.length) return uri;

  // Keep crop/effect/trim settings, replacing size/quality/format/codec
  // so the native player consistently receives a compatible MP4/H.264 URL.
  final retained = <List<String>>[];
  bool isDeliverySetting(String token) {
    if (token.startsWith('q_') || token.startsWith('f_') || token.startsWith('vc_')) {
      return true;
    }
    return token.startsWith('w_') &&
        int.tryParse(token.substring(2)) != null;
  }
  for (final component in segments.sublist(uploadIndex + 1, transformEnd)) {
    final tokens = component
        .split(',')
        .where((token) => token.isNotEmpty && !isDeliverySetting(token))
        .toList();
    if (tokens.isNotEmpty) retained.add(tokens);
  }

  // Reduce mobile-data dimensions; keep the existing 720px Wi-Fi ceiling.
  final width = mobileData ? 480 : 720;
  final first = retained.isEmpty ? <String>['c_limit'] : retained.removeAt(0);
  if (!first.any((token) => token.toLowerCase().startsWith('c_'))) {
    first.insert(0, 'c_limit');
  }
  first.addAll(['w_' + width.toString(), 'q_auto:eco', 'vc_h264', 'f_mp4']);

  final rebuilt = <String>[
    ...segments.take(uploadIndex + 1),
    first.join(','),
    ...retained.map((tokens) => tokens.join(',')),
    ...segments.skip(transformEnd),
  ];
  return uri.replace(pathSegments: rebuilt);
}

/// Apply provider-native mobile delivery settings without changing non-CDN URLs.
Uri optimizedNawaVideoPlayback(Uri uri, {bool mobileData = false}) {
  if (uri.host.toLowerCase() == 'res.cloudinary.com') {
    return cloudinaryPlayback(uri, mobileData: mobileData);
  }
  final host = uri.host.toLowerCase();
  final isImageKit = host == 'ik.imagekit.io' || host.endsWith('.imagekit.io');
  if (!isImageKit ||
      !RegExp(r'\.(mp4|mov)$', caseSensitive: false).hasMatch(uri.path)) {
    return uri;
  }
  final width = mobileData ? 480 : 720;
  final query = Map<String, String>.from(uri.queryParameters);
  final retained = (query['tr'] ?? '')
      .split(',')
      .where((token) => token.isNotEmpty &&
          !RegExp(r'^(w|q|f|vc)-', caseSensitive: false).hasMatch(token))
      .toList();
  query['tr'] = [...retained, 'w-$width', 'q-50', 'vc-h264', 'f-mp4'].join(',');
  return uri.replace(queryParameters: query);
}

/// ImageKit serves a video poster using the first-frame thumbnail endpoint.
String? imagekitVideoPoster(String? value) {
  final uri = Uri.tryParse(value?.trim() ?? '');
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  final isImageKit = host == 'ik.imagekit.io' || host.endsWith('.imagekit.io');
  if (!isImageKit ||
      !RegExp(r'\.(mp4|mov)$', caseSensitive: false).hasMatch(uri.path)) {
    return null;
  }
  final query = Map<String, String>.from(uri.queryParameters);
  final retained = (query['tr'] ?? '')
      .split(',')
      .where((token) => token.isNotEmpty &&
          !RegExp(r'^(w|q|f|vc|so)-', caseSensitive: false).hasMatch(token))
      .toList();
  query['tr'] = [...retained, 'so-0', 'w-720'].join(',');
  final path = uri.path.endsWith('/')
      ? uri.path.substring(0, uri.path.length - 1)
      : uri.path;
  return uri.replace(
    path: '$path/ik-thumbnail.jpg',
    queryParameters: query,
  ).toString();
}

String? videoPosterSource(Map<String, dynamic> post) {
  for (final key in const [
    'poster', 'poster_url', 'video_poster', 'video_poster_url',
    'poster_path', 'first_frame_url', 'preview_image', 'thumbnail_url',
    'thumbnail_path', 'video_thumbnail', 'thumbnail', 'img', 'cover_image',
  ]) {
    final value = post[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  final images = post['images'];
  if (images is List) {
    for (final value in images) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
  }
  return null;
}

class VideoPosterBox extends StatefulWidget {
  const VideoPosterBox({
    super.key, required this.url, this.posterUrl, required this.child,
  });
  final String? url;
  final String? posterUrl;
  final Widget child;

  @override
  State<VideoPosterBox> createState() => _VideoPosterBoxState();
}

class _VideoPosterBoxState extends State<VideoPosterBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  )..repeat();

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final explicitPoster = widget.posterUrl?.trim();
    final poster = (explicitPoster?.isNotEmpty ?? false)
        ? explicitPoster
        : (cloudinaryPoster(widget.url) ?? imagekitVideoPoster(widget.url));
    final dark = Theme.of(context).brightness == Brightness.dark;
    final posterBase = dark
        ? const Color(0xFF151B22)
        : const Color(0xFFE8EDF2);
    final posterHighlight = dark
        ? const Color(0xFF202A35)
        : const Color(0xFFF3F6F8);
    return ColoredBox(
      color: posterBase,
      child: Stack(fit: StackFit.expand, children: [
        AnimatedBuilder(
          animation: _shimmer,
          builder: (context, _) {
            final offset = (_shimmer.value * 2.6) - 1.3;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-1.5 + offset, -0.15),
                  end: Alignment(1.5 + offset, 0.15),
                  colors: [
                    posterBase,
                    posterHighlight,
                    posterBase,
                  ],
                  stops: const [0.25, 0.5, 0.75],
                ),
              ),
            );
          },
        ),
        if (poster != null && poster.isNotEmpty)
          Image(
            image: ResizeImage(diskCachedImageProvider(poster), width: 1280),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        widget.child,
      ]),
    );
  }
}
