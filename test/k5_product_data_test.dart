import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:luma_flutter/data/sample_products.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K5 · Product data accuracy: optional, user-verified opening date and PAO.
/// Synthetic products only.
const _key = 'luma_flutter_state_v1';

class _MemoryKeyStore implements BoxKeyStore {
  List<int>? value;

  @override
  Future<List<int>?> read() async => value;

  @override
  Future<void> write(List<int> key) async => value = List<int>.from(key);
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 100));

final _now = DateTime(2026, 6, 15, 10);

LumaController _controller() => LumaController(clock: () => _now);

Product _addManual(
  LumaController c, {
  String active = '',
  String? openedAt,
  int? pao,
}) {
  c.addManualProduct(
    name: 'SentetikKrem',
    brand: 'Test',
    category: ProductCategory.moisturizer,
    usage: RoutineTime.night,
    active: active,
    openedAt: openedAt,
    paoMonths: pao,
  );
  return c.products.first;
}

Map<String, dynamic> _legacyProductJson({
  required String id,
  String? catalogId,
  String? active,
  Object? openedAt = '2025-01-01',
  int? pao = 6,
}) => {
  'id': id,
  'catalogId': catalogId,
  'name': 'Eski Ürün',
  'brand': 'Test',
  'category': 'serum',
  'active': ?active,
  'usage': 'night',
  'isFavorite': false,
  'isRunningLow': false,
  'openedAt': openedAt,
  'periodAfterOpeningMonths': pao,
  'shade': '#F4C7CF',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('new products', () {
    test('a manual product without values stays unknown', () {
      final c = _controller();
      final p = _addManual(c);
      expect(p.openedAt, isNull);
      expect(p.periodAfterOpeningMonths, isNull);
      expect(p.active, isEmpty, reason: 'no invented "Nazik formül"');
      expect(c.paoDaysLeft(p), isNull);
      expect(shelfLifeLabel(c, p), 'Açılış: Bilinmiyor · PAO: Bilinmiyor');
    });

    test('values entered when adding are kept and count as confirmed', () {
      final c = _controller();
      final p = _addManual(c, active: 'niacinamide', openedAt: '2026-06-01', pao: 6);
      expect(p.active, 'niacinamide');
      expect(p.openedAtVerified, isTrue);
      expect(p.paoVerified, isTrue);
      expect(c.paoDaysLeft(p), 169);
      expect(shelfLifeLabel(c, p), 'PAO: 169 gün kaldı');
    });

    test('invalid entries are ignored, not guessed', () {
      final c = _controller();
      final p = _addManual(c, openedAt: '2026-02-31', pao: 0);
      expect(p.openedAt, isNull);
      expect(p.periodAfterOpeningMonths, isNull);
    });

    test('a catalog product is not assumed opened today and has no PAO', () {
      final c = _controller();
      c.addCatalogProduct(bundledSampleProducts.first);
      final p = c.products.first;
      expect(p.openedAt, isNull);
      expect(p.periodAfterOpeningMonths, isNull);
      expect(c.paoDaysLeft(p), isNull);
    });
  });

  group('editing and clearing', () {
    test('two quick adds get different ids; editing one leaves the other', () {
      final c = _controller();
      final a = _addManual(c, pao: 6).id;
      final b = _addManual(c, pao: 6).id;
      expect(a, isNot(b));
      c.setProductPao(b, null);
      expect(
        c.products.firstWhere((p) => p.id == a).periodAfterOpeningMonths,
        6,
      );
    });

    test('opening date and PAO can be set and cleared', () {
      final c = _controller();
      final id = _addManual(c).id;
      c.setProductOpenedAt(id, '2026-01-10');
      c.setProductPao(id, 3);
      var p = c.products.first;
      expect(p.hasVerifiedShelfLife, isTrue);
      expect(c.paoDaysLeft(p), lessThan(0));
      expect(shelfLifeLabel(c, p), 'PAO süresi geçti');

      c.setProductPao(id, null);
      p = c.products.first;
      expect(p.periodAfterOpeningMonths, isNull);
      expect(p.paoVerified, isFalse);
      expect(c.paoDaysLeft(p), isNull);

      c.setProductOpenedAt(id, null);
      p = c.products.first;
      expect(p.openedAt, isNull);
      expect(p.openedAtVerified, isFalse);
    });

    test('invalid edits change nothing', () {
      final c = _controller();
      final id = _addManual(c, openedAt: '2026-06-01', pao: 12).id;
      c.setProductOpenedAt(id, 'dün');
      c.setProductPao(id, 0);
      c.setProductPao(id, 99);
      final p = c.products.first;
      expect(p.openedAt, '2026-06-01');
      expect(p.periodAfterOpeningMonths, 12);
    });

    test('product edits leave routines, history and marks unchanged', () {
      final c = _controller();
      final id = _addManual(c).id;
      c.saveRoutine(
        Routine(
          id: 'r1',
          title: 'Gece',
          time: RoutineTime.night,
          tone: RoutineTone.sage,
          scheduleDays: RoutineDay.values,
          steps: [RoutineStep(id: 's1', label: 'Krem', productId: id)],
        ),
      );
      c.toggleRoutineStep('r1', 's1');
      final routines = jsonEncode(c.routines.map((r) => r.toJson()).toList());
      final history = jsonEncode(
        c.routineHistory.map((v) => v.toJson()).toList(),
      );
      final marks = Map<String, bool>.from(c.completedSteps);

      c.setProductOpenedAt(id, '2026-06-01');
      c.setProductPao(id, 6);
      c.setProductPao(id, null);
      c.confirmProductShelfLife(id);

      expect(jsonEncode(c.routines.map((r) => r.toJson()).toList()), routines);
      expect(
        jsonEncode(c.routineHistory.map((v) => v.toJson()).toList()),
        history,
      );
      expect(c.completedSteps, marks);
      expect(c.routines.single.steps.single.productId, id);
    });
  });

  group('older values', () {
    test('kept but unverified; no definite expiry until confirmed', () {
      final c = _controller();
      final legacy = Product.fromJson(
        _legacyProductJson(id: 'manual-1', active: 'retinol'),
      );
      expect(legacy.openedAt, '2025-01-01');
      expect(legacy.periodAfterOpeningMonths, 6);
      expect(legacy.openedAtVerified, isFalse);
      expect(legacy.paoVerified, isFalse);
      c.products = [legacy];
      expect(c.paoDaysLeft(legacy), isNull, reason: 'expired but unverified');
      expect(shelfLifeLabel(c, legacy), contains('doğrulanmadı'));
      expect(shelfLifeLabel(c, legacy), isNot(contains('geçti')));

      c.confirmProductShelfLife('manual-1');
      final confirmed = c.products.single;
      expect(confirmed.hasVerifiedShelfLife, isTrue);
      expect(shelfLifeLabel(c, confirmed), 'PAO süresi geçti');
    });

    test('an unreadable old date is kept as stored and treated as unknown', () {
      final c = _controller();
      final legacy = Product.fromJson(
        _legacyProductJson(id: 'manual-2', openedAt: '01.02.2025'),
      );
      expect(legacy.openedAt, '01.02.2025');
      c.products = [legacy];
      c.confirmProductShelfLife('manual-2');
      final p = c.products.single;
      expect(p.openedAtVerified, isFalse);
      expect(p.paoVerified, isTrue);
      expect(c.paoDaysLeft(p), isNull);
      expect(shelfLifeLabel(c, p), startsWith('Açılış: Bilinmiyor · PAO: 6 ay'));
    });
  });

  group('saved record: migration and reopen', () {
    late Directory root;
    late _MemoryKeyStore keys;

    setUp(() {
      root = Directory.systemTemp.createTempSync('luma_k5_test');
      Directory('${root.path}/secure').createSync();
      Directory('${root.path}/legacy').createSync();
      keys = _MemoryKeyStore();
    });

    tearDown(() async {
      await Hive.close();
      LumaStorage.status = StorageStatus.ready;
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    Future<void> open() async {
      expect(
        await LumaStorage.open(
          secureDir: '${root.path}/secure',
          legacyDir: '${root.path}/legacy',
          keyStore: keys,
        ),
        StorageStatus.ready,
      );
    }

    Map<String, dynamic> saved() =>
        jsonDecode(LumaStorage.box!.get(_key) as String) as Map<String, dynamic>;

    test('old products migrate: values kept unverified, placeholder removed',
        () async {
      await open();
      await LumaStorage.box!.put(
        _key,
        jsonEncode({
          'schemaVersion': 3,
          'products': [
            _legacyProductJson(id: 'manual-a', active: 'Nazik formül'),
            _legacyProductJson(
              id: 'shelf-x',
              catalogId: 'x',
              active: 'Nazik formül',
            ),
            _legacyProductJson(id: 'manual-b', active: 'kendi notum'),
            _legacyProductJson(id: 'manual-c', openedAt: null, pao: null),
          ],
          'routines': <Object>[],
        }),
      );
      final c = _controller();
      await c.hydrate();
      expect(c.needsRecovery, isFalse);
      final byId = {for (final p in c.products) p.id: p};
      expect(byId['manual-a']!.active, isEmpty);
      expect(byId['shelf-x']!.active, 'Nazik formül', reason: 'catalog text');
      expect(byId['manual-b']!.active, 'kendi notum');
      expect(byId['manual-c']!.active, isEmpty, reason: 'missing → empty');
      expect(byId['manual-a']!.openedAt, '2025-01-01');
      expect(byId['manual-a']!.periodAfterOpeningMonths, 6);
      expect(byId['manual-a']!.openedAtVerified, isFalse);
      expect(byId['manual-c']!.openedAt, isNull);
      for (final p in c.products) {
        expect(c.paoDaysLeft(p), isNull);
      }

      c.confirmProductShelfLife('manual-b');
      await _settle();
      final record = saved();
      expect(record['schemaVersion'], LumaController.dataSchemaVersion);
      final stored = {
        for (final p in record['products'] as List) (p as Map)['id']: p,
      };
      expect(stored['manual-a']!['openedAtVerified'], isFalse);
      expect(stored['manual-b']!['paoVerified'], isTrue);
    });

    test('confirmed and cleared values survive reopening', () async {
      await open();
      final c = _controller();
      final keep = _addManual(c, openedAt: '2026-06-01', pao: 12).id;
      c.addManualProduct(
        name: 'İkinci',
        brand: 'Test',
        category: ProductCategory.serum,
        usage: RoutineTime.morning,
        active: '',
        openedAt: '2026-05-01',
        paoMonths: 6,
      );
      final cleared = c.products.first.id;
      c.setProductPao(cleared, null);
      await _settle();
      await LumaStorage.box!.flush();
      await Hive.close();
      await open();

      final again = _controller();
      await again.hydrate();
      final byId = {for (final p in again.products) p.id: p};
      expect(byId[keep]!.hasVerifiedShelfLife, isTrue);
      expect(again.paoDaysLeft(byId[keep]!), isNotNull);
      expect(byId[cleared]!.periodAfterOpeningMonths, isNull);
      expect(byId[cleared]!.openedAt, '2026-05-01');
      expect(byId[cleared]!.openedAtVerified, isTrue);
    });
  });

  group('screens', () {
    Future<void> pumpUi(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('shelf card shows unknown values and edits through the sheet', (
      tester,
    ) async {
      final c = _controller();
      final p = _addManual(c);
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => ShelfProductCard(
                  product: ref.watch(lumaControllerProvider).products.first,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Açılış: Bilinmiyor · PAO: Bilinmiyor'), findsOneWidget);
      expect(find.byTooltip('Açılışı 1 hafta geri al'), findsNothing);
      expect(find.byTooltip('PAO artır'), findsNothing);

      await tester.tap(find.byTooltip('Açılış ve PAO'));
      await pumpUi(tester);
      expect(find.text('PAO: Bilinmiyor'), findsOneWidget);
      await tester.tap(find.text('6 ay'));
      await pumpUi(tester);
      expect(c.products.first.periodAfterOpeningMonths, 6);
      expect(c.products.first.paoVerified, isTrue);
      await tester.tap(find.text('PAO’yu temizle'));
      await pumpUi(tester);
      expect(c.products.first.periodAfterOpeningMonths, isNull);
      expect(c.products.first.id, p.id);
    });

    testWidgets('unverified old values offer a confirm step', (tester) async {
      final c = _controller()
        ..products = [
          Product.fromJson(_legacyProductJson(id: 'manual-1', active: 'x')),
        ];
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () =>
                      showProductShelfLifeSheet(context, 'manual-1'),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await pumpUi(tester);
      expect(find.text('Doğrulanmadı'), findsNWidgets(2));
      await tester.tap(find.text('Bu değerler doğru'));
      await pumpUi(tester);
      expect(c.products.single.hasVerifiedShelfLife, isTrue);
      expect(find.text('Bu değerler doğru'), findsNothing);
    });

    testWidgets('manual add offers optional PAO defaulting to unknown', (
      tester,
    ) async {
      final c = _controller();
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => showManualProductSheet(context, ref),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('PAO (isteğe bağlı)'), findsOneWidget);
      expect(find.text('Açılış tarihi: Bilinmiyor'), findsOneWidget);
      await tester.ensureVisible(find.text('Dolaba ekle'));
      await tester.tap(find.text('Dolaba ekle'));
      await tester.pumpAndSettle();
      final p = c.products.single;
      expect(p.openedAt, isNull);
      expect(p.periodAfterOpeningMonths, isNull);
      expect(p.active, isEmpty);
    });
  });
}
