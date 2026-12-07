import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:path_provider/path_provider.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/services/platform_privacy.dart';
import 'package:luma_flutter/ui/ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final documents = await getApplicationDocumentsDirectory();
  final secureDirectory = Directory('${documents.path}/luma_secure');
  if (!secureDirectory.existsSync()) await secureDirectory.create();
  await PlatformPrivacy.protectDirectory(secureDirectory.path);
  await LumaStorage.open(
    secureDir: secureDirectory.path,
    legacyDir: documents.path,
    keyStore: SecureBoxKeyStore(),
  );
  final photoDirectory = Directory('${documents.path}/luma_progress');
  if (photoDirectory.existsSync()) {
    await PlatformPrivacy.protectDirectory(photoDirectory.path, strict: true);
  }
  // The on-device model is off in the portfolio edition. Initializing the plugin would
  // also pull in its downloader, which asks for notification permission at start-up.
  if (AppEdition.onDeviceModelEnabled) {
    try {
      await FlutterGemma.initialize();
    } catch (error) {
      debugPrint(
        'FlutterGemma başlatılamadı, yerel kural motoru kullanılacak: $error',
      );
    }
  }
  runApp(const ProviderScope(child: LumaApp()));
}
