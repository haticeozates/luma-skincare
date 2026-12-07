import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image_picker/image_picker.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/services/progress_photo_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePicker implements ImagePicker {
  _FakePicker(this.file);
  final File file;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile(file.path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('encrypted persistence end to end', () {
    late Directory root;
    late Directory secure;
    late Directory legacy;
    late MemoryBoxKeyStore keys;

    setUp(() {
      root = Directory.systemTemp.createTempSync('luma_persist_test');
      secure = Directory('${root.path}/secure')..createSync();
      legacy = Directory('${root.path}/legacy')..createSync();
      keys = MemoryBoxKeyStore();
    });

    tearDown(() async {
      await Hive.close();
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    Future<void> openStorage() => LumaStorage.open(
      secureDir: secure.path,
      legacyDir: legacy.path,
      keyStore: keys,
    );

    test('records survive a restart, are not readable on disk, and reset clears them',
        () async {
      SharedPreferences.setMockInitialValues({});
      await openStorage();
      final first = LumaController();
      first.addManualProduct(
        name: 'GizliUrunAdi-42',
        brand: 'Test',
        category: ProductCategory.serum,
        usage: RoutineTime.night,
        active: 'niacinamide',
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await Hive.close();

      final onDisk = secure
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => String.fromCharCodes(f.readAsBytesSync()))
          .join();
      expect(onDisk, isNot(contains('GizliUrunAdi-42')));

      await openStorage();
      final second = LumaController();
      await second.hydrate();
      expect(second.products.map((p) => p.name), contains('GizliUrunAdi-42'));

      second.resetLocalData();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await Hive.close();

      await openStorage();
      final third = LumaController();
      await third.hydrate();
      expect(third.products, isEmpty);
    });

    test('a plaintext box from the previous version is encrypted without losing the closet',
        () async {
      SharedPreferences.setMockInitialValues({});
      // Build old-style plaintext data with the real controller JSON format.
      Hive.init(legacy.path);
      final plain = await Hive.openBox('luma_box');
      final source = LumaController();
      source.addManualProduct(
        name: 'EskiKutuUrun-7',
        brand: 'Test',
        category: ProductCategory.serum,
        usage: RoutineTime.night,
        active: 'niacinamide',
      );
      final exported = jsonDecode(source.exportLocalDataJson());
      await plain.put('luma_flutter_state_v1', jsonEncode(exported['data']));
      await plain.close();
      await Hive.close();

      final status = await LumaStorage.open(
        secureDir: secure.path,
        legacyDir: legacy.path,
        keyStore: keys,
      );
      expect(status, StorageStatus.migrated);
      final restored = LumaController();
      await restored.hydrate();
      expect(restored.products.map((p) => p.name), contains('EskiKutuUrun-7'));
      expect(File('${legacy.path}/luma_box.hive').existsSync(), isFalse);
    });
  });

  group('photos and temporary files', () {
    late Directory docs;
    late Directory tmp;
    final protectedPaths = <String>[];

    setUp(() {
      docs = Directory.systemTemp.createTempSync('luma_docs_');
      tmp = Directory.systemTemp.createTempSync('luma_tmp_');
      protectedPaths.clear();
    });

    tearDown(() {
      if (docs.existsSync()) docs.deleteSync(recursive: true);
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    ProgressPhotoService serviceFor(File picked) => ProgressPhotoService(
      picker: _FakePicker(picked),
      documentsDirectory: () async => docs,
      temporaryDirectory: () async => tmp,
      protectDirectory: (path) async => protectedPaths.add(path),
    );

    test('the picker temp copy is removed after the photo is stored and the folder is protected',
        () async {
      final picked = File('${tmp.path}/picked.jpg')..writeAsBytesSync([9, 9]);
      final stored = await serviceFor(picked).pickAndStore(ImageSource.gallery);
      expect(stored, isNotNull);
      expect(File(stored!).existsSync(), isTrue);
      expect(picked.existsSync(), isFalse);
      expect(protectedPaths.single, endsWith(ProgressPhotoService.folderName));
    });

    test('a picked file outside the temp folder (gallery original) is never deleted',
        () async {
      final gallery = File('${docs.path}/Gallery/IMG_9.jpg')
        ..createSync(recursive: true)
        ..writeAsBytesSync([1]);
      final stored = await serviceFor(gallery).pickAndStore(ImageSource.gallery);
      expect(stored, isNotNull);
      expect(gallery.existsSync(), isTrue);
    });
  });

  group('backup and restore', () {
    test('export/import keeps demo markers, own data and unselected answers', () async {
      SharedPreferences.setMockInitialValues({});
      final source = LumaController();
      source.addManualProduct(
        name: 'Kendi Urunum',
        brand: 'Test',
        category: ProductCategory.serum,
        usage: RoutineTime.night,
        active: 'niacinamide',
      );
      source.loadDemoData();
      final exported = source.exportLocalDataJson();

      final target = LumaController();
      final result = await target.importLocalDataJson(exported);
      expect(result.isSuccess, isTrue);
      expect(target.products.length, source.products.length);
      expect(target.hasDemoData, isTrue);
      expect(target.profile.skinTypeChosen, isFalse);
      expect(target.checkIn.moodChosen, isFalse);

      // Removing the demo rows after a restore still keeps the user's own product.
      target.removeDemoData();
      expect(target.products.map((p) => p.name), ['Kendi Urunum']);
    });

    test('an old backup without the new flags counts onboarded answers as chosen', () {
      final old = {
        'name': 'x',
        'skinType': 'kuru',
        'goals': <String>[],
        'sensitivityLevel': 'high',
        'tracksCycle': false,
        'onboardingCompleted': true,
      };
      final profile = UserProfile.fromJson(old);
      expect(profile.skinTypeChosen, isTrue);
      expect(profile.sensitivityChosen, isTrue);

      final fresh = UserProfile.fromJson({...old, 'onboardingCompleted': false});
      expect(fresh.skinTypeChosen, isFalse);
    });
  });

  group('nothing is assumed before the user chooses', () {
    test('fresh state has no selected profile or check-in answers', () {
      SharedPreferences.setMockInitialValues({});
      final c = LumaController();
      expect(c.profile.skinTypeChosen, isFalse);
      expect(c.profile.sensitivityChosen, isFalse);
      expect(c.profile.goals, isEmpty);
      expect(c.checkIn.skinTypeChosen, isFalse);
      expect(c.checkIn.skinFeelingChosen, isFalse);
      expect(c.checkIn.moodChosen, isFalse);
      expect(c.checkIn.periodFlowChosen, isFalse);
      expect(c.checkIn.hasInput, isFalse);
      c.setMood(MoodFeeling.stresli);
      expect(c.checkIn.moodChosen, isTrue);
      expect(c.checkIn.hasInput, isTrue);
    });

    test('with no data the coach and weekly focus make no analysis or risk claim', () {
      SharedPreferences.setMockInitialValues({});
      final c = LumaController();
      final brief = c.dailyCoachBrief;
      expect(brief.badgeLabel, 'Veri yok');
      expect(brief.title, isNot(contains('bariyer')));
      expect(c.weeklyFocusPlan.title, contains('veri yok'));
      expect(c.weeklyInsight.hasData, isFalse);
      expect(c.weeklyInsight.summary, contains('Henüz yorum için veri yok'));
    });

    test('a default mood or skin feeling never triggers the careful-day rule', () {
      SharedPreferences.setMockInitialValues({});
      final c = LumaController();
      // Unchosen "kızarık" default must not count; a chosen one must.
      c.checkIn = c.checkIn.copyWith(skinFeeling: SkinFeeling.kizarik);
      c.addManualProduct(
        name: 'Basit',
        brand: 'T',
        category: ProductCategory.cleanser,
        usage: RoutineTime.morning,
        active: 'glycerin',
      );
      expect(c.dailyCoachBrief.title, isNot('Bugün bariyer modu'));
      c.setSkinFeeling(SkinFeeling.kizarik);
      expect(c.dailyCoachBrief.title, 'Bugün bariyer modu');
      expect(c.dailyCoachBrief.primaryAction, contains('olabilir'));
      expect(c.dailyCoachBrief.primaryAction, isNot(contains('sinyal veriyor')));
    });

    testWidgets('onboarding can be finished without selecting anything', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late WidgetRef captured;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                captured = ref;
                return const OnboardingPage();
              },
            ),
          ),
        ),
      );
      expect(
        tester
            .widgetList<ChoiceChip>(find.byType(ChoiceChip))
            .where((c) => c.selected),
        isEmpty,
      );
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Devam'));
        await tester.pumpAndSettle();
      }
      expect(
        tester
            .widgetList<ChoiceChip>(find.byType(ChoiceChip))
            .where((c) => c.selected),
        isEmpty,
      );
      await tester.tap(find.text('Luma’ya başla'));
      await tester.pump();
      final controller = captured.read(lumaControllerProvider);
      expect(controller.profile.onboardingCompleted, isTrue);
      expect(controller.profile.skinTypeChosen, isFalse);
      expect(controller.profile.sensitivityChosen, isFalse);
      expect(controller.profile.goals, isEmpty);
    });

    testWidgets('Today check-in shows no pre-selected chips', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: TodayPage())),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -1500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester
            .widgetList<ChoiceChip>(find.byType(ChoiceChip))
            .where((c) => c.selected),
        isEmpty,
      );
    });
  });

  test('seed profile keeps goals empty', () {
    expect(initialUserProfile.goals, isEmpty);
  });
}
