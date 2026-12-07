import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:luma_flutter/data/sample_products.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

void main() {
  testWidgets('Luma opens onboarding before the Today dashboard', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: LumaApp()));
    await tester.pumpAndSettle();

    expect(find.text('Luma'), findsOneWidget);
    expect(find.text('Cilt bakım ajandanı kuralım'), findsOneWidget);
    expect(find.text('Devam'), findsOneWidget);
  });

  // K2: camera scanning is off in V1 (AppEdition.cameraBarcodeEnabled).
  testWidgets('barcode entry sheet offers manual entry only in V1', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              return Scaffold(
                body: FilledButton(
                  onPressed: () => showBarcodeScannerSheet(context, ref),
                  child: const Text('Barkod ekle'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Barkod ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Kamerayla barkod tara'), findsNothing);
    expect(find.text('Kamerayı aç'), findsNothing);
    expect(find.text('Barkodu elle gir'), findsWidgets);
  });

  testWidgets('explore page presents release-ready product actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: ExplorePage())),
      ),
    );

    expect(find.text('Bakım merkezi'), findsOneWidget);
    expect(find.text('Barkodla ara'), findsOneWidget);
    expect(find.text('İçerik analizi'), findsOneWidget);
    expect(find.text('Kendi ürününü ekle'), findsOneWidget);
  });

  testWidgets('main onboarding flow unlocks every primary tab', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: LumaApp()));
    await tester.pumpAndSettle();

    expect(find.text('Cilt bakım ajandanı kuralım'), findsOneWidget);

    for (var i = 0; i < 3; i += 1) {
      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Luma’ya başla'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Bugünkü bakım panelin'), findsOneWidget);
    expect(find.text('Luma Koç'), findsOneWidget);
    expect(find.text('Keşfet'), findsOneWidget);
    expect(find.text('İlerleme'), findsOneWidget);

    await tester.tap(find.text('Luma Koç'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.text(
        'Bugünkü bakım planın ve rutin denetimin; sabit kurallara dayalı, cihaz içinde.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Keşfet'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Bakım merkezi'), findsOneWidget);

    await tester.tap(find.text('İlerleme'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      // K7: photos are off in V1, so the subtitle names what is tracked.
      find.text('Rutin istatistiklerin ve kendi girdiğin cilt kayıtları'),
      findsOneWidget,
    );
  });

  testWidgets('today profile button opens settings', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: TodayPage())),
      ),
    );

    await tester.tap(find.byTooltip('Profil ve ayarlar'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Profil ve ayarlar'), findsOneWidget);
    expect(find.text('Cilt tipi'), findsWidgets);
    expect(find.text('Rutin hatırlatmaları'), findsOneWidget);
  });

  testWidgets('legal sheet shows medical, privacy, network and license notes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: FilledButton(
                onPressed: () => showLegalSheet(context),
                child: const Text('Yasal notları aç'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Yasal notları aç'));
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Gizlilik ve kaynak notları'), findsOneWidget);
    expect(find.text('Tıbbi tavsiye değildir'), findsOneWidget);
    expect(find.text('İnternete ne gider?'), findsOneWidget);
    expect(find.text('Veri kaynağı: Open Beauty Facts'), findsOneWidget);
    // K6: no shopping-link section; terms state that Luma sells and suggests nothing.
    expect(find.text('Alışveriş bağlantıları'), findsNothing);
    expect(find.text('Kullanım koşulları özeti'), findsOneWidget);
    expect(find.textContaining('Affiliate'), findsNothing);
    expect(find.textContaining('komisyon'), findsNothing);
  });

  testWidgets('today check-in and routine controls respond to taps', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Cycle tracking is opt-in; enable it explicitly to exercise the cycle controls.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(lumaControllerProvider)
      ..updateProfile(initialUserProfile.copyWith(tracksCycle: true))
      ..loadDemoData();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: TodayPage())),
      ),
    );

    final checkbox = find.byType(CheckboxListTile).first;
    expect(checkbox, findsOneWidget);
    // K7: the routine now sits near the top of Today, so scroll to it
    // instead of using a fixed drag distance.
    await tester.ensureVisible(checkbox);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(checkbox);
    await tester.pump(const Duration(milliseconds: 500));

    final tile = tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile).first,
    );
    expect(tile.value, isTrue);

    final sensitiveChip = find.widgetWithText(ChoiceChip, 'Hassas').first;
    await tester.ensureVisible(sensitiveChip);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(sensitiveChip);
    await tester.pump(const Duration(milliseconds: 200));

    final periodStart = find.text('Bugün başladı');
    await tester.ensureVisible(periodStart);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(periodStart);
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('explore quick actions open manual barcode and product sheets', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: ExplorePage())),
      ),
    );

    await tester.tap(find.text('Barkodla ara'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Barkodu elle gir'), findsOneWidget);
    expect(find.text('Barkod numarası'), findsOneWidget);

    await tester.dragFrom(const Offset(196, 720), const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(
      find.widgetWithText(TextButton, 'Barkod yoksa ürünü elle ekle'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ürünü elle ekle'), findsOneWidget);
    expect(find.text('Marka'), findsOneWidget);
    expect(find.text('Ürün adı'), findsOneWidget);
  });

  testWidgets('ingredient analyzer accepts product active text', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              return Scaffold(
                body: FilledButton(
                  onPressed: () => showAiIngredientScannerSheet(
                    context,
                    ref,
                    initialText: 'Niacinamide, Glycerin',
                  ),
                  child: const Text('Analiz aç'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Analiz aç'));
    await tester.pumpAndSettle();

    expect(find.text('Niacinamide, Glycerin'), findsOneWidget);
    await tester.tap(find.text('İçeriği analiz et'));
    await tester.pumpAndSettle();
    expect(find.text('Tanınan destekleyici terimler'), findsOneWidget);
    expect(find.text('puan'), findsNothing);
  });

  testWidgets('catalog product cards show no decision, priority or rank (K6)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 220,
              height: 430,
              child: CatalogProductCard(product: bundledSampleProducts.first),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Luma kararı'), findsNothing);
    expect(find.text('Alışveriş önceliği'), findsNothing);
    expect(find.textContaining('#'), findsNothing);
    expect(find.byIcon(Icons.shopping_bag_outlined), findsNothing);
    expect(find.text(sampleProductSourceName), findsOneWidget);
    // K7: no image is fetched until the user taps "Görseli yükle".
    expect(find.byType(CachedNetworkImage), findsNothing);
  });

  testWidgets('catalog detail actions update wishlist and shelf state', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: CatalogProductCard(product: bundledSampleProducts.first),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(CatalogProductCard));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Ürün ayrıntısı'), findsOneWidget);

    await tester.dragFrom(const Offset(196, 720), const Offset(0, -180));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('İstek listesi'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Listede'), findsOneWidget);

    await tester.ensureVisible(find.text('Dolaba ekle'));
    await tester.tap(find.text('Dolaba ekle'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Dolapta'), findsOneWidget);
  });

  testWidgets('product insight panel explains how to use the product today', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProductInsightPanel(product: bundledSampleProducts.first),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Bugün nasıl kullanırım?'), findsOneWidget);
    expect(find.text('Rutin zamanı'), findsOneWidget);
    expect(find.text('Denge kuralı'), findsOneWidget);
  });

  testWidgets(
    'AI page honestly describes the local rule engine and offers no model download',
    (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: LumaAiChatPage())),
        ),
      );

      // Portfolio edition: the plan is a local rule engine; no model download is offered.
      expect(find.text('Yerel kural motoru'), findsOneWidget);
      expect(
        find.textContaining('yapay zekâ modeli kullanmaz'),
        findsOneWidget,
      );
      expect(find.text('Cihaz içi AI paketi'), findsNothing);
      expect(find.text('Lokal modeli indir'), findsNothing);
    },
  );

  testWidgets('AI page leads with coach insight cards', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: LumaAiChatPage())),
      ),
    );

    expect(find.text('Bugünün koç özeti'), findsOneWidget);
    // K8.1: the combination card says "check" unless a rule matched.
    expect(find.text('Riskli kombinasyon'), findsNothing);
    expect(
      find.text('Kombinasyon kontrolü').evaluate().length +
          find.text('Dikkat notu').evaluate().length,
      1,
    );
    // K6: the shopping card is off in V1.
    expect(find.text('Alışveriş freni'), findsNothing);
  });

  testWidgets('product thumbnails use premium packshot containment', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductThumb(
            imageUrl:
                'https://images.openbeautyfacts.org/images/products/200/000/000/0022/front_en.1.400.jpg',
            shade: '#F4C7CF',
            size: 180,
            allowRemoteImage: true, // K7: the user asked for the image
          ),
        ),
      ),
    );

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.fit, BoxFit.contain);
    expect(image.imageUrl, contains('.full.jpg'));
  });

  testWidgets('open-data product thumbnails still render available images', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductThumb(
            imageUrl:
                'https://images.openbeautyfacts.org/images/products/200/000/000/0022/front_en.1.400.jpg',
            shade: '#F4C7CF',
            size: 180,
            brand: 'Test Marka',
            name: 'Test Nemlendirici',
            isImageVerified: false,
            allowRemoteImage: true, // K7: the user asked for the image
          ),
        ),
      ),
    );

    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.text('Test Marka'), findsNothing);
  });

  testWidgets('product thumbnails fall back only when image is missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductThumb(
            imageUrl: null,
            shade: '#F4C7CF',
            size: 180,
            brand: 'Test Marka',
            name: 'Test Nemlendirici',
            isImageVerified: false,
          ),
        ),
      ),
    );

    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('Test Marka'), findsOneWidget);
    expect(find.text('Test Nemlendirici'), findsOneWidget);
  });

  testWidgets('catalog cards reserve real space for product imagery', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 220,
              height: 520,
              child: CatalogProductCard(product: bundledSampleProducts.first),
            ),
          ),
        ),
      ),
    );

    final imageStage = tester.getSize(
      find.byKey(const ValueKey('catalog-product-image')),
    );
    expect(imageStage.height, greaterThanOrEqualTo(132));
  });

  testWidgets('product detail sheet uses a large hero packshot', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              return Scaffold(
                body: FilledButton(
                  onPressed: () => showProductDetailSheet(
                    context,
                    ref,
                    bundledSampleProducts.first,
                  ),
                  child: const Text('Detay aç'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Detay aç'));
    await tester.pump(const Duration(milliseconds: 400));

    final heroSize = tester.getSize(
      find.byKey(const ValueKey('product-detail-hero-image')),
    );
    expect(heroSize.height, greaterThanOrEqualTo(210));
  });

  testWidgets('catalog page offers user-started open-data search', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: CatalogPage())),
    );

    // Firebase/build status is developer information and is hidden in this edition.
    expect(find.text('Yerel katalog modu'), findsNothing);
    expect(find.textContaining('dart-define'), findsNothing);
    // Portfolio edition: 14 synthetic samples fit on one page and are labelled.
    expect(find.textContaining('Daha fazla göster'), findsNothing);
    expect(find.textContaining('sentetik örnek ürün'), findsOneWidget);
    expect(find.text('Açık veri araması'), findsOneWidget);
    expect(find.text('Kore SPF'), findsOneWidget);
    expect(find.text('Retinol'), findsOneWidget);
  });

  testWidgets('planner create routine button saves a new routine', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PlannerPage())),
    );

    await tester.tap(find.byTooltip('Rutin oluştur'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Yeni rutin'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Test sabah rutini');
    await tester.scrollUntilVisible(
      find.text('Kaydet'),
      220,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Yeni rutin'), findsNothing);
    expect(find.text('Test sabah rutini'), findsWidgets);
  });

  // K2: adding progress photos is off in V1 (AppEdition.progressPhotosEnabled).
  testWidgets('progress page has no photo add entry in V1', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ProgressPage())),
    );

    expect(find.byTooltip('Fotoğraf ekle'), findsNothing);
    expect(find.text('Kamera ile çek'), findsNothing);
    expect(find.text('Galeriden seç'), findsNothing);
    expect(find.textContaining('bu sürümde kapalı'), findsOneWidget);
  });

  testWidgets('cloud catalog status explains setup when Firebase is absent', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudCatalogStatusCard(controller: LumaController()),
        ),
      ),
    );

    expect(find.text('Yerel katalog modu'), findsWidgets);
    expect(find.text('Görsel kalite'), findsOneWidget);
    expect(find.textContaining('LUMA_FIREBASE_PROJECT_ID'), findsOneWidget);
  });

  testWidgets('catalog skeleton gives premium loading structure', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CatalogSkeletonGrid())),
    );

    expect(find.byKey(const ValueKey('catalog-skeleton-grid')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('catalog-skeleton-card')),
      findsNWidgets(4),
    );
  });

  testWidgets('empty states include a clear first action', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Dolabın boş',
            body: 'İlk ürününü ekle.',
            actionLabel: 'İlk ürünü ekle',
            actionIcon: Icons.add,
            onAction: () {},
          ),
        ),
      ),
    );

    expect(find.text('İlk ürünü ekle'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });
  testWidgets('with cycle tracking off, Today shows no cycle controls', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: TodayPage())),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3500));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Bugün başladı'), findsNothing);
    expect(find.textContaining('Tahmini sonraki regl'), findsNothing);
    expect(find.textContaining('Döngü takibi kapalı'), findsOneWidget);
  });

  testWidgets('catalog cards show no price, star score or review count', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: CatalogPage())),
    );

    expect(find.textContaining('TL'), findsNothing);
    expect(find.textContaining('₺'), findsNothing);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    expect(find.byIcon(Icons.star), findsNothing);
    expect(find.textContaining('Güncel:'), findsNothing);
  });

  testWidgets(
    'new user sees an empty start and can opt in to labelled demo data',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: TodayPage())),
        ),
      );

      expect(find.text('Boş başlıyorsun'), findsOneWidget);
      final card = find.byType(DemoDataCard);
      final ownButton = find.descendant(
        of: card,
        matching: find.text('Kendi ürününü ekle'),
      );
      final routineButton = find.descendant(
        of: card,
        matching: find.text('Rutin oluştur'),
      );
      expect(ownButton, findsOneWidget);
      expect(routineButton, findsOneWidget);
      expect(find.text('Demo verisi yüklü'), findsNothing);

      // Own-product and routine actions come before the optional demo action.
      final ownY = tester.getTopLeft(ownButton).dy;
      final routineY = tester.getTopLeft(routineButton).dy;
      final demoY = tester
          .getTopLeft(find.text('Demo verisini yükle (isteğe bağlı)'))
          .dy;
      expect(ownY, lessThan(demoY));
      expect(routineY, lessThan(demoY));

      // No analysis or risk warning is shown before anything is entered.
      expect(find.text('Henüz bilgi yok'), findsOneWidget);
      expect(find.text('Bugün düzen kurma günü'), findsNothing);
      expect(find.text('Bugün bariyer modu'), findsNothing);

      await tester.tap(find.text('Demo verisini yükle (isteğe bağlı)'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Demo verisi yüklü'), findsOneWidget);
      expect(find.text('Demo verisini kaldır'), findsOneWidget);
    },
  );

  testWidgets('check-in shows "Veri yok" for score instead of a default 3/5', (
    tester,
  ) async {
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

    expect(find.text('Cilt skoru: Veri yok'), findsOneWidget);
    expect(find.text('Cilt skoru: 3/5'), findsNothing);
  });

  testWidgets('turning cycle tracking off warns that data will be deleted', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(lumaControllerProvider)
      ..updateProfile(initialUserProfile.copyWith(tracksCycle: true))
      ..setLastPeriodToday();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: FilledButton(
                onPressed: () => showProfileSheet(context, ref),
                child: const Text('Profili aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Profili aç'));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.ensureVisible(find.text('Regl/döngü takibi'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Regl/döngü takibi'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Döngü takibi kapatılsın mı?'), findsOneWidget);
    expect(find.textContaining('silinir'), findsWidgets);

    await tester.tap(find.text('Vazgeç'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(container.read(lumaControllerProvider).profile.tracksCycle, isTrue);
  });
}
