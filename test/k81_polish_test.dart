import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K8.1 · Final polish: statements say what was measured or entered, and
/// nothing empty or unsupported is shown in V1. Synthetic data only.

final _now = DateTime(2026, 5, 24, 12);

const _routine = Routine(
  id: 'k81-morning',
  title: 'Sabah',
  time: RoutineTime.morning,
  tone: RoutineTone.rose,
  scheduleDays: RoutineDay.values,
  steps: [
    RoutineStep(id: 'clean', label: 'Temizleme'),
    RoutineStep(id: 'moist', label: 'Nemlendirme', productId: 'k81-cream'),
  ],
);

const _cream = Product(
  id: 'k81-cream',
  name: 'Örnek Nemlendirici',
  brand: 'Örnek Marka',
  category: ProductCategory.moisturizer,
  active: 'gliserin',
  usage: RoutineTime.both,
  isFavorite: false,
  isRunningLow: false,
  shade: '#F4C7CF',
);

WeeklyInsight _weekWithDays(int days) {
  final done = <String, bool>{};
  for (var i = 0; i < days; i++) {
    final key = todayKey(_now.subtract(Duration(days: i)));
    done[completionKey(key, _routine.id, 'clean')] = true;
    done[completionKey(key, _routine.id, 'moist')] = true;
  }
  return buildWeeklyInsight(
    routines: const [_routine],
    completedSteps: done,
    checkIn: initialCheckIn(),
    progressEntries: const [],
    now: _now,
  );
}

DailyCoachBrief _brief(DailyCheckIn checkIn) => buildDailyCoachBrief(
  audit: buildRoutineAudit(const [_cream], const [_routine], checkIn),
  checkIn: checkIn,
  cycleStatus: neutralCycleStatus(trackingEnabled: false),
  weeklyInsight: _weekWithDays(1),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('weekly comment states what was measured', () {
    test('one recorded day gives numbers, not a verdict', () {
      final week = _weekWithDays(1);
      expect(week.summary, contains('Kayıt girdiğin 1 günde 2/2 adımı'));
      expect(week.summary, isNot(contains('güçlü')));
      expect(week.summary, contains('en az 3 günlük kayıt'));
    });

    test('one low day does not trigger the "cut the routine" tip', () {
      final done = {completionKey(todayKey(_now), _routine.id, 'clean'): true};
      final week = buildWeeklyInsight(
        routines: const [_routine],
        completedSteps: done,
        checkIn: initialCheckIn(),
        progressEntries: const [],
        now: _now,
      );
      expect(week.summary, contains('1/2 adımı'));
      expect(week.suggestedFocus, isNot(contains('3 temel adıma indir')));
    });

    test('three recorded days may carry a short comment', () {
      final week = _weekWithDays(3);
      expect(week.summary, contains('Kayıt girdiğin 3 günde 6/6 adımı'));
      expect(week.summary, isNot(contains('en az 3 günlük')));
    });
  });

  group('coach names the reason it used', () {
    test('calm skin with short sleep is not called sensitive', () {
      final brief = _brief(
        initialCheckIn().copyWith(
          skinFeeling: SkinFeeling.sakin,
          skinFeelingChosen: true,
          sleepHours: 4,
        ),
      );
      expect(brief.primaryAction, isNot(contains('hassas')));
      expect(brief.primaryAction, contains('uykunu 6 saatin altında'));
      expect(brief.title, isNot('Bugün bariyer modu'));
    });

    test('tightness is not reported as sensitivity', () {
      final brief = _brief(
        initialCheckIn().copyWith(
          skinFeeling: SkinFeeling.gergin,
          skinFeelingChosen: true,
        ),
      );
      expect(brief.primaryAction, contains('gergin'));
      expect(brief.primaryAction, isNot(contains('hassasiyet')));
    });

    test('entered sensitivity is named as such', () {
      final brief = _brief(
        initialCheckIn().copyWith(concerns: const [SkinConcern.hassasiyet]),
      );
      expect(brief.primaryAction, contains('hassasiyet veya kızarıklık'));
    });

    test('one partly done day does not call a step missing', () {
      final checkIn = initialCheckIn();
      final week = buildWeeklyInsight(
        routines: const [_routine],
        completedSteps: {
          completionKey(todayKey(_now), _routine.id, 'clean'): true,
        },
        checkIn: checkIn,
        progressEntries: const [],
        now: _now,
      );
      final brief = buildDailyCoachBrief(
        audit: buildRoutineAudit(const [_cream], const [_routine], checkIn),
        checkIn: checkIn,
        cycleStatus: neutralCycleStatus(trackingEnabled: false),
        weeklyInsight: week,
      );
      expect(brief.primaryAction, isNot(contains('yarısından azı')));
      expect(brief.primaryAction, isNot(contains('eksik temel adımı')));
    });

    test('dryness alone gets a moisture plan, not a sensitivity plan', () {
      final checkIn = initialCheckIn().copyWith(
        concerns: const [SkinConcern.kuruluk],
      );
      final plan = buildWeeklyFocusPlan(
        audit: buildRoutineAudit(const [_cream], const [_routine], checkIn),
        checkIn: checkIn,
        weeklyInsight: _weekWithDays(1),
        progressEntries: const [],
      );
      expect(plan.title, 'Nem haftası');
      expect(plan.summary, isNot(contains('sakinleştir')));
    });
  });

  test('a step without a product is not reported as missing', () {
    const cleanser = CatalogProduct(
      id: 'k81-cleanser',
      brand: 'Örnek Marka',
      name: 'Örnek Temizleyici',
      category: ProductCategory.cleanser,
      active: '',
      usage: RoutineTime.both,
      rank: 900,
      score: 0,
      reviewCount: 0,
      priceLabel: '',
      sourceName: 'Senin girdiğin bilgi',
      shade: '#F4C7CF',
      tags: [],
      concerns: [],
      labelsFromSource: true,
    );
    final insight = buildProductCompatibilityInsight(
      product: cleanser,
      ownedProducts: const [_cream],
      routines: const [_routine],
      checkIn: initialCheckIn(),
      cycleStatus: neutralCycleStatus(trackingEnabled: false),
    );
    final notes = insight.routineNotes.join(' ');
    expect(notes, isNot(contains('Temizleyici adımı yok')));
    expect(notes, contains('bir ürüne bağlı adım yok'));
    expect(notes, contains('Ürüne bağlanmamış adımlar'));
  });

  test('an outside source names the product, not its shelf labels', () {
    final c = LumaController();
    final shelf = c.catalogFromProduct(
      _cream.copyWith(sourceName: 'Open Beauty Facts'),
    );
    expect(shelf.sourceName, 'Open Beauty Facts');
    expect(shelf.labelsFromSource, isFalse);
  });

  group('V1 hides empty sections for features it does not offer', () {
    test('data vault omits photo and coach rows when none are stored', () {
      final vault = buildDataVaultSummary(
        products: const [_cream],
        routines: const [_routine],
        progressEntries: const [],
        completedSteps: const {},
        wishlistIds: const {},
        chatMessages: const [],
      );
      final labels = vault.sections.map((s) => s.label);
      expect(labels, isNot(contains('Fotoğraflı ilerleme')));
      expect(labels, contains('İstek listesi'));
      expect(labels, isNot(contains('İstek listesi ve Koç geçmişi')));
      expect(vault.privacyNote, isNot(contains('fotoğraf')));
    });

    testWidgets('progress page hides the trend card with no entries', (
      tester,
    ) async {
      final c = LumaController()
        ..products = []
        ..routines = [];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: const MaterialApp(home: Scaffold(body: ProgressPage())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ProgressTrendCard), findsNothing);
    });

    testWidgets('coach card says "check" when no rule matched', (tester) async {
      final c = LumaController()
        ..products = [_cream]
        ..routines = [_routine];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AiCoachCardDeck(controller: c),
              ),
            ),
          ),
        ),
      );
      if (c.routineAudit.cautions.isEmpty) {
        expect(find.text('Kombinasyon kontrolü'), findsOneWidget);
        expect(find.textContaining('güvenlik garantisi değildir'), findsOne);
      } else {
        expect(find.text('Dikkat notu'), findsOneWidget);
      }
      expect(find.text('Riskli kombinasyon'), findsNothing);
    });
  });

  testWidgets('routine colour choices are in Turkish', (tester) async {
    tester.view.physicalSize = const Size(900, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = LumaController()..products = [];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [lumaControllerProvider.overrideWith((ref) => c)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => FilledButton(
                onPressed: () => showRoutineEditorSheet(context, ref),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Aç'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Pembe'), findsOneWidget);
    expect(find.text('Yeşil'), findsOneWidget);
    expect(find.text('Rose'), findsNothing);
    expect(find.text('Sage'), findsNothing);
  });

  testWidgets('the app uses Turkish system texts', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: LumaApp()));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Navigator).first);
    expect(Localizations.localeOf(context).languageCode, 'tr');
    expect(
      MaterialLocalizations.of(context).datePickerHelpText,
      isNot('Select date'),
    );
  });
}
