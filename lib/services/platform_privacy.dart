import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin bridge to platform file-protection settings.
///
/// iOS: marks a folder as excluded from iCloud/iTunes backups and sets its file
/// protection class (`strict` = only readable while the device is unlocked).
/// Android: nothing to do here; backups are switched off in the manifest and
/// the extraction rules, and app-private files are encrypted by the OS.
class PlatformPrivacy {
  PlatformPrivacy._();

  static const _channel = MethodChannel('luma/privacy');

  static Future<bool> protectDirectory(
    String path, {
    bool strict = false,
  }) async {
    if (kIsWeb || !Platform.isIOS) return false;
    try {
      final done = await _channel.invokeMethod<bool>('protectDirectory', {
        'path': path,
        'strict': strict,
      });
      return done ?? false;
    } catch (error) {
      debugPrint('Klasör koruması uygulanamadı: $error');
      return false;
    }
  }
}
