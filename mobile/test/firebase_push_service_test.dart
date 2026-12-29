import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:afghan_rasanay_app/firebase_push_service.dart';

void main() {
  test('FCM remains disabled without an Android native runtime', () async {
    if (Platform.isAndroid) return;
    await FirebasePushService.initialize();
    expect(FirebasePushService.isReady, isFalse);
  });
}
