import 'package:flutter_test/flutter_test.dart';
import 'package:afghan_rasanay_app/deep_link_parser.dart';

void main() {
  group('Nawa incoming link parsing', () {
    test('parses share.php post links', () {
      final result = parseNawaIncomingDestination(
        'https://nawaaf.com/share.php?type=post&id=59',
      );
      expect(result?.kind, NawaIncomingLinkKind.post);
      expect(result?.value, '59');
    });

    test('parses share.php profile links and removes @ prefix', () {
      final result = parseNawaIncomingDestination(
        'https://www.nawaaf.com/share.php?type=profile&handle=%40username',
      );
      expect(result?.kind, NawaIncomingLinkKind.profile);
      expect(result?.value, 'username');
    });

    test('parses post fragment links', () {
      final result = parseNawaIncomingDestination(
        'https://nawaaf.com/#post-59',
      );
      expect(result?.kind, NawaIncomingLinkKind.post);
      expect(result?.value, '59');
    });

    test('parses post query links', () {
      final result = parseNawaIncomingDestination(
        'https://nawaaf.com/?post=59',
      );
      expect(result?.kind, NawaIncomingLinkKind.post);
      expect(result?.value, '59');
    });

    test('parses username status path links', () {
      final result = parseNawaIncomingDestination(
        'https://nawaaf.com/username/status/59',
      );
      expect(result?.kind, NawaIncomingLinkKind.post);
      expect(result?.value, '59');
    });

    test('keeps the legacy Kesug host working', () {
      final result = parseNawaIncomingDestination(
        'https://afghanrasanay.kesug.com/share.php?type=post&id=71',
      );
      expect(result?.kind, NawaIncomingLinkKind.post);
      expect(result?.value, '71');
    });

    test('keeps existing custom-scheme profile and post links', () {
      expect(
        parseNawaIncomingDestination('nawa://post/89')?.value,
        '89',
      );
      final profile = parseNawaIncomingDestination('nawa://profile/@alice');
      expect(profile?.kind, NawaIncomingLinkKind.profile);
      expect(profile?.value, 'alice');
    });

    test('rejects links from unrelated hosts and unknown destinations', () {
      expect(
        parseNawaIncomingDestination('https://example.com/share.php?type=post&id=59'),
        isNull,
      );
      expect(parseNawaIncomingDestination('https://nawaaf.com/'), isNull);
      expect(parseNawaIncomingDestination('not a uri'), isNull);
    });
  });
}
