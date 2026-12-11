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

**د تطبیق قاعده:** لومړی ناتمام مورد 7 دی. تر هغه وروسته 8، 9، 11 او 12 په همدې ترتیب بشپړېږي. د هر بشپړ شوي مورد تر commit/push وروسته به دا فایل تازه شي. د FCM، ۶۰ ثانیو ویډیو/Reels او Force App Update موجوده لاره باید وساتل شي.
