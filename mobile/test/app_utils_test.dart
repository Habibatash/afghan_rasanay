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

  test('number digits respect the selected UI language', () {
    AppLanguage.set('ps');
    expect(localizeDigits('4000'), '۴۰۰۰');
    AppLanguage.set('fa');
    expect(localizeDigits('280'), '۲۸۰');
    AppLanguage.set('en');
    expect(localizeDigits('4000'), '4000');
  });
}
