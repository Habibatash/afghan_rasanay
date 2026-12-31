import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:afghan_rasanay_app/api_client.dart';
import 'package:afghan_rasanay_app/main.dart';

void main() {
  test('Cloudinary media is optimized with bounded widths while other hosts stay unchanged', () {
    expect(
      optimizeNawaCloudinaryUrl('https://res.cloudinary.com/demo/image/upload/sample.jpg'),
      'https://res.cloudinary.com/demo/image/upload/c_limit,w_1080,q_auto:eco,f_auto/sample.jpg',
    );
    expect(
      optimizeNawaCloudinaryUrl(
        'https://res.cloudinary.com/demo/image/upload/w_2048,q_auto/sample.jpg',
        maxWidth: 200,
      ),
      'https://res.cloudinary.com/demo/image/upload/w_200,q_auto,f_auto/sample.jpg',
    );
    expect(
      optimizeNawaCloudinaryUrl(
        'https://res.cloudinary.com/demo/video/upload/sample.mp4',
        maxWidth: 1080,
      ),
      'https://res.cloudinary.com/demo/video/upload/c_limit,w_720,q_auto:eco,f_auto/sample.mp4',
    );
    const external = 'https://images.example.test/photo.jpg';
    expect(optimizeNawaCloudinaryUrl(external, maxWidth: 200), external);
  });

  test('default API base URL uses the Nawa domain', () {
    expect(apiBaseUrl, 'https://nawaaf.com/api.php');
  });

  test('forced update fallback opens the direct Nawa APK asset', () {
    expect(
      RasanayApi.forcedUpdateFallbackUrl,
      'https://nawaaf.com/apk',
    );
  });

  test('Android API identity is attached consistently to Dio requests', () {
    expect(
      RasanayApi.appClientHeaders('227'),
      {
        'X-Nawa-Client': 'android',
        'X-Nawa-App-Version': '227',
      },
    );
  });

  test('426 and APP_UPDATE_REQUIRED responses resolve to a forced-update wall', () {
    final fromHttpStatus = RasanayApi.forcedUpdatePayload(426, {
      'error': 'نوی اپ اړین دی',
      'code': 'APP_UPDATE_REQUIRED',
      'apk_download_url': '',
    });
    expect(fromHttpStatus?['code'], 'APP_UPDATE_REQUIRED');
    expect(
      fromHttpStatus?['apk_download_url'],
      RasanayApi.forcedUpdateFallbackUrl,
    );

    final fromErrorCode = RasanayApi.forcedUpdatePayload(403, {
      'error': 'نوی اپ اړین دی',
      'code': 'APP_UPDATE_REQUIRED',
      'apk_download_url': 'https://example.test/nawa.apk',
    });
    expect(fromErrorCode?['apk_download_url'], 'https://example.test/nawa.apk');
    expect(RasanayApi.forcedUpdatePayload(200, {'ok': true}), isNull);
  });

  test('HTTP 429 and Cloudflare HTML map to a short Pashto message', () {
    expect(nawaIsRateLimitedResponse(statusCode: 429), isTrue);
    const cloudflare = '<html><body>You are being rate-limited</body></html>';
    expect(nawaIsRateLimitedResponse(statusCode: 403, body: cloudflare), isTrue);
    expect(nawaIsRateLimitedResponse(body: 'normal API response'), isFalse);
    expect(nawaIsRateLimitedResponse(body: 'HTTP 429 Too Many Requests'), isTrue);
    expect(nawaRateLimitedMessage, 'غوښتنې ډېرې شوې، مهرباني وکړئ څو ثانیې وروسته بیا هڅه وکړئ.');
    expect(
      nawaIsRateLimitedResponse(
        statusCode: 403,
        body: '<html><body>You are being rate-limited</body></html>',
      ),
      isTrue,
    );
    expect(
      nawaIsRateLimitedResponse(
        statusCode: 503,
        body: '<html><body>Service temporarily unavailable</body></html>',
      ),
      isFalse,
    );
  });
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
}
