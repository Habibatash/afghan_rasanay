import 'dart:io';

import 'package:flutter/services.dart';

/// Saves downloaded media into Android's public MediaStore collections.
class GalleryMediaSaver {
  GalleryMediaSaver._();

  static const MethodChannel _channel =
      MethodChannel('afghan_rasanay/gallery_media');

  static Future<String> saveFile(
    File file, {
    required String displayName,
    required String mimeType,
  }) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('مستقیم Gallery خوندي کول یوازې په Android کې فعال دي.');
    }
    if (!await file.exists()) {
      throw FileSystemException('د خوندي کولو فایل ونه موندل شو.', file.path);
    }
    final savedUri = await _channel.invokeMethod<String>('saveMedia', {
      'path': file.path,
      'displayName': displayName,
      'mimeType': mimeType,
    });
    if (savedUri == null || savedUri.isEmpty) {
      throw StateError('فایل ګالري ته ونه لېږدول شو.');
    }
    return savedUri;
  }
}
