import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_flutter/data/sample_products.dart';
import 'package:luma_flutter/data/verified_catalog.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/reminder_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// K8 · Release checks found while running the app in the simulator.
/// Synthetic data only; no network.

Product _manual({String? catalogId, String? sourceName}) => Product(
  id: 'k8-manual',
  name: 'Sentetik Krem',
  brand: 'Örnek Marka',
  category: ProductCategory.moisturizer,
  active: 'gliserin',
  usage: RoutineTime.both,
  isFavorite: false,
  isRunningLow: false,
  shade: '#F4C7CF',
  catalogId: catalogId,
  sourceName: sourceName,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('reminders use the device time zone', () {
    setUpAll(tzdata.initializeTimeZones);

    test('chosen zone has the device offset right now', () {
      final now = DateTime.now();
      final location = ReminderService.deviceLocation(now: now);
      expect(
        location.timeZone(now.millisecondsSinceEpoch).offset,
        now.timeZoneOffset,
      );
    });

    test('the choice is stable between calls', () {
      final now = DateTime.now();
      expect(
        ReminderService.deviceLocation(now: now).name,
        ReminderService.deviceLocation(now: now).name,
      );
    });
  });

  group('catalog provenance stays honest on the shelf', () {
    test('a bundled list item keeps its unverified labels', () {
      final bundled = verifiedCatalogProducts.first;
      final c = LumaController();
      final linked = c.catalogFromProduct(_manual(catalogId: bundled.id));
      expect(linked.id, bundled.id);
      expect(linked.labelsFromSource, bundled.labelsFromSource);
      expect(linked.sourceName, bundled.sourceName);
    });

    test('the bundled sample items stay unverified on the shelf', () {
      expect(bundledSampleProducts, hasLength(14));
      final c = LumaController();
      for (final item in bundledSampleProducts) {
        final linked = c.catalogFromProduct(_manual(catalogId: item.id));
        expect(linked.labelsFromSource, isFalse, reason: item.id);
        expect(linked.sourceName, sampleProductSourceName, reason: item.id);
      }
    });

    test('a manual product is labelled as the user\'s own entry', () {
      final c = LumaController();
      final own = c.catalogFromProduct(_manual());
      expect(own.sourceName, 'Senin girdiğin bilgi');
      expect(own.labelsFromSource, isTrue);
    });

    test(
      'an Open Beauty Facts product keeps its source name, not its labels',
      () {
        final c = LumaController();
        final obf = c.catalogFromProduct(
          _manual(catalogId: 'obf-unknown', sourceName: 'Open Beauty Facts'),
        );
        expect(obf.sourceName, 'Open Beauty Facts');
        // K8.1: the source names the product; the category and content note
        // may have been set on the shelf, so they are not credited to it.
        expect(obf.labelsFromSource, isFalse);
      },
    );
  });

  group('shelf product detail', () {
    testWidgets('a manual product on the shelf shows "Dolapta"', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = LumaController()..products = [_manual()];
      final detail = c.catalogFromProduct(c.products.single);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => FilledButton(
                  onPressed: () => showProductDetailSheet(context, ref, detail),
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
      expect(find.text('Dolapta'), findsOneWidget);
      expect(find.text('Dolaba ekle'), findsNothing);

      // The sheet has a visible close button (a downward drag scrolls it).
      await tester.tap(find.byTooltip('Kapat'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Ürün ayrıntısı'), findsNothing);
    });
  });

  group('routine editor', () {
    testWidgets('removing a middle step shows the remaining steps', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = LumaController()..products = [];
      const routine = Routine(
        id: 'k8-routine',
        title: 'Sentetik akşam',
        time: RoutineTime.night,
        tone: RoutineTone.sage,
        scheduleDays: RoutineDay.values,
        steps: [
          RoutineStep(id: 's1', label: 'Adım A'),
          RoutineStep(id: 's2', label: 'Adım B'),
          RoutineStep(id: 's3', label: 'Adım C'),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => FilledButton(
                  onPressed: () =>
                      showRoutineEditorSheet(context, ref, routine: routine),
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
      await tester.tap(find.byTooltip('Adımı kaldır').at(1));
      await tester.pump();
      expect(find.text('Adım A'), findsOneWidget);
      expect(find.text('Adım B'), findsNothing);
      expect(find.text('Adım C'), findsOneWidget);
    });
  });

  group('first-use wording', () {
    testWidgets('onboarding separates local records from catalog search', (
      tester,
    ) async {
      final c = LumaController();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: const MaterialApp(home: OnboardingPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.textContaining('Kişisel kayıtların yalnızca bu cihazda saklanır'),
        findsOneWidget,
      );
      expect(
        find.textContaining('arama sözcüğü Open Beauty Facts'),
        findsOneWidget,
      );
      expect(find.textContaining('her şey bu cihazda'), findsNothing);
    });
  });
}
