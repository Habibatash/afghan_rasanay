import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:afghan_rasanay_app/api_client.dart';
import 'package:afghan_rasanay_app/main.dart';

void main() {
  test('API response helpers safely handle JSON values', () {
    expect(RasanayApi.map(null), isEmpty);
    expect(RasanayApi.map({'name': 'افغان رسنۍ'})['name'], 'افغان رسنۍ');
    expect(RasanayApi.list(null), isEmpty);
    expect(RasanayApi.list([1, 2, 3]), hasLength(3));
    expect(RasanayApi.integer('42'), 42);
    expect(RasanayApi.boolean('1'), isTrue);
  });

  test('shared PHP hosting JSON text and raw CSRF tokens are decoded', () {
    const token = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    expect(RasanayApi.decodeResponse('{"token":"$token"}'), {'token': token});
    expect(RasanayApi.decodeResponse(jsonEncode(jsonEncode({'token': token}))), {'token': token});
    expect(RasanayApi.decodeResponse(token), {'token': token});
    expect(RasanayApi.decodeResponse('{"error":"ناسم پټنوم"}'),
        {'error': 'ناسم پټنوم'});
    expect(RasanayApi.decodeResponse('not-json'), 'not-json');
    expect(RasanayApi.decodeResponse(null), isNull);
  });

  test('login and session responses extract the existing PHP user shape', () {
    final user = {
      'id': '42',
      'h': 'habibatash',
      'n': 'حبیب',
      'v': 1,
      'avatar': null,
    };
    expect(extractUser(user)?['id'], '42');
    expect(extractUser({'user': user})?['h'], 'habibatash');
    expect(extractUser({'data': {'profile': user}})?['n'], 'حبیب');
    expect(extractUser(null), isNull);
    expect(extractUser({'error': 'ناسم پټنوم'}), isNull);
  });

  test('verified users get 4000 characters and standard users get 280', () {
    expect(postLimitFor({'verified_tier': 'none'}), 280);
    expect(postLimitFor({'verified_tier': 'blue'}), 4000);
    expect(postLimitFor({'verified_tier': 'gold'}), 4000);
    expect(postLimitFor({'verified_tier': 'gray'}), 4000);
    expect(postLimitFor({'role': 'admin'}), 4000);
    expect(postLimitFor({'h': 'afghan_rasanay'}), 4000);
  });

  test('account cookie scope is isolated in the required per-handle folder', () {
    expect(accountCookieScope({'id': '4', 'h': 'Habib.Atash'}), 'account_habib.atash');
    expect(accountCookieScope({'id': '5', 'h': '@Test User'}), 'account_test_user');
    expect(accountCookieScope({'id': '6'}), 'account_6');
    expect(sessionCookieFolderName('account_habib.atash'), 'rasanay-session-cookies-habib.atash');
    expect(sessionCookieFolderName('default'), 'rasanay-session-cookies');
  });

  test('Pashto, Dari and English UI phrases are selectable', () {
    expect(localizeUiText('امستنې', language: 'ps'), 'امستنې');
    expect(localizeUiText('امستنې', language: 'fa'), 'تنظیمات');
    expect(localizeUiText('امستنې', language: 'en'), 'Settings');
    expect(localizeUiText('بل حساب ورزیات کړئ', language: 'en'), 'Add another account');
  });
}
