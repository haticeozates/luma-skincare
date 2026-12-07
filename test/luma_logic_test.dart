import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/config/gemma_config.dart';
import 'package:luma_flutter/data/sample_products.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/data/verified_catalog.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/data/routine_templates.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/catalog_seed_exporter.dart';
import 'package:luma_flutter/services/open_beauty_facts_service.dart';
import 'package:luma_flutter/services/firebase_catalog_service.dart';
import 'package:luma_flutter/services/progress_photo_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/widgets/store_launch_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cycle phase and next period date are calculated', () {
    const profile = PeriodProfile(lastStartDate: '2026-05-01', cycleLength: 28);

    final next = nextPeriodStart(profile, DateTime(2026, 5, 24, 12));
    final status = buildCycleStatus(profile, DateTime(2026, 5, 24, 12));

    expect(todayKey(next), '2026-05-29');
    expect(status.dayOfCycle, 24);
    expect(status.phase, CyclePhase.luteal);
  });

  test('routine completion count supports daily checklist percent', () {
    final routines = demoRoutines.take(1).toList();
    final step = routines.first.steps.first;
    final completed = {
      completionKey('2026-05-24', routines.first.id, step.id): true,
    };

    expect(totalSteps(routines), 3);
    expect(completedStepsForDay(routines, completed, '2026-05-24'), 1);
  });

  test('weekly insight calculates completion and streak', () {
    final routines = demoRoutines.take(1).toList();
    final date = DateTime(2026, 5, 24, 12);
    final completed = {
      for (final step in routines.first.steps)
        completionKey('2026-05-24', routines.first.id, step.id): true,
    };

    final insight = buildWeeklyInsight(
      routines: routines,
      completedSteps: completed,
      checkIn: initialCheckIn(),
      progressEntries: const [],
      now: date,
    );

    expect(insight.completionRate, greaterThan(0));
    expect(insight.streakDays, 1);
    // K6: adding progress photos is off in V1, so the focus no longer asks for one.
    expect(insight.suggestedFocus, isNot(contains('fotoğraf')));
  });

  test('PAO date adds product opening months', () {
    final expiry = addMonths('2026-01-15', 6);

    expect(todayKey(expiry), '2026-07-15');
    expect(defaultPaoMonths(ProductCategory.serum), 6);
    expect(defaultPaoMonths(ProductCategory.spf), 12);
  });

  test('routine audit catches core strengths and gaps', () {
    final checkIn = initialCheckIn();
    final audit = buildRoutineAudit(demoProducts, demoRoutines, checkIn);

    expect(audit.score, greaterThan(60));
    expect(audit.strengths.any((item) => item.contains('SPF')), isTrue);
  });

  test('product insight assigns priority and cautions for strong actives', () {
    final product = routineTemplates.isNotEmpty
        ? const CatalogProduct(
            id: 'test-bha',
            brand: 'Test',
            name: 'BHA Serum',
            category: ProductCategory.serum,
            active: 'salicylic acid, bha',
            usage: RoutineTime.night,
            rank: 1,
            score: 4.5,
            reviewCount: 0,
            priceLabel: 'Test',
            sourceName: 'Test',
            shade: '#F4C7CF',
            tags: ['test'],
            concerns: [SkinConcern.siyahNokta],
            // K7: only source-provided labels drive cautions.
            labelsFromSource: true,
          )
        : throw StateError('templates missing');
    final checkIn = initialCheckIn().copyWith(
      concerns: const [SkinConcern.hassasiyet],
    );
    final insight = buildProductCompatibilityInsight(
      product: product,
      ownedProducts: demoProducts,
      routines: demoRoutines,
      checkIn: checkIn,
      cycleStatus: buildCycleStatus(initialPeriodProfile),
    );

    expect(insight.purchasePriority, PurchasePriority.caution);
    expect(insight.cautions.join(' '), contains('Hassasiyet'));
  });

  test('daily coach brief gives a concrete next action for risky days', () {
    final checkIn = initialCheckIn().copyWith(
      concerns: const [SkinConcern.hassasiyet],
      periodFlow: PeriodFlow.medium,
      skinScore: 2,
      sleepHours: 5,
    );
    final audit = buildRoutineAudit(demoProducts, demoRoutines, checkIn);

    final brief = buildDailyCoachBrief(
      audit: audit,
      checkIn: checkIn,
      cycleStatus: buildCycleStatus(initialPeriodProfile),
      weeklyInsight: buildWeeklyInsight(
        routines: demoRoutines,
        completedSteps: const {},
        checkIn: checkIn,
        progressEntries: const [],
        now: DateTime(2026, 5, 24, 12),
      ),
    );

    expect(brief.riskLevel, DailyRiskLevel.careful);
    expect(brief.primaryAction, contains('sade'));
    expect(brief.actionSteps, isNotEmpty);
  });

  test('weekly focus plan switches to barrier mode on sensitive weeks', () {
    final checkIn = initialCheckIn().copyWith(
      concerns: const [SkinConcern.hassasiyet, SkinConcern.kuruluk],
      periodFlow: PeriodFlow.medium,
      skinScore: 2,
    );

    final plan = buildWeeklyFocusPlan(
      audit: buildRoutineAudit(demoProducts, demoRoutines, checkIn),
      checkIn: checkIn,
      weeklyInsight: buildWeeklyInsight(
        routines: demoRoutines,
        completedSteps: const {},
        checkIn: checkIn,
        progressEntries: const [],
        now: DateTime(2026, 5, 24, 12),
      ),
      progressEntries: const [],
    );

    expect(plan.title, contains('Bariyer'));
    expect(plan.actions.join(' '), contains('aktif'));
    expect(plan.targetCompletionRate, greaterThan(0.5));
  });

  // K4: low completion needs real marks; a week without marks is "no data",
  // not a low rate (covered in k4_routine_history_test.dart).
  test('weekly focus plan prioritizes consistency when completion is low', () {
    final now = DateTime(2026, 5, 24, 12);
    final dayRoutines = routinesForDate(demoRoutines, now);
    final routine = dayRoutines.firstWhere((r) => r.steps.length > 1);
    final lowMarks = {
      completionKey(todayKey(now), routine.id, routine.steps.first.id): true,
    };
    expect(totalSteps(dayRoutines), greaterThan(2));
    final plan = buildWeeklyFocusPlan(
      audit: buildRoutineAudit(demoProducts, demoRoutines, initialCheckIn()),
      checkIn: initialCheckIn(),
      weeklyInsight: buildWeeklyInsight(
        routines: demoRoutines,
        completedSteps: lowMarks,
        checkIn: initialCheckIn(),
        progressEntries: const [],
        now: now,
      ),
      progressEntries: const [],
    );

    expect(plan.title, contains('Tutarlılık'));
    expect(plan.focusLabel, contains('5 gün'));
    expect(plan.actions, isNotEmpty);
  });

  test(
    'product Luma score labels separate fit, caution and unnecessary buys',
    () {
      final missingSpfProducts = demoProducts
          .where((product) => product.category != ProductCategory.spf)
          .toList();
      final spf = bundledSampleProducts.firstWhere(
        (product) => product.category == ProductCategory.spf,
      );
      final spfInsight = buildProductCompatibilityInsight(
        product: spf,
        ownedProducts: missingSpfProducts,
        routines: demoRoutines,
        checkIn: initialCheckIn(),
        cycleStatus: buildCycleStatus(initialPeriodProfile),
      );

      final ownedInsight = buildProductCompatibilityInsight(
        product: bundledSampleProducts.first,
        ownedProducts: [
          Product.fromCatalog(bundledSampleProducts.first, '2026-05-24'),
        ],
        routines: demoRoutines,
        checkIn: initialCheckIn(),
        cycleStatus: buildCycleStatus(initialPeriodProfile),
      );

      expect(spfInsight.lumaScoreLabel, 'Eksik tamamlar');
      expect(spfInsight.purchasePriority, PurchasePriority.high);
      expect(ownedInsight.lumaScoreLabel, 'Şimdilik gereksiz');
    },
  );

  test('ingredient analysis flags actives without medical certainty', () {
    final profile = initialUserProfile.copyWith(
      skinType: SkinType.hassas,
      sensitivityLevel: SensitivityLevel.high,
    );
    final checkIn = initialCheckIn().copyWith(
      concerns: [SkinConcern.hassasiyet, SkinConcern.sivilce],
      periodFlow: PeriodFlow.medium,
    );

    final analysis = analyzeIngredientText(
      'Aqua, Niacinamide, Glycerin, Salicylic Acid, Parfum',
      profile: profile,
      checkIn: checkIn,
    );

    expect(analysis.scoreLabel, 'Dikkatli kullan');
    expect(analysis.positives.join(' '), contains('Niasinamid'));
    expect(analysis.cautions.join(' '), contains('Salisilik asit'));
    expect(analysis.cautions.join(' '), contains('Parfüm'));
    expect(analysis.safetyNote, contains('tıbbi tavsiye değildir'));
    expect(analysis.summary, isNot(contains('Güvenle kullan')));
  });

  test(
    'routine audit warns when strong actives are stacked in one routine',
    () {
      const exfoliant = Product(
        id: 'owned-bha',
        name: 'BHA',
        brand: 'Test',
        category: ProductCategory.exfoliant,
        active: 'salicylic acid bha',
        usage: RoutineTime.night,
        isFavorite: false,
        isRunningLow: false,
        shade: '#F4C7CF',
      );
      const retinol = Product(
        id: 'owned-retinol',
        name: 'Retinol',
        brand: 'Test',
        category: ProductCategory.serum,
        active: 'retinol',
        usage: RoutineTime.night,
        isFavorite: false,
        isRunningLow: false,
        shade: '#F4C7CF',
      );
      const routine = Routine(
        id: 'stacked-night',
        title: 'Yoğun aktif gecesi',
        time: RoutineTime.night,
        tone: RoutineTone.rose,
        scheduleDays: RoutineDay.values,
        steps: [
          RoutineStep(id: 'bha-step', label: 'BHA', productId: 'owned-bha'),
          RoutineStep(
            id: 'retinol-step',
            label: 'Retinol',
            productId: 'owned-retinol',
          ),
        ],
      );

      final audit = buildRoutineAudit(
        [exfoliant, retinol],
        const [routine],
        initialCheckIn(),
      );

      expect(audit.cautions.join(' '), contains('aynı rutinde'));
    },
  );

  test('shopping readiness prioritizes missing core categories', () {
    final readiness = buildShoppingReadiness(
      demoProducts
          .where((product) => product.category != ProductCategory.spf)
          .toList(),
    );

    expect(readiness.isReadyToBuy, isTrue);
    expect(readiness.priorityCategories, contains(ProductCategory.spf));
    expect(readiness.summary, contains('temel'));
  });

  test('progress trend needs more than two scored records (K6)', () {
    const latest = SkinProgressEntry(
      id: 'latest',
      date: '2026-05-24',
      imagePath: '/tmp/latest.jpg',
      skinScore: 4,
      concerns: [SkinConcern.kuruluk],
      note: '',
      cyclePhase: CyclePhase.follicular,
    );
    const previous = SkinProgressEntry(
      id: 'previous',
      date: '2026-05-17',
      imagePath: '/tmp/previous.jpg',
      skinScore: 2,
      concerns: [SkinConcern.kuruluk, SkinConcern.hassasiyet],
      note: '',
      cyclePhase: CyclePhase.period,
    );

    final insight = buildProgressTrendInsight(
      const [latest, previous],
      buildWeeklyInsight(
        routines: demoRoutines,
        completedSteps: const {},
        checkIn: initialCheckIn(),
        progressEntries: const [latest, previous],
        now: DateTime(2026, 5, 24, 12),
      ),
    );

    // K6: two records are not a trend; no delta or verdict is produced.
    expect(insight.scoreDelta, 0);
    expect(insight.title, 'Trend için yeterli kayıt yok');
    expect(insight.confidenceLabel, 'Veri yetersiz');
  });

  test(
    'product alternatives prefer same category or concern and skip owned',
    () {
      final base = bundledSampleProducts.firstWhere(
        (product) => product.category == ProductCategory.spf,
      );
      final alternatives = recommendedAlternativesForProduct(
        product: base,
        catalog: bundledSampleProducts,
        ownedProducts: [Product.fromCatalog(base, '2026-05-24')],
        checkIn: initialCheckIn(),
        cycleStatus: buildCycleStatus(initialPeriodProfile),
      );

      expect(alternatives, isNotEmpty);
      expect(
        alternatives.map((product) => product.id),
        isNot(contains(base.id)),
      );
      expect(
        alternatives.any(
          (product) =>
              product.category == base.category ||
              product.concerns.any(base.concerns.contains),
        ),
        isTrue,
      );
    },
  );

  test('catalog product keeps affiliate store links safely', () {
    const product = CatalogProduct(
      id: 'test-store',
      brand: 'Test',
      name: 'Barrier Cream',
      category: ProductCategory.moisturizer,
      active: 'ceramide, panthenol',
      usage: RoutineTime.both,
      rank: 1,
      score: 4.5,
      reviewCount: 12,
      priceLabel: '400-600 TL',
      sourceName: 'Luma seçkisi',
      priceRange: '400-600 TL',
      lastVerifiedAt: '2026-05-24',
      storeLinks: [
        StoreLink(
          merchantName: 'Örnek Mağaza',
          url: 'https://shop.example.com/search?q=barrier%20cream',
          affiliateSource: 'synthetic_affiliate',
          priceLabel: '400-600 TL',
          isActive: true,
        ),
        StoreLink(
          merchantName: 'Örnek Mağaza 2',
          url: '',
          affiliateSource: 'synthetic_affiliate_2',
          priceLabel: 'Yakında',
          isActive: false,
        ),
      ],
      shade: '#F4C7CF',
      tags: ['test'],
      concerns: [SkinConcern.kuruluk],
    );

    final restored = CatalogProduct.fromJson(product.toJson());

    expect(restored.storeLinks, hasLength(2));
    expect(restored.availableStoreLinks, hasLength(1));
    expect(restored.hasPurchaseLinks, isTrue);
    expect(restored.primaryStoreLink?.merchantName, 'Örnek Mağaza');
    expect(restored.priceRange, '400-600 TL');
  });

  test('affiliate disclosure and missing purchase links have safe copy', () {
    const product = CatalogProduct(
      id: 'test-no-store',
      brand: 'Test',
      name: 'No Link Cleanser',
      category: ProductCategory.cleanser,
      active: 'gentle surfactants',
      usage: RoutineTime.both,
      rank: 1,
      score: 4.5,
      reviewCount: 0,
      priceLabel: 'Açık veri',
      sourceName: 'Open Beauty Facts',
      shade: '#F4C7CF',
      tags: ['test'],
      concerns: [SkinConcern.hassasiyet],
    );

    expect(product.hasPurchaseLinks, isFalse);
    expect(purchaseLinkFallbackCopy(product), contains('bağlantısı yok'));
    expect(affiliateDisclosureCopy, contains('komisyon almaz'));
  });

  test('advisor products are ranked by shopping priority', () {
    final suggested = resolveAdvisorProductsForShopping(
      ['luma-sample-niacinamide-serum', 'luma-sample-daily-spf50'],
      ownedProducts: demoProducts
          .where((product) => product.category != ProductCategory.spf)
          .toList(),
      routines: demoRoutines,
      checkIn: initialCheckIn(),
      cycleStatus: buildCycleStatus(initialPeriodProfile),
    );

    expect(suggested, isNotEmpty);
    expect(suggested.first.category, ProductCategory.spf);
  });

  test('Open Beauty Facts barcode lookup maps a single product', () async {
    final service = OpenBeautyFactsService(
      client: MockClient((request) async {
        expect(request.url.path, '/api/v2/product/2000000000015.json');
        return http.Response(
          jsonEncode({
            'status': 1,
            'product': {
              'code': '2000000000015',
              'product_name': 'Test Foam Cleanser',
              'brands': 'Test Marka',
              'image_front_url': 'https://example.com/cleanser.jpg',
              'categories': 'Facial cleanser',
              'categories_tags': ['en:facial-cleansers'],
              'ingredients_text': 'glycerin, niacinamide, ceramides',
            },
          }),
          200,
        );
      }),
    );

    final product = await service.lookupBarcode('2000000000015');

    expect(product, isNotNull);
    expect(product!.brand, 'Test Marka');
    expect(product.category, ProductCategory.cleanser);
    expect(product.tags, contains('barkod'));
  });

  test(
    'Open Beauty Facts barcode lookup returns null when product is missing',
    () async {
      final service = OpenBeautyFactsService(
        client: MockClient((request) async {
          return http.Response(jsonEncode({'status': 0}), 200);
        }),
      );

      expect(await service.lookupBarcode('000000'), isNull);
    },
  );

  test('controller barcode lookup stores found product for UI flow', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = LumaController(
      openBeautyFactsService: _BarcodePhotoService(),
    );

    final product = await controller.lookupBarcodeProduct('2000000000015');

    expect(product, isNotNull);
    expect(controller.lastBarcodeProduct?.brand, 'Test Marka');
    expect(
      controller.liveProducts.map((item) => item.id),
      contains(product!.id),
    );
    expect(controller.barcodeLookupError, isNull);
  });

  test('controller barcode lookup uses friendly missing fallback', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = LumaController(
      openBeautyFactsService: _MissingBarcodeService(),
    );

    final product = await controller.lookupBarcodeProduct('123456');

    expect(product, isNull);
    expect(controller.lastBarcodeProduct, isNull);
    expect(controller.barcodeLookupError, contains('bulamadım'));
  });

  test('routine template can be copied into controller routines', () {
    SharedPreferences.setMockInitialValues({});
    final controller = LumaController();
    final before = controller.routines.length;

    controller.copyRoutineTemplate(routineTemplates.first);

    expect(controller.routines.length, before + 1);
    expect(controller.routines.first.title, routineTemplates.first.title);
  });

  // K2: in V1 the gate stops before any permission request or picker call
  // (a throwing picker proves it is never reached).
  test('photo add is closed in V1 and writes a friendly message', () async {
    final controller = LumaController(
      progressPhotoService: _ThrowingPhotoService(),
    );

    final ok = await controller.addProgressPhoto(ImageSource.camera);

    expect(ok, isFalse);
    expect(controller.progressPhotoError, contains('bu sürümde kapalı'));
    expect(controller.isProgressPhotoLoading, isFalse);
  });

  test('local Luma AI fallback returns a practical plan', () {
    final checkIn = initialCheckIn().copyWith(
      concerns: const [SkinConcern.siyahNokta, SkinConcern.hassasiyet],
    );
    final audit = buildRoutineAudit(demoProducts, demoRoutines, checkIn);
    final cycle = buildCycleStatus(
      initialPeriodProfile,
      DateTime(2026, 5, 24, 12),
    );

    final plan = buildLocalAiAdvisorPlan(
      audit: audit,
      checkIn: checkIn,
      cycleStatus: cycle,
      products: demoProducts,
      question: 'Siyah nokta var, hassasiyet de oluyor.',
      chatHistory: const [],
    );

    expect(plan.plan!.isFallback, isTrue);
    expect(plan.plan!.morningProtocol, isNotEmpty);
    // K6: the shopping layer is off in V1; no purchase strategy or product suggestion.
    expect(plan.plan!.shoppingStrategy, isEmpty);
    expect(plan.plan!.suggestedProductIds, isEmpty);
    expect(plan.plan!.avoidTonight.join(' '), contains('Yeni bir ürünü'));
  });

  test(
    'AI plan model parses a structured response without any network client',
    () {
      final planJson = {
        'message': 'İşte planın.',
        'requiresPlanUpdate': true,
        'plan': {
          'title': 'Sakin plan',
          'confidence': 88,
          'context': 'Test context',
          'morningProtocol': ['Temizle', 'Nemlendir', 'SPF'],
          'eveningProtocol': ['Temizle', 'Serum', 'Nemlendir'],
          'avoidTonight': ['Retinol + asit yapma', 'Yeni ürün başlatma'],
          'shoppingStrategy': 'Önce SPF tamamla.',
          'suggestedProductIds': ['obf-featured-2000000000022'],
          'weeklyMission': '5 gün seri yap.',
        },
      };
      final parsedResponse = AiResponse.fromJson(
        jsonDecode(jsonEncode(planJson)) as Map<String, dynamic>,
      );
      final plan = parsedResponse.plan!;

      expect(plan.title, 'Sakin plan');
      expect(plan.suggestedProductIds, contains('obf-featured-2000000000022'));
    },
  );

  test('profile, reminders and progress entries serialize cleanly', () {
    const profile = UserProfile(
      name: 'Örnek Kullanıcı',
      skinType: SkinType.karma,
      goals: [RoutineGoal.glow, RoutineGoal.consistency],
      sensitivityLevel: SensitivityLevel.medium,
      tracksCycle: true,
      onboardingCompleted: true,
    );
    const reminders = ReminderSettings(
      isEnabled: true,
      morningHour: 9,
      morningMinute: 15,
      nightHour: 22,
      nightMinute: 0,
    );
    const entry = SkinProgressEntry(
      id: 'p1',
      date: '2026-05-24',
      imagePath: '/tmp/luma.jpg',
      skinScore: 4,
      concerns: [SkinConcern.hassasiyet],
      note: 'Sakin gün.',
      cyclePhase: CyclePhase.luteal,
    );

    expect(UserProfile.fromJson(profile.toJson()).name, 'Örnek Kullanıcı');
    expect(ReminderSettings.fromJson(reminders.toJson()).morningMinute, 15);
    expect(
      SkinProgressEntry.fromJson(entry.toJson()).cyclePhase,
      CyclePhase.luteal,
    );
    expect(premiumFeatures, isNotEmpty);
  });

  test('data vault summary counts local user data clearly', () {
    final summary = buildDataVaultSummary(
      products: demoProducts,
      routines: demoRoutines,
      progressEntries: const [
        SkinProgressEntry(
          id: 'p1',
          date: '2026-05-24',
          imagePath: '/tmp/luma.jpg',
          skinScore: 4,
          concerns: [SkinConcern.hassasiyet],
          note: 'Sakin gün.',
          cyclePhase: CyclePhase.luteal,
        ),
      ],
      completedSteps: {
        completionKey('2026-05-24', demoRoutines.first.id, 'step-1'): true,
      },
      wishlistIds: {'wish-1', 'wish-2'},
      chatMessages: [
        ChatMessage(
          id: 'm1',
          text: 'Cildim hassas.',
          isUser: true,
          timestamp: DateTime(2026, 5, 24),
        ),
      ],
    );

    expect(summary.totalRecords, greaterThan(10));
    expect(summary.sections.map((item) => item.label), contains('Ürünler'));
    expect(
      summary.sections.map((item) => item.label),
      contains('Fotoğraflı ilerleme'),
    );
    expect(summary.privacyNote, contains('cihazda'));
  });

  test('release readiness report separates blockers and polish warnings', () {
    final report = buildReleaseReadinessReport(
      profile: initialUserProfile.copyWith(onboardingCompleted: true),
      products: demoProducts,
      routines: demoRoutines,
      reminderSettings: initialReminderSettings.copyWith(isEnabled: true),
      hasLegalCopy: true,
      hasMedicalDisclaimer: true,
      hasAffiliateDisclosure: true,
      aiFallbackAvailable: true,
    );

    expect(report.percent, greaterThanOrEqualTo(80));
    expect(report.blockers, isEmpty);
    expect(
      report.items.where((item) => item.status == ReadinessStatus.pass),
      isNotEmpty,
    );

    final weakReport = buildReleaseReadinessReport(
      profile: initialUserProfile,
      products: const [],
      routines: const [],
      reminderSettings: initialReminderSettings,
      hasLegalCopy: false,
      hasMedicalDisclaimer: false,
      hasAffiliateDisclosure: false,
      aiFallbackAvailable: false,
    );

    expect(weakReport.blockers, isNotEmpty);
    expect(weakReport.percent, lessThan(60));
  });

  test(
    'controller exports local data with schema and transparent sections',
    () {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController()..loadDemoData();

      final decoded = jsonDecode(controller.exportLocalDataJson());

      expect(decoded['schemaVersion'], 'luma-local-export-v1');
      expect(decoded['exportedAt'], isA<String>());
      expect(decoded['privacyNote'], contains('cihaz'));
      expect(decoded['data']['products'], isA<List>());
      expect(decoded['data']['routines'], isA<List>());
      expect(decoded['summary']['totalRecords'], greaterThan(0));
    },
  );

  test('controller imports a valid local data export safely', () async {
    SharedPreferences.setMockInitialValues({});
    final source = LumaController();
    source.addManualProduct(
      name: 'Yedek Ürün',
      brand: 'Luma',
      category: ProductCategory.serum,
      usage: RoutineTime.night,
      active: 'niacinamide',
    );
    final exported = source.exportLocalDataJson();

    final target = LumaController();
    target.resetLocalData();
    final result = await target.importLocalDataJson(exported);

    expect(result.isSuccess, isTrue);
    expect(
      target.products.any((product) => product.name == 'Yedek Ürün'),
      isTrue,
    );
    expect(result.message, contains('geri yüklendi'));
  });

  test(
    'controller rejects broken local data exports without clearing data',
    () async {
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();
      final before = controller.products.length;

      final result = await controller.importLocalDataJson(
        '{"schemaVersion":"bad"}',
      );

      expect(result.isSuccess, isFalse);
      expect(result.message, contains('geçerli'));
      expect(controller.products.length, before);
    },
  );

  test(
    'controller remains usable when Hive box is not open in tests',
    () async {
      if (Hive.isBoxOpen(LumaStorage.activeBoxName)) {
        await Hive.box(LumaStorage.activeBoxName).close();
      }
      SharedPreferences.setMockInitialValues({});
      final controller = LumaController();

      await controller.hydrate();
      controller.copyRoutineTemplate(routineTemplates.first);

      expect(controller.isReady, isTrue);
      expect(controller.routines, hasLength(1));
    },
  );

  test(
    'store launch kit produces safe listing copy and screenshot captions',
    () {
      final report = buildReleaseReadinessReport(
        profile: initialUserProfile.copyWith(onboardingCompleted: true),
        products: demoProducts,
        routines: demoRoutines,
        reminderSettings: initialReminderSettings.copyWith(isEnabled: true),
        hasLegalCopy: true,
        hasMedicalDisclaimer: true,
        hasAffiliateDisclosure: true,
        aiFallbackAvailable: true,
      );

      final kit = buildStoreLaunchKit(report);

      expect(kit.draft.appName, 'Luma');
      expect(kit.draft.shortDescription.length, lessThanOrEqualTo(90));
      expect(kit.draft.fullDescription, contains('tıbbi tavsiye'));
      expect(kit.draft.fullDescription, isNot(contains('tedavi eder')));
      expect(kit.draft.screenshotCaptions, hasLength(greaterThanOrEqualTo(4)));
      expect(kit.copyText, contains('App adı'));
      expect(
        kit.checklist.any((item) => item.status == ReadinessStatus.pass),
        isTrue,
      );
    },
  );

  test('controller exposes copy-ready store listing text', () {
    SharedPreferences.setMockInitialValues({});
    final controller = LumaController();

    final text = controller.exportStoreListingCopy();

    expect(text, contains('Luma'));
    expect(text, contains('Kısa açıklama'));
    expect(text, contains('Gizlilik'));
  });

  test('controller preloads a focused live catalog pool safely', () async {
    final service = _LiveCatalogService();
    final controller = LumaController(openBeautyFactsService: service);

    await controller.preloadCatalogPool();

    expect(service.lastQuery, 'skincare');
    expect(service.lastPageSize, 24);
    expect(controller.liveProducts, hasLength(2));
    expect(controller.catalogProducts.length, bundledSampleProducts.length + 2);
  });

  test('bundled sample products carry no image, link or barcode', () {
    final controller = LumaController();

    final first = controller.catalogProducts.first;

    expect(first.sourceName, sampleProductSourceName);
    expect(first.imageUrl, isNull);
    expect(first.imageQuality, ProductImageQuality.fallback);
  });

  test('the hidden local list holds only synthetic sample lines', () {
    expect(verifiedCatalogProducts, isNotEmpty);
    for (final product in verifiedCatalogProducts) {
      expect(product.brand, startsWith('Örnek'), reason: product.id);
      expect(product.name, startsWith('Örnek'), reason: product.id);
      expect(product.barcodes, isEmpty, reason: product.id);
      expect(product.storeLinks, isEmpty, reason: product.id);
      expect(product.sourceUrl, isNull, reason: product.id);
      expect(product.tags, contains('yerel liste'), reason: product.id);
    }
  });

  test('firebase catalog mapper accepts commerce-ready product documents', () {
    final product = FirebaseCatalogService.productFromFirestore('cloud-spf', {
      'brand': 'Test Marka',
      'name': 'Test Güneş Kremi',
      'category': 'spf',
      'active': 'rice extract, probiotics',
      'usage': 'morning',
      'rank': 12,
      'score': 4.9,
      'reviewCount': 1280,
      'priceRange': '450-900 TL',
      'officialImageUrl': 'https://cdn.example.com/test-spf.png',
      'barcodes': ['2000000000039', '2000000000046'],
      'tags': ['k-beauty', 'spf'],
      'concerns': ['hassasiyet', 'isiltisiz'],
      'storeLinks': [
        {
          'merchantName': 'Örnek Mağaza',
          'url': 'https://shop.example.com/search?q=test',
          'affiliateSource': 'synthetic_affiliate',
          'priceLabel': '450-900 TL',
          'isActive': true,
        },
      ],
    });

    expect(product.id, 'cloud-spf');
    expect(product.category, ProductCategory.spf);
    expect(product.usage, RoutineTime.morning);
    expect(product.imageUrl, contains('test-spf.png'));
    expect(product.barcodes, contains('2000000000039'));
    expect(product.hasPurchaseLinks, isTrue);
    expect(product.tags, contains('firebase katalog'));
  });

  test('catalog seed exporter creates plain and firestore-ready payloads', () {
    final product = verifiedCatalogProducts.first.copyWith(
      imageUrl: 'https://cdn.example.com/product.png',
      barcodes: const ['2000000000015'],
      imageQuality: ProductImageQuality.official,
      imageSourceName: 'Brand CDN',
    );

    final exported = CatalogSeedExporter.exportProducts([product]);
    final ndjson = CatalogSeedExporter.toFirestoreNdjson([product]);

    expect(exported.single['id'], product.id);
    expect(exported.single['officialImageUrl'], contains('product.png'));
    expect(exported.single['imageQuality'], 'official');
    expect(exported.single['imageSourceName'], 'Brand CDN');
    expect(exported.single['barcodes'], contains('2000000000015'));
    expect(ndjson, contains('"documentId":"${product.id}"'));
    expect(ndjson, contains('"fields"'));
  });

  test('catalog seed exporter creates missing image csv report', () {
    final fallback = verifiedCatalogProducts.first.copyWith(
      imageQuality: ProductImageQuality.fallback,
    );
    final official = verifiedCatalogProducts.last.copyWith(
      imageUrl: 'https://cdn.example.com/official.png',
      imageQuality: ProductImageQuality.official,
    );

    final csv = CatalogSeedExporter.toMissingImageCsv([fallback, official]);

    expect(csv, contains('"id","brand","name","category","imageQuality"'));
    expect(csv, contains(fallback.id));
    expect(csv, isNot(contains(official.id)));
    expect(csv, contains('officialImageUrl'));
  });

  test('catalog product image quality falls back safely for open data', () {
    final openData = CatalogProduct.fromJson({
      'id': 'obf-test',
      'brand': 'Test Marka',
      'name': 'Test Foam Cleanser',
      'category': 'cleanser',
      'usage': 'both',
      'sourceName': 'Open Beauty Facts',
      'imageUrl': 'https://images.openbeautyfacts.org/sample.400.jpg',
    });
    final official = CatalogProduct.fromJson({
      'id': 'official-test',
      'brand': 'Test Marka',
      'name': 'Test Nemlendirici',
      'category': 'moisturizer',
      'usage': 'both',
      'sourceName': 'Firebase katalog',
      'imageUrl': 'https://cdn.example.com/test-brand.png',
      'imageQuality': 'official',
      'imageSourceName': 'Test Marka official',
    });

    expect(openData.imageQuality, ProductImageQuality.openData);
    expect(openData.hasVerifiedImage, isFalse);
    expect(official.imageQuality, ProductImageQuality.official);
    expect(official.hasVerifiedImage, isTrue);
    expect(official.imageQualityLabel, 'Resmi görsel');
  });

  test('controller filters catalog by image quality', () {
    final controller = LumaController();

    // Portfolio edition: the bundled samples have no photo (fallback only).
    controller.setCatalogImageQuality(ProductImageQuality.fallback);

    expect(controller.catalogImageQuality, ProductImageQuality.fallback);
    expect(controller.catalogProducts, isNotEmpty);
    expect(
      controller.catalogProducts.every(
        (product) => product.imageQuality == ProductImageQuality.fallback,
      ),
      isTrue,
    );

    controller.setCatalogImageQuality(ProductImageQuality.openData);
    expect(controller.catalogProducts, isEmpty);
  });

  test('controller orders catalog by list position, not by photo (K6)', () {
    final controller = LumaController();

    final ranks = controller.catalogProducts.map((p) => p.rank).toList();

    expect(ranks, isNotEmpty);
    expect(ranks, orderedEquals([...ranks]..sort()));
  });

  test('controller limits visible catalog products for scroll performance', () {
    // Portfolio edition: 60 synthetic search results on top of the samples, so
    // there is more than one page.
    final controller = LumaController()
      ..liveProducts = [
        for (var i = 0; i < 60; i++)
          bundledSampleProducts.first.copyWith(
            id: 'live-synthetic-$i',
            sourceName: 'Open Beauty Facts',
            rank: 600 + i,
          ),
      ];

    expect(
      controller.visibleCatalogProducts.length,
      controller.catalogVisibleLimit,
    );
    expect(controller.hasMoreCatalogProducts, isTrue);

    controller.loadMoreCatalogProducts();

    expect(controller.catalogVisibleLimit, 96);
    // Samples and results together stay under 96 items.
    expect(
      controller.visibleCatalogProducts.length,
      controller.catalogProducts.length.clamp(0, 96),
    );
    expect(controller.hasMoreCatalogProducts, isFalse);
  });

  test('controller barcode lookup prefers verified cloud catalog', () async {
    SharedPreferences.setMockInitialValues({});
    final cloudProduct = bundledSampleProducts.first.copyWith(
      id: 'cloud-barcode-test',
      sourceName: 'Firebase katalog',
      barcodes: const ['2000000000015'],
    );
    final controller = LumaController(
      openBeautyFactsService: _MissingBarcodeService(),
      firebaseCatalogSource: _FakeCloudCatalogSource([cloudProduct]),
    );

    await controller.preloadCatalogPool();
    final product = await controller.lookupBarcodeProduct('2000000000015');

    expect(product?.id, 'cloud-barcode-test');
    expect(controller.lastBarcodeProduct?.sourceName, 'Firebase katalog');
    expect(controller.barcodeLookupError, isNull);
  });

  test(
    'controller merges firebase catalog without replacing local data',
    () async {
      final cloudSource = _FakeCloudCatalogSource([
        bundledSampleProducts.first.copyWith(
          id: 'cloud-test',
          rank: 2,
          sourceName: 'Firebase katalog',
        ),
      ]);
      final controller = LumaController(firebaseCatalogSource: cloudSource)
        ..loadDemoData();

      await controller.preloadCatalogPool();

      expect(cloudSource.fetchCount, 1);
      expect(controller.cloudCatalogProducts, hasLength(1));
      expect(
        controller.catalogProducts.map((product) => product.id),
        contains('cloud-test'),
      );
      expect(controller.products, isNotEmpty);
    },
  );

  testWidgets('store launch card renders listing summary and copy action', (
    tester,
  ) async {
    final kit = buildStoreLaunchKit(
      buildReleaseReadinessReport(
        profile: initialUserProfile.copyWith(onboardingCompleted: true),
        products: demoProducts,
        routines: demoRoutines,
        reminderSettings: initialReminderSettings,
        hasLegalCopy: true,
        hasMedicalDisclaimer: true,
        hasAffiliateDisclosure: true,
        aiFallbackAvailable: true,
      ),
    );
    var copied = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoreLaunchCard(
            kit: kit,
            onCopyListing: () {
              copied = true;
            },
          ),
        ),
      ),
    );

    expect(find.text('Mağaza paketi hazırlaşıyor'), findsOneWidget);
    expect(find.text('Cilt bakım rutini ve dolap koçu'), findsOneWidget);
    expect(find.text('Mağaza metinlerini kopyala'), findsOneWidget);

    await tester.tap(find.text('Mağaza metinlerini kopyala'));
    expect(copied, isTrue);
  });

  test('portfolio edition keeps unverified features switched off', () {
    expect(AppEdition.onDeviceModelEnabled, isFalse);
    expect(AppEdition.premiumPreviewEnabled, isFalse);
    expect(AppEdition.storeReadinessEnabled, isFalse);
    expect(AppEdition.buildSettingsVisible, isFalse);
    expect(GemmaConfig.modelUrl, isNot(contains('hf_')));
  });
}

class _ThrowingPhotoService extends ProgressPhotoService {
  @override
  Future<String?> pickAndStore(ImageSource source) async {
    throw Exception('camera unavailable');
  }
}

class _BarcodePhotoService extends OpenBeautyFactsService {
  @override
  Future<CatalogProduct?> lookupBarcode(String barcode) async {
    return const CatalogProduct(
      id: 'obf-barcode-2000000000015',
      brand: 'Test Marka',
      name: 'Test Foam Cleanser',
      category: ProductCategory.cleanser,
      active: 'glycerin, niacinamide, ceramides',
      usage: RoutineTime.both,
      rank: 500,
      score: 4.4,
      reviewCount: 0,
      priceLabel: 'Açık veri',
      sourceName: 'Open Beauty Facts',
      sourceUrl: 'https://world.openbeautyfacts.org/product/2000000000015',
      imageUrl: 'https://example.com/cleanser.jpg',
      shade: '#F4C7CF',
      tags: ['barkod'],
      concerns: [SkinConcern.hassasiyet],
    );
  }
}

class _LiveCatalogService extends OpenBeautyFactsService {
  String? lastQuery;
  int? lastPageSize;

  @override
  Future<List<CatalogProduct>> search(String query, {int pageSize = 24}) async {
    lastQuery = query;
    lastPageSize = pageSize;
    return [
      bundledSampleProducts.first.copyWith(id: 'live-1', rank: 501),
      bundledSampleProducts.last.copyWith(id: 'live-2', rank: 502),
    ];
  }
}

class _FakeCloudCatalogSource implements CatalogCloudSource {
  _FakeCloudCatalogSource(this.products);

  final List<CatalogProduct> products;
  int fetchCount = 0;

  @override
  Future<List<CatalogProduct>> fetchCatalogProducts() async {
    fetchCount += 1;
    return products;
  }
}

class _MissingBarcodeService extends OpenBeautyFactsService {
  @override
  Future<CatalogProduct?> lookupBarcode(String barcode) async => null;
}
