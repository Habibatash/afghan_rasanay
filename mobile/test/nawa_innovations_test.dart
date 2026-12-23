import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:afghan_rasanay_app/nawa_innovations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NawaTopicFeedFilter', () {
    test('topic labels are consistent across Pashto, Dari and English', () {
      final all = NawaTopicFeedFilter.topics.firstWhere((topic) => topic.id == 'all');
      final education = NawaTopicFeedFilter.topics.firstWhere((topic) => topic.id == 'edu');
      expect(all.labelFor('ps'), 'ټول');
      expect(all.labelFor('fa'), 'همه');
      expect(all.labelFor('en'), 'All');
      expect(education.labelFor('ps'), 'زده‌کړه');
      expect(education.labelFor('fa'), 'آموزش');
      expect(education.labelFor('en'), 'Education');
    });
  });

  group('NawaReleaseUpdater version comparison', () {
    test('compares run-number release versions numerically', () {
      expect(NawaReleaseUpdater.isVersionNewer('v1.0.178', '1.0.177'), isTrue);
      expect(NawaReleaseUpdater.isVersionNewer('v1.0.10', '1.0.9'), isTrue);
      expect(NawaReleaseUpdater.isVersionNewer('v1.0.9', '1.0.10'), isFalse);
      expect(NawaReleaseUpdater.isVersionNewer('v1.0.177', '1.0.178'), isFalse);
      expect(NawaReleaseUpdater.isVersionNewer('v1.0.178', '1.0.178'), isFalse);
    });

    test('accepts app build metadata and rejects malformed versions', () {
      expect(NawaReleaseUpdater.isVersionNewer('v1.0.10', '1.0.9+42'), isTrue);
      expect(NawaReleaseUpdater.isVersionNewer('latest', '1.0.9'), isFalse);
      expect(NawaReleaseUpdater.isVersionNewer('v1.0', '1.0.9'), isFalse);
    });
  });

  group('NawaPoetryNormalizer', () {
    test('normalizes Pashto, Dari, and Arabic letter variants', () {
      expect(
        NawaPoetryNormalizer.normalize('ي ے ې ۍ ئ ك آ أ إ ة ۀ'),
        'ی ی ی ی ی ک ا ا ا ه ه',
      );
    });

    test('removes Arabic diacritics and edge punctuation/whitespace', () {
      expect(NawaPoetryNormalizer.normalize('  ،كِتابٌ؟...  '), 'کتاب');
    });

    test('finds the first and last letter after normalization', () {
      expect(NawaPoetryNormalizer.firstLetter('… ئېمان؟'), 'ی');
      expect(NawaPoetryNormalizer.lastLetter('کِتاب!!!'), 'ب');
    });
  });

  group('NawaOfflineQueue', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('deduplicates actions and removes completed action ids', () async {
      const action = <String, dynamic>{
        'client_action_id': 'nawa_test_action_0001',
        'type': 'like',
        'target_id': '42',
        'desired_liked': true,
      };
      await NawaOfflineQueue.enqueue(action);
      await NawaOfflineQueue.enqueue(action);

      expect(await NawaOfflineQueue.pendingCount(), 1);
      expect((await NawaOfflineQueue.read()).single['desired_liked'], isTrue);

      await NawaOfflineQueue.removeProcessed(['nawa_test_action_0001']);
      expect(await NawaOfflineQueue.pendingCount(), 0);
    });
  });
}
