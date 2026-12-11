import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghan_rasanay_app/app_utils.dart';

void main() {
  tearDown(() {
    AppLanguage.set('ps');
    AppCalendar.set('gregorian');
    AppLanguage.selectedBeforeLogin = false;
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

  test('all three calendar systems return dates', () {
    final date = DateTime.utc(2026, 3, 21);
    AppLanguage.set('en');
    for (final calendar in ['gregorian', 'shamsi', 'qamari']) {
      final value = formatCalendarDate(date, calendar: calendar);
      expect(value, isNotEmpty);
      expect(value, isNot(contains('معلومات نه دي ورکړل شوي')));
    }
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
      '۵۰۰ افغانۍ / میاشت',
      'د حساب د حذف نوې غوښتنه نشته.',
      'سپانسر شوی',
      'سپانسر کول',
      'افغانستان',
    ];

    for (final language in ['ps', 'fa', 'en']) {
      AppLanguage.set(language);
      for (final key in keys) {
        expect(tr(key).trim(), isNotEmpty, reason: '$language translation missing: $key');
      }
    }
    AppLanguage.set('en');
    expect(tr('سپانسر شوی'), 'Ad');
    expect(tr('۵۰۰ افغانۍ / میاشت'), 'AFN 500 / month');
  });

  test('number digits respect the selected UI language', () {
    AppLanguage.set('ps');
    expect(localizeDigits('4000'), '۴۰۰۰');
    AppLanguage.set('fa');
    expect(localizeDigits('280'), '۲۸۰');
    AppLanguage.set('en');
    expect(localizeDigits('4000'), '4000');
  });
}
