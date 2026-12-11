# PART 2 — د کار پرمختګ (PR branch: `fix/focused-mobile-items`)

> د چک‌لېست بنسټ د همدې PR branch په موجود کوډ دی؛ د `main` بدلونونه دلته د بشپړ شوي کار په توګه نه شمېرل کېږي. هر مورد یوازې هغه وخت `[x]` کېږي چې ټولې غوښتل شوې برخې یې بشپړې او وازمویل شي.

## 7. Languages & Action Feedback
- [x] `ps`, `fa`, `en` selectable دي؛ ژبه RTL/LTR بدلوي او د Settings له Save څخه سرور ته ذخیره کېږي؛ د UI د ثابتو متنونو پاتې ژباړې بشپړې شوې؛ د ټولو غوښتل شویو action-feedback کلیدونو لپاره د `fa` او `en` unit test شته.
- تایید: د `app_utils.dart` translation maps، `showAppSnackBar` helper او `app_utils_test.dart` کې د ژبو/عملونو ازموینې.

## 8. @username & Badges
- [x] د Drawer، PostCard او ProfilePage @username د نوم لاندې RTL-safe aligned دی؛ VerifiedName.fromUser د blue/gold/gray، staff/org mini-logo او ویاند نښې په کارن‌نومونو کې ښيي؛ Compose، Edit، Quote او PHP API د ۲۸۰/۴۰۰۰ حد کاروي.
- تایید: Compose/Edit/Quote د ګډ `verifiedPostLimit` تابع کاروي؛ API د `postLimit()` له لارې حد په سرور کې بیا تطبیقوي. FCM، ۶۰ ثانیې ویډیو او Force Update په API کې ساتل شوي دي.

## 9. ComposePage & Boost
- [ ] SafeArea، یو AppBar publish pill، رښتینې Image.memory thumbnails د × سره، author header او 280/4000 counter؛ Boost یوازې د ⋮ menu کې.
- موجود: SafeArea، AppBar publish pill، author header، Image.memory thumbnails او د 280/4000 حد شته. په PostCard کې اضافي Boost ActionChip هم شته؛ باید لرې شي.

## 10. Multi-Account
- [x] د هر حساب جلا cookie directory، خوندي saved-account list، او د «بل حساب ورزیات کړئ» له لارې AuthPage ته انتقال، بې له دې چې موجوده session له منځه ولاړ شي.
- تایید شوی: `RasanayApi.create(accountKey: ...)` جلا cookie folder جوړوي؛ SavedAccountStore خوندي لیست ساتي؛ AccountSwitcherSheet د AuthPage callback فعالوي او AppShell یوازې د بریالي authentication وروسته حساب ثبتوي.

## 11. Smooth Feed & Badges
- [ ] Feed cacheExtent/RepaintBoundary؛ د refresh پر مهال د موجودو پوسټونو ساتل او top-only indicator؛ د مثبت newCount banner؛ badge پاکول د پرانیستلو پر مهال؛ unread/read بصري توپیر.
- موجود: cacheExtent او RepaintBoundary شته، newCount مثبت حالت ښيي او د Refresh پر مهال صفر کېږي. اوسنی refresh items پاکوي او full-page spinner ښيي؛ non-destructive top-only refresh باید اصلاح شي.

## 12. X-Style Settings, Account & Profile
- [ ] پنځه واضح Settings sections، ژبه/Theme/درې تقویمونه او live preview؛ Account info د username/email verification/DOB/country/password/export/delete سره؛ Profile cover/overlap avatar/joined/about او edit overlays/DOB.
- موجود: درې تقویمونه او د هغوی د نېټې conversion، AccountSettingsPage، Profile cover/avatar او AboutAccountPage ځینې برخې شته؛ د ۵ برخو جوړښت، د حساب معلوماتو بشپړ actions او د پروفایل ټول visual details لا وروستی audit غواړي.

---

**د تطبیق قاعده:** لومړی ناتمام مورد 7 دی. تر هغه وروسته 8، 9، 11 او 12 په همدې ترتیب بشپړېږي. د هر بشپړ شوي مورد تر commit/push وروسته به دا فایل تازه شي. د FCM، ۶۰ ثانیو ویډیو/Reels او Force App Update موجوده لاره باید وساتل شي.
