import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/reminder_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K7 · First use, Today, K7 notes and accessibility. Synthetic data only; no
/// network, no notification plugin calls (the reminder service is faked).

class _FakeReminderService extends ReminderService {
  _FakeReminderService({this.granted = true, this.fail = false});

  final bool granted;
  final bool fail;
  int scheduled = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<bool> requestPermissions() async => granted;

  @override
  Future<bool> scheduleDaily(ReminderSettings settings) async {
    if (fail) throw StateError('synthetic failure');
    if (!granted) return super.scheduleDaily(settings);
    scheduled += 1;
    return true;
  }
}

const _imageUrl = 'https://images.example.invalid/synthetic/front.400.jpg';

CatalogProduct _product({
  String id = 'k7-synthetic',
  String active = 'retinol',
  bool labelsFromSource = false,
  List<SkinConcern> concerns = const [SkinConcern.sivilce],
  String? imageUrl = _imageUrl,
}) {
  return CatalogProduct(
    id: id,
    brand: 'Örnek Marka',
    name: 'Test Serumu',
    category: ProductCategory.serum,
    active: active,
    usage: RoutineTime.night,
    rank: 900,
    score: 0,
    reviewCount: 0,
    priceLabel: '',
    sourceName: labelsFromSource ? 'Open Beauty Facts' : 'Luma listesi',
    imageUrl: imageUrl,
    shade: '#F4C7CF',
    tags: const ['test'],
    concerns: concerns,
    labelsFromSource: labelsFromSource,
  );
}

Product _shelfProduct(String id) => Product(
  id: id,
  name: 'Sentetik Krem',
  brand: 'Örnek',
  category: ProductCategory.moisturizer,
  active: '',
  usage: RoutineTime.both,
  isFavorite: false,
  isRunningLow: false,
  shade: '#F4C7CF',
);

Routine _routine(String id, String title, List<RoutineStep> steps,
    {List<RoutineDay> days = RoutineDay.values}) => Routine(
  id: id,
  title: title,
  time: RoutineTime.night,
  tone: RoutineTone.rose,
  scheduleDays: days,
  steps: steps,
);

Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _host(LumaController c, Widget child, {double textScale = 1}) {
  return ProviderScope(
    overrides: [lumaControllerProvider.overrideWith((ref) => c)],
    child: MaterialApp(
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: inner!,
      ),
      home: child,
    ),
  );
}

Widget _sheetOpener(void Function(BuildContext, WidgetRef) open) {
  return Scaffold(
    body: Consumer(
      builder: (context, ref, _) => FilledButton(
        onPressed: () => open(context, ref),
        child: const Text('Aç'),
      ),
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('product images load only on request', () {
    test('remote images are off in V1', () {
      expect(AppEdition.remoteProductImagesEnabled, isFalse);
    });

    testWidgets('thumbnail shows a labelled placeholder, not the image', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProductThumb(
              imageUrl: _imageUrl,
              shade: '#F4C7CF',
              size: 180,
              brand: 'Örnek Marka',
              name: 'Test Serumu',
            ),
          ),
        ),
      );
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.text('Görsel yüklenmedi'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('görsel yerine Luma çizimi')),
          findsOneWidget);
    });

    testWidgets('detail sheet loads the image only after "Görseli yükle"', (
      tester,
    ) async {
      _view(tester, const Size(900, 4000));
      final c = LumaController();
      final product = _product(labelsFromSource: true);
      await tester.pumpWidget(
        _host(
          c,
          _sheetOpener((ctx, ref) => showProductDetailSheet(ctx, ref, product)),
        ),
      );
      await tester.tap(find.text('Aç'));
      await _pumpUi(tester);
      expect(find.byType(CachedNetworkImage), findsNothing);

      await tester.tap(find.text('Görseli yükle'));
      await _pumpUi(tester);
      expect(find.byType(CachedNetworkImage), findsOneWidget);
      expect(find.text('Görseli yükle'), findsNothing);
    });

    testWidgets('catalog card shows no image or image-quality badge', (
      tester,
    ) async {
      final c = LumaController();
      await tester.pumpWidget(
        _host(
          c,
          Scaffold(
            body: SizedBox(
              width: 220,
              height: 430,
              child: CatalogProductCard(product: _product()),
            ),
          ),
        ),
      );
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.byType(ProductImageQualityBadge), findsNothing);
    });
  });

  group('unverified labels are marked and not used', () {
    test('only source labels count as trusted', () {
      final bundled = _product();
      final fromSource = _product(labelsFromSource: true);
      expect(bundled.hasTrustedActive, isFalse);
      expect(bundled.hasTrustedCategory, isFalse);
      expect(fromSource.hasTrustedActive, isTrue);
      expect(fromSource.hasTrustedCategory, isTrue);
      final restored = CatalogProduct.fromJson(fromSource.toJson());
      expect(restored.labelsFromSource, isTrue);
      final legacy = fromSource.toJson()..remove('labelsFromSource');
      expect(CatalogProduct.fromJson(legacy).labelsFromSource, isFalse);
    });

    test('insight makes no safety or fit claim from unverified labels', () {
      final checkIn = initialCheckIn().copyWith(
        concerns: const [SkinConcern.hassasiyet, SkinConcern.sivilce],
      );
      final insight = buildProductCompatibilityInsight(
        product: _product(),
        ownedProducts: demoProducts,
        routines: demoRoutines,
        checkIn: checkIn,
        cycleStatus: neutralCycleStatus(trackingEnabled: false),
      );
      final text = [
        insight.title,
        insight.summary,
        ...insight.positives,
        ...insight.cautions,
        ...insight.routineNotes,
      ].join(' ');
      expect(insight.title, 'Etiketler doğrulanmamış');
      expect(text, contains('doğrulanmamış'));
      expect(insight.purchasePriority, isNot(PurchasePriority.caution));
      expect(text, isNot(contains('Hassasiyet işaretli')));
      expect(text, isNot(contains('Sivilce')));
    });

    testWidgets('detail sheet labels unverified fields and hides analysis', (
      tester,
    ) async {
      _view(tester, const Size(900, 4000));
      final c = LumaController();
      final product = _product();
      await tester.pumpWidget(
        _host(
          c,
          _sheetOpener((ctx, ref) => showProductDetailSheet(ctx, ref, product)),
        ),
      );
      await tester.tap(find.text('Aç'));
      await _pumpUi(tester);
      expect(find.text('Etiketler doğrulanmamış'), findsWidgets);
      // Shown in the fact lines and again in the insight panel's facts.
      expect(find.textContaining('Kategori (doğrulanmamış)', findRichText: true),
          findsWidgets);
      expect(
        find.textContaining('İçerik notu (doğrulanmamış)', findRichText: true),
        findsWidgets,
      );
      expect(find.text('İçeriği Luma ile yorumla'), findsNothing);
    });

    testWidgets('catalog card marks an unverified category', (tester) async {
      final c = LumaController();
      await tester.pumpWidget(
        _host(
          c,
          Scaffold(
            body: SizedBox(
              width: 220,
              height: 430,
              child: CatalogProductCard(product: _product()),
            ),
          ),
        ),
      );
      expect(find.textContaining('doğrulanmamış'), findsWidgets);
    });
  });

  group('first use', () {
    testWidgets('onboarding asks for a name without suggesting one', (
      tester,
    ) async {
      _view(tester, const Size(393, 852));
      final c = LumaController();
      await tester.pumpWidget(_host(c, const OnboardingPage()));
      await _pumpUi(tester);
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.decoration?.hintText, isNull);
      expect(
        field.decoration?.labelText,
        'Sana nasıl hitap edelim? (isteğe bağlı)',
      );
      expect(find.text('Örnek Kullanıcı'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty start shows two first steps and the optional demo', (
      tester,
    ) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController()
        ..products = []
        ..routines = [];
      await tester.pumpWidget(_host(c, const Scaffold(body: TodayPage())));
      await _pumpUi(tester);
      expect(find.text('Boş başlıyorsun'), findsOneWidget);
      expect(find.text('Kendi ürününü ekle'), findsOneWidget);
      expect(find.text('Rutin oluştur'), findsWidgets);
      expect(find.text('Demo verisini yükle (isteğe bağlı)'), findsOneWidget);
      expect(find.bySemanticsLabel('İlk ürününü ekle: yapılmadı'),
          findsOneWidget);
      expect(find.text('Henüz rutin yok'), findsOneWidget);
    });

    testWidgets('after the first product only the routine step is left', (
      tester,
    ) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController()
        ..products = [_shelfProduct('p1')]
        ..routines = [];
      await tester.pumpWidget(_host(c, const Scaffold(body: TodayPage())));
      await _pumpUi(tester);
      expect(find.text('İlk adımlar'), findsOneWidget);
      expect(find.text('Kendi ürününü ekle'), findsNothing);
      expect(find.bySemanticsLabel('İlk ürününü ekle: tamamlandı'),
          findsOneWidget);
      expect(find.text('Demo verisini yükle (isteğe bağlı)'), findsNothing);
    });

    testWidgets('first-steps card is gone once both exist', (tester) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController()
        ..products = [_shelfProduct('p1')]
        ..routines = [
          _routine('r1', 'Akşam', const [RoutineStep(id: 's1', label: 'Temizle')]),
        ];
      await tester.pumpWidget(_host(c, const Scaffold(body: TodayPage())));
      await _pumpUi(tester);
      expect(find.text('İlk adımlar'), findsNothing);
      expect(find.text('Boş başlıyorsun'), findsNothing);
    });
  });

  group('Today puts the routine first', () {
    testWidgets('routine section comes before the coach and summaries', (
      tester,
    ) async {
      _view(tester, const Size(393, 6000));
      final c = LumaController()..loadDemoData();
      await tester.pumpWidget(_host(c, const Scaffold(body: TodayPage())));
      await _pumpUi(tester);
      final routineY = tester.getTopLeft(find.text('Bugünkü rutin')).dy;
      expect(routineY, lessThan(tester.getTopLeft(find.byType(DailyCoachCard)).dy));
      expect(
        routineY,
        lessThan(tester.getTopLeft(find.byType(WeeklyInsightCard)).dy),
      );
      expect(
        routineY,
        lessThan(tester.getTopLeft(find.text('Bugün yüzün nasıl?')).dy),
      );
    });

    testWidgets('no routine today points to the real planner', (tester) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController()
        ..products = [_shelfProduct('p1')]
        ..routines = [
          _routine(
            'r1',
            'Akşam',
            const [RoutineStep(id: 's1', label: 'Temizle')],
            days: const [],
          ),
        ];
      await tester.pumpWidget(_host(c, const Scaffold(body: TodayPage())));
      await _pumpUi(tester);
      expect(find.text('Bugün planlı rutin yok'), findsOneWidget);
      expect(find.textContaining('Plan sekmesi'), findsNothing);
      await tester.tap(find.text('Rutin planını aç'));
      await _pumpUi(tester);
      expect(find.byType(PlannerPage), findsOneWidget);
    });

    testWidgets('empty day shows "–" and is read as "no planned step"', (
      tester,
    ) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController()
        ..products = []
        ..routines = [];
      await tester.pumpWidget(_host(c, const Scaffold(body: TodayPage())));
      await _pumpUi(tester);
      final bubble = tester.widget<ScoreBubble>(
        find.descendant(
          of: find.byType(ProgressHero),
          matching: find.byType(ScoreBubble),
        ),
      );
      expect(bubble.label, '–');
      expect(bubble.semanticLabel, 'Bugün için planlı adım yok');
    });
  });

  group('reminders are never shown as on without permission', () {
    test('denied permission turns reminders off with a clear message', () async {
      final service = _FakeReminderService(granted: false);
      final c = LumaController(reminderService: service);
      await c.updateReminderSettings(
        c.reminderSettings.copyWith(isEnabled: true),
      );
      expect(c.reminderSettings.isEnabled, isFalse);
      expect(c.reminderError, LumaController.reminderPermissionDeniedMessage);
      expect(service.scheduled, 0);
    });

    test('a scheduling error turns reminders off; no raw error text', () async {
      final c = LumaController(
        reminderService: _FakeReminderService(fail: true),
      );
      await c.updateReminderSettings(
        c.reminderSettings.copyWith(isEnabled: true),
      );
      expect(c.reminderSettings.isEnabled, isFalse);
      expect(c.reminderError, LumaController.reminderFailedMessage);
      expect(c.reminderError, isNot(contains('StateError')));
    });

    test('granted permission keeps reminders on', () async {
      final service = _FakeReminderService();
      final c = LumaController(reminderService: service);
      await c.updateReminderSettings(
        c.reminderSettings.copyWith(isEnabled: true),
      );
      expect(c.reminderSettings.isEnabled, isTrue);
      expect(c.reminderError, isNull);
      expect(service.scheduled, 1);
    });
  });

  group('product deletion names linked routine steps', () {
    final product = _shelfProduct('p1');

    test('no links: says so', () {
      final message = productDeletionMessage(product, const []);
      expect(message, contains('"Örnek Sentetik Krem"'));
      expect(message, contains('hiçbir rutin adımına bağlı değil'));
      expect(message, contains('Geçmiş işaretlemelerin korunur'));
    });

    test('links are listed and capped at five', () {
      final routines = [
        _routine('r1', 'Akşam', [
          for (var i = 0; i < 7; i++)
            RoutineStep(id: 's$i', label: 'Adım $i', productId: 'p1'),
          const RoutineStep(id: 'other', label: 'Başka', productId: 'p2'),
        ]),
      ];
      final links = stepsLinkedToProduct('p1', routines);
      expect(links, hasLength(7));
      final message = productDeletionMessage(product, links);
      expect(message, contains('7 rutin adımı bu ürüne bağlı'));
      expect(message, contains('• Akşam: Adım 0'));
      expect(message, isNot(contains('Adım 5')));
      expect(message, contains('ve 2 adım daha'));
      expect(message, isNot(contains('Başka')));
    });

    test('deleting unlinks steps but keeps them', () {
      final c = LumaController()
        ..products = [product]
        ..routines = [
          _routine('r1', 'Akşam', const [
            RoutineStep(id: 's1', label: 'Nemlendir', productId: 'p1'),
          ]),
        ];
      c.removeProduct('p1');
      expect(c.products, isEmpty);
      expect(c.routines.single.steps.single.label, 'Nemlendir');
      expect(c.routines.single.steps.single.productId, isNull);
    });
  });

  group('undated legacy entry', () {
    DailyCheckIn undated() => initialCheckIn().copyWith(
      date: '',
      skinScore: 4,
      waterGlasses: 6,
      note: 'Sentetik not',
    );

    test('summary lists only what was entered', () {
      final lines = checkInSummaryLines(undated());
      expect(lines, contains('Cilt puanı (senin girdiğin): 4/5'));
      expect(lines, contains('Su: 6 bardak'));
      expect(lines, contains('Not: Sentetik not'));
      expect(lines.any((l) => l.startsWith('Uyku')), isFalse);
      expect(lines.any((l) => l.startsWith('Ruh hali')), isFalse);
      expect(checkInSummaryLines(initialCheckIn()), isEmpty);
    });

    testWidgets('card shows the entry without a date and deletes on confirm', (
      tester,
    ) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController()..undatedCheckIn = undated();
      await tester.pumpWidget(
        _host(
          c,
          Scaffold(
            body: Consumer(
              builder: (context, ref, _) => UndatedCheckInCard(
                controller: ref.watch(lumaControllerProvider),
              ),
            ),
          ),
        ),
      );
      await _pumpUi(tester);
      expect(find.text('Tarihi bilinmeyen eski kayıt'), findsOneWidget);
      expect(find.text('• Su: 6 bardak'), findsOneWidget);
      expect(find.textContaining(RegExp(r'\d{4}-\d{2}-\d{2}')), findsNothing);

      await tester.tap(find.text('Bu kaydı sil'));
      await _pumpUi(tester);
      expect(find.text('Eski kayıt silinsin mi?'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await _pumpUi(tester);
      expect(c.undatedCheckIn, isNotNull);

      await tester.tap(find.text('Bu kaydı sil'));
      await _pumpUi(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await _pumpUi(tester);
      expect(c.undatedCheckIn, isNull);
      expect(find.text('Tarihi bilinmeyen eski kayıt'), findsNothing);
    });
  });

  group('weekly numbers say what they cover', () {
    test('rate is over recorded days; excluded days are named', () {
      const insight = WeeklyInsight(
        completionRate: .5,
        streakDays: 1,
        bestDayLabel: '',
        mostCommonConcern: null,
        suggestedFocus: '',
        summary: '',
        recordedRoutineDays: 3,
        noRecordDays: 2,
        unknownPlanDays: 1,
        observationDays: 4,
      );
      final text = weeklyCoverageText(insight);
      expect(text, contains('yalnız kayıt girilen 3 günü'));
      expect(text, contains('2 planlı günde kayıt yok'));
      expect(text, contains('1 günün planı bilinmiyor'));
      expect(text, contains('kayıt girdiğin 4 güne'));
    });

    test('no marks: no rate is claimed', () {
      const insight = WeeklyInsight(
        completionRate: 0,
        streakDays: 0,
        bestDayLabel: '',
        mostCommonConcern: null,
        suggestedFocus: '',
        summary: '',
        routineHasData: false,
      );
      expect(weeklyCoverageText(insight), contains('oran hesaplanmadı'));
    });

    test('self-report note makes no medical or causal claim', () {
      expect(selfReportedDataNote, contains('senin işaretlediğin'));
      expect(selfReportedDataNote, contains('tıbbi sonuç'));
      expect(selfReportedDataNote, contains('neden-sonuç'));
    });

    testWidgets('weekly card shows coverage and the note', (tester) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController()..loadDemoData();
      await tester.pumpWidget(
        _host(c, Scaffold(body: WeeklyInsightCard(insight: c.weeklyInsight))),
      );
      await _pumpUi(tester);
      expect(find.byKey(const ValueKey('weekly-coverage')), findsOneWidget);
      expect(find.text(selfReportedDataNote), findsOneWidget);
    });
  });

  group('wording follows what is available', () {
    testWidgets('barcode card does not promise a camera scan', (tester) async {
      final c = LumaController();
      await tester.pumpWidget(
        _host(c, Scaffold(body: BarcodeQuickAddCard(controller: c))),
      );
      await _pumpUi(tester);
      expect(AppEdition.cameraBarcodeEnabled, isFalse);
      expect(find.text('Barkodla ürün bul'), findsOneWidget);
      expect(find.byTooltip('Barkod numarasıyla ürün bul'), findsOneWidget);
      expect(find.textContaining('Barkod tara'), findsNothing);
    });

    testWidgets('templates show no paid-plan badge', (tester) async {
      final c = LumaController();
      await tester.pumpWidget(
        _host(c, Scaffold(body: RoutineTemplateGallery(controller: c))),
      );
      await _pumpUi(tester);
      expect(find.text('Plus'), findsNothing);
    });
  });

  group('accessibility', () {
    testWidgets('icon-only buttons have spoken labels', (tester) async {
      _view(tester, const Size(393, 1600));
      final c = LumaController();
      await tester.pumpWidget(
        _host(
          c,
          Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  StepperRow(
                    icon: Icons.water_drop_outlined,
                    label: 'Su',
                    value: '0',
                    onMinus: () {},
                    onPlus: () {},
                  ),
                  SizedBox(
                    width: 220,
                    height: 430,
                    child: CatalogProductCard(product: _product()),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await _pumpUi(tester);
      expect(find.byTooltip('Su azalt'), findsOneWidget);
      expect(find.byTooltip('Su artır'), findsOneWidget);
      for (final tip in ['İstek listesi', 'Dolaba ekle', 'Ürün detayları']) {
        final size = tester.getSize(find.byTooltip(tip));
        expect(size.width, greaterThanOrEqualTo(44), reason: tip);
        expect(size.height, greaterThanOrEqualTo(44), reason: tip);
      }
    });

    for (final scale in [1.5, 2.0]) {
      testWidgets('Today has no overflow at text scale $scale', (tester) async {
        _view(tester, const Size(393, 852));
        final c = LumaController()..loadDemoData();
        await tester.pumpWidget(
          _host(c, const Scaffold(body: TodayPage()), textScale: scale),
        );
        await _pumpUi(tester);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await _pumpUi(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('onboarding has no overflow at text scale $scale', (
        tester,
      ) async {
        _view(tester, const Size(393, 852));
        final c = LumaController();
        await tester.pumpWidget(
          _host(c, const OnboardingPage(), textScale: scale),
        );
        await _pumpUi(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('product detail has no overflow at text scale 2.0', (
      tester,
    ) async {
      _view(tester, const Size(393, 852));
      final c = LumaController();
      final product = _product();
      await tester.pumpWidget(
        _host(
          c,
          _sheetOpener((ctx, ref) => showProductDetailSheet(ctx, ref, product)),
          textScale: 2,
        ),
      );
      await tester.tap(find.text('Aç'));
      await _pumpUi(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
