import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/data/verified_catalog.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/progress_photo_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Privacy and honesty regressions for the portfolio edition.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('no external AI / embedded secrets', () {
    final libFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();

    test('OpenAI client and config are gone', () {
      expect(File('lib/services/openai_service.dart').existsSync(), isFalse);
      expect(File('lib/config/openai_config.dart').existsSync(), isFalse);
      expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('openai')));
    });

    test('on-device model plugin starts only when the edition enables it', () {
      final main = File('lib/main.dart').readAsStringSync();
      final guard = main.indexOf('if (AppEdition.onDeviceModelEnabled)');
      final init = main.indexOf('FlutterGemma.initialize()');
      expect(guard, greaterThanOrEqualTo(0));
      expect(init, greaterThan(guard),
          reason: 'its downloader asks for notification permission at start-up');
    });

    test('no source file references OpenAI endpoints, keys or tokens', () {
      final forbidden = <Pattern>[
        'api.openai.com',
        'OpenAiAdvisorService',
        'OPENAI_API_KEY',
        'LUMA_OPENAI',
        RegExp(r'\bsk-[A-Za-z0-9]{20,}'),
        RegExp(r'\bhf_[A-Za-z0-9]{20,}'),
        'HUGGINGFACE_TOKEN',
      ];
      for (final file in libFiles) {
        final text = file.readAsStringSync();
        for (final pattern in forbidden) {
          expect(
            text.contains(pattern),
            isFalse,
            reason: '${file.path} contains forbidden pattern $pattern',
          );
        }
      }
    });
  });

  group('cycle tracking is opt-in', () {
    test('defaults are off everywhere', () {
      expect(initialUserProfile.tracksCycle, isFalse);
      expect(UserProfile.fromJson(const {}).tracksCycle, isFalse);
    });

    test('seed data carries no sample cycle date or sample health notes', () {
      expect(initialPeriodProfile.lastStartDate, isEmpty);
      final checkIn = initialCheckIn();
      expect(checkIn.note, isEmpty);
      expect(checkIn.concerns, isEmpty);
      expect(checkIn.waterGlasses, 0);
      expect(checkIn.sleepHours, 0);
      expect(checkIn.skinScore, 0, reason: 'no default 3/5 score');
      final empty = DailyCheckIn.fromJson(const {});
      expect([empty.skinScore, empty.waterGlasses, empty.sleepHours], [0, 0, 0]);
    });

    test('with tracking off the cycle cannot influence plans or flow', () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      controller.periodProfile = PeriodProfile(
        lastStartDate: todayKey(),
        cycleLength: 28,
      );
      expect(controller.cycleTrackingEnabled, isFalse);
      expect(controller.cycleStatus.phase, isNot(CyclePhase.period));
      expect(controller.cycleStatus.skinNote, isEmpty);

      controller.setPeriodFlow(PeriodFlow.heavy);
      controller.setLastPeriodToday();
      expect(controller.checkIn.periodFlow, PeriodFlow.none);
    });

    test('turning tracking off clears a recorded period flow', () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      controller.updateProfile(initialUserProfile.copyWith(tracksCycle: true));
      controller.setPeriodFlow(PeriodFlow.medium);
      expect(controller.checkIn.periodFlow, PeriodFlow.medium);

      controller.updateProfile(initialUserProfile.copyWith(tracksCycle: false));
      expect(controller.checkIn.periodFlow, PeriodFlow.none);
    });

    test('with tracking on but no date entered it says "Veri yok"', () {
      final status = buildCycleStatus(
        const PeriodProfile(lastStartDate: '', cycleLength: 28),
      );
      expect(status.phaseLabel, 'Veri yok');
    });
  });

  group('progress photo files', () {
    late Directory root;
    late ProgressPhotoService service;

    setUp(() {
      root = Directory.systemTemp.createTempSync('luma_photo_test_');
      service = ProgressPhotoService(documentsDirectory: () async => root);
    });

    tearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    File storedPhoto(String name) {
      final dir = Directory('${root.path}/${ProgressPhotoService.folderName}')
        ..createSync(recursive: true);
      return File('${dir.path}/$name')..writeAsBytesSync([1, 2, 3]);
    }

    test('deletes only app-stored copies, never files outside the folder',
        () async {
      final stored = storedPhoto('progress-1.jpg');
      final gallery = File('${root.path}/Gallery/IMG_0001.jpg')
        ..createSync(recursive: true);

      expect(await service.deleteStoredPhoto(gallery.path), isFalse);
      expect(gallery.existsSync(), isTrue);

      final sneaky =
          '${root.path}/${ProgressPhotoService.folderName}/../Gallery/IMG_0001.jpg';
      expect(await service.deleteStoredPhoto(sneaky), isFalse);
      expect(gallery.existsSync(), isTrue);

      expect(await service.deleteStoredPhoto(stored.path), isTrue);
      expect(stored.existsSync(), isFalse);
      expect(await service.deleteStoredPhoto(''), isFalse);
    });

    test('removing a progress entry deletes its stored file', () async {
      SharedPreferences.setMockInitialValues({});
      final photo = storedPhoto('progress-2.jpg');
      final controller = LumaController(progressPhotoService: service);
      controller.progressEntries = [
        SkinProgressEntry(
          id: 'e1',
          date: todayKey(),
          imagePath: photo.path,
          skinScore: 3,
          concerns: const [],
          note: '',
          cyclePhase: CyclePhase.follicular,
        ),
      ];

      controller.removeProgressEntry('e1');
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(controller.progressEntries, isEmpty);
      expect(photo.existsSync(), isFalse);
    });

    test('reset removes app photo copies but leaves gallery originals',
        () async {
      SharedPreferences.setMockInitialValues({});
      final a = storedPhoto('progress-3.jpg');
      final b = storedPhoto('progress-4.jpg');
      final gallery = File('${root.path}/Gallery/IMG_0002.jpg')
        ..createSync(recursive: true);
      final controller = LumaController(progressPhotoService: service);

      controller.resetLocalData();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(a.existsSync(), isFalse);
      expect(b.existsSync(), isFalse);
      expect(gallery.existsSync(), isTrue);
    });
  });

  group('reset and export', () {
    test('reset returns profile and records to a clean, cycle-off state', () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      controller.updateProfile(
        initialUserProfile.copyWith(name: 'Test', tracksCycle: true),
      );
      controller.resetLocalData();

      expect(controller.profile.tracksCycle, isFalse);
      expect(controller.profile.name, isEmpty);
      expect(controller.progressEntries, isEmpty);
      expect(controller.chatMessages, isEmpty);
    });

    test('export contains no key or token fields', () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      final raw = controller.exportLocalDataJson().toLowerCase();
      expect(jsonDecode(raw), isA<Map>());
      for (final word in ['apikey', 'api_key', 'token', 'bearer', 'secret']) {
        expect(raw.contains(word), isFalse, reason: 'export mentions $word');
      }
    });
  });

  group('honest catalog and copy', () {
    test('local catalog ships no scores, review counts, prices or dates', () {
      expect(verifiedCatalogProducts, isNotEmpty);
      for (final product in verifiedCatalogProducts) {
        expect(product.score, 0, reason: product.id);
        expect(product.reviewCount, 0, reason: product.id);
        expect(product.priceRange, isNull, reason: product.id);
        expect(product.lastVerifiedAt, isNull, reason: product.id);
        expect(product.priceLabel, isEmpty, reason: product.id);
        for (final link in product.storeLinks) {
          expect(link.priceLabel, isEmpty, reason: product.id);
        }
      }
    });

    test('store disclosure makes no commission claim', () {
      expect(affiliateDisclosureCopy, isNot(contains('kazanabilir')));
      expect(affiliateDisclosureCopy, contains('komisyon almaz'));
    });

    test('rule-based plan reports no statistical confidence', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      await controller.refreshAiPlan();
      expect(controller.aiPlan, isNotNull);
      expect(controller.aiPlan!.confidence, 0);
    });
  });

  group('new user starts empty; demo data is opt-in and labelled', () {
    test('fresh controller has no products, routines or demo data', () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      expect(controller.products, isEmpty);
      expect(controller.routines, isEmpty);
      expect(controller.hasDemoData, isFalse);
    });

    test('demo data loads on request and removes without touching user data',
        () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      controller.addManualProduct(
        name: 'Kendi Ürünüm',
        brand: 'Test',
        category: ProductCategory.serum,
        usage: RoutineTime.night,
        active: 'niacinamide',
      );

      controller.loadDemoData();
      expect(controller.hasDemoData, isTrue);
      expect(controller.products.length, 1 + demoProducts.length);

      controller.removeDemoData();
      expect(controller.hasDemoData, isFalse);
      expect(controller.products.map((p) => p.name), ['Kendi Ürünüm']);
      expect(controller.routines.where((r) => demoRoutineIds.contains(r.id)),
          isEmpty);
    });

    test('reset also returns to an empty closet', () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController()..loadDemoData();
      controller.resetLocalData();
      expect(controller.products, isEmpty);
      expect(controller.hasDemoData, isFalse);
    });
  });

  group('turning cycle tracking off deletes cycle data', () {
    test('period profile, flow and entry phases are cleared on the transition',
        () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      controller.updateProfile(initialUserProfile.copyWith(tracksCycle: true));
      controller.setLastPeriodToday();
      controller.progressEntries = [
        SkinProgressEntry(
          id: 'e1',
          date: todayKey(),
          imagePath: '',
          skinScore: 0,
          concerns: const [],
          note: '',
          cyclePhase: CyclePhase.luteal,
        ),
      ];
      expect(controller.hasCycleData, isTrue);

      controller.updateProfile(initialUserProfile.copyWith(tracksCycle: false));

      expect(controller.hasCycleData, isFalse);
      expect(controller.periodProfile.lastStartDate, isEmpty);
      expect(controller.checkIn.periodFlow, PeriodFlow.none);
      expect(controller.progressEntries.single.cyclePhase, CyclePhase.follicular);
    });
  });

  test('weekly insight invents no "best day" when there is no routine data', () {
    final insight = buildWeeklyInsight(
      routines: const [],
      completedSteps: const {},
      checkIn: initialCheckIn(),
      progressEntries: const [],
    );
    expect(insight.bestDayLabel, 'Veri yok');
    expect(insight.completionRate, 0);
  });
}
