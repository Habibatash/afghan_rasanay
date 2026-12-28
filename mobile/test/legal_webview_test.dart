import 'package:afghan_rasanay_app/legal_webview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Nawa legal page routes', () {
    test('seven resources use the first-party Nawa host', () {
      expect(nawaLegalPagePaths, hasLength(7));
      for (final path in nawaLegalPagePaths) {
        final uri = nawaLegalPageUri(path);
        expect(uri.scheme, 'https');
        expect(uri.host, 'nawaaf.com');
        expect(uri.path, '/$path');
        expect(uri.queryParameters['lang'], 'ps');
      }
    });

    test('Dari and Persian locale values normalize to fa', () {
      expect(nawaLegalPageUri('terms.html', language: 'prs')
          .queryParameters['lang'], 'fa');
      expect(nawaLegalPageUri('terms.html', language: 'fa-IR')
          .queryParameters['lang'], 'fa');
    });

    test('English, Arabic and Urdu locales are preserved', () {
      for (final locale in <String>['en', 'ar', 'ur']) {
        expect(nawaLegalPageUri('help.html', language: locale)
            .queryParameters['lang'], locale);
      }
    });

    test('unknown paths are rejected', () {
      expect(() => nawaLegalPageUri('../index.html'), throwsArgumentError);
    });
  });
}
