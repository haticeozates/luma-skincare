import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/data/sample_products.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/data/verified_catalog.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/firebase_catalog_service.dart';
import 'package:luma_flutter/services/open_beauty_facts_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K6 · Misleading content removal. Synthetic products, records and chat lines only;
/// no network: Open Beauty Facts is replaced by fakes or a MockClient.

class _CountingSearchService extends OpenBeautyFactsService {
  _CountingSearchService({this.fail = false});

  bool fail;
  final queries = <String>[];

  @override
  Future<List<CatalogProduct>> search(String query, {int pageSize = 24}) async {
    queries.add(query);
    if (fail) throw const OpenBeautyFactsException('çevrimdışı');
    return [
      _syntheticProduct(
        id: 'obf-live-k6-1',
        name: 'Sun Fluid Test',
        imageUrl: null,
      ),
    ];
  }

  @override
  Future<CatalogProduct?> lookupBarcode(String barcode) async {
    queries.add('barcode:$barcode');
    return null;
  }
}

class _CountingCloudSource implements CatalogCloudSource {
  int fetchCount = 0;

  @override
  Future<List<CatalogProduct>> fetchCatalogProducts() async {
    fetchCount += 1;
    return const [];
  }
}

CatalogProduct _syntheticProduct({
  String id = 'k6-synthetic',
  String name = 'Test Ürünü',
  String active = '',
  ProductCategory category = ProductCategory.moisturizer,
  bool categoryKnown = true,
  String? imageUrl,
  List<SkinConcern> concerns = const [],
  // K7: products from an Open Beauty Facts answer carry source labels.
  bool labelsFromSource = true,
}) {
  return CatalogProduct(
    id: id,
    brand: 'Örnek Marka',
    name: name,
    category: category,
    categoryKnown: categoryKnown,
    active: active,
    usage: RoutineTime.both,
    rank: 900,
    score: 0,
    reviewCount: 0,
    priceLabel: '',
    sourceName: 'Open Beauty Facts',
    imageUrl: imageUrl,
    shade: '#F4C7CF',
    tags: const ['açık veri'],
    concerns: concerns,
    labelsFromSource: labelsFromSource,
  );
}

OpenBeautyFactsService _obfReturning(List<Map<String, Object?>> products) {
  return OpenBeautyFactsService(
    client: MockClient((request) async {
      return http.Response(
        jsonEncode({'products': products}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

SkinProgressEntry _entry(String id, String date, int score) =>
    SkinProgressEntry(
      id: id,
      date: date,
      imagePath: '/synthetic/$id.jpg',
      skinScore: score,
      concerns: const [],
      note: '',
      cyclePhase: CyclePhase.follicular,
    );

Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void _bigView(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _host(LumaController c, Widget child) {
  return ProviderScope(
    overrides: [lumaControllerProvider.overrideWith((ref) => c)],
    child: MaterialApp(home: child),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('V1 flags', () {
    test('unverified catalog, shopping and free-text coach are off', () {
      expect(AppEdition.unverifiedCatalogEnabled, isFalse);
      expect(AppEdition.shoppingFeaturesEnabled, isFalse);
      expect(AppEdition.freeTextCoachEnabled, isFalse);
    });
  });

  group('term matching starts at a word', () {
    test('"aha" is not found inside "daha"; real terms still match', () {
      expect(containsIngredientTerm('Daha nazik bir krem', 'aha'), isFalse);
      expect(containsIngredientTerm('AHA %5 tonik', 'aha'), isTrue);
      expect(containsIngredientTerm('aha/bha peeling', 'bha'), isTrue);
      expect(containsIngredientTerm('Ahanda yeni krem', 'aha'), isFalse);
      expect(containsIngredientTerm('Ceramides NP', 'ceramide'), isTrue);
      expect(containsIngredientTerm('Su, GLİSERİN', 'gliserin'), isTrue);
      expect(containsIngredientTerm('pretinolx', 'retinol'), isFalse);
      expect(containsIngredientTerm('anything', ''), isFalse);
    });

    test('ingredient analysis gives no acid warning for "daha"', () {
      final analysis = analyzeIngredientText(
        'Daha yumuşak his için su ve yağ',
        profile: initialUserProfile,
        checkIn: initialCheckIn(),
      );
      expect(analysis.scoreLabel, 'Tanınan terim yok');
      expect(analysis.cautions, isEmpty);
      expect(analysis.positives, isEmpty);
    });

    test('product note does not treat "daha" as a strong active', () {
      final insight = buildProductCompatibilityInsight(
        product: _syntheticProduct(active: 'daha hafif doku'),
        ownedProducts: const [],
        routines: const [],
        checkIn: initialCheckIn(),
        cycleStatus: neutralCycleStatus(trackingEnabled: false),
      );
      expect(insight.title, isNot('Güçlü aktif içeriyor'));
      expect(insight.cautions.join(' '), isNot(contains('AHA/BHA')));
    });
  });

  group('Open Beauty Facts records are not filled in', () {
    test(
      'missing photo keeps the product; missing data stays unknown',
      () async {
        final service = _obfReturning([
          {
            'code': '1110000000001',
            'product_name': 'Daha Yumuşak Bakım',
            'brands': 'Örnek Marka',
            // no image, no category, no ingredients
          },
          {
            'code': '1110000000002',
            'product_name': 'Night Cream',
            'brands': 'Örnek Marka',
            'categories_tags': ['en:face-creams'],
            'ingredients_text': 'aqua, glycerin, niacinamide',
            'image_front_url': 'https://example.invalid/front.jpg',
          },
        ]);

        final results = await service.search('test bakım');
        expect(results, hasLength(2));

        final bare = results.firstWhere((p) => p.id.endsWith('0001'));
        expect(bare.imageUrl, isNull);
        expect(bare.imageQuality, ProductImageQuality.fallback);
        expect(bare.active, isEmpty);
        expect(bare.hasKnownActive, isFalse);
        expect(bare.categoryKnown, isFalse);
        expect(bare.concerns, isEmpty);
        expect(bare.usage, RoutineTime.both);
        expect(bare.tags, isNot(contains('gerçek fotoğraf')));

        final full = results.firstWhere((p) => p.id.endsWith('0002'));
        expect(full.categoryKnown, isTrue);
        expect(full.category, ProductCategory.moisturizer);
        expect(full.active, 'niacinamide, glycerin');

        for (final product in results) {
          expect(product.active, isNot('Nazik formül'));
          expect(product.score, 0);
          expect(product.priceLabel, isEmpty);
          expect(product.storeLinks, isEmpty);
        }
      },
    );

    test('ingredients do not decide the product type', () async {
      final service = _obfReturning([
        {
          'code': '1110000000003',
          'product_name': 'Plain Product',
          'brands': 'Örnek Marka',
          'ingredients_text': 'aqua, glycolic acid, caffeine',
        },
      ]);
      final product = (await service.search('plain')).single;
      expect(product.categoryKnown, isFalse);
      expect(product.active, contains('glycolic'));
    });

    test('categoryKnown survives JSON; old records infer it from category', () {
      final unknown = _syntheticProduct(categoryKnown: false);
      expect(CatalogProduct.fromJson(unknown.toJson()).categoryKnown, isFalse);
      final legacy = Map<String, dynamic>.from(_syntheticProduct().toJson())
        ..remove('categoryKnown');
      expect(CatalogProduct.fromJson(legacy).categoryKnown, isTrue);
      legacy.remove('category');
      final missing = CatalogProduct.fromJson(legacy);
      expect(missing.categoryKnown, isFalse);
      expect(missing.active, isEmpty);
      expect(missing.score, 0);
      expect(missing.priceLabel, isEmpty);
    });
  });

  group('catalog shows no unverified commerce data', () {
    test('bundled products carry no score, price, date or store link', () {
      expect(bundledSampleProducts, isNotEmpty);
      for (final product in bundledSampleProducts) {
        expect(product.score, 0, reason: product.id);
        expect(product.priceLabel, isEmpty, reason: product.id);
        expect(product.priceRange, isNull, reason: product.id);
        expect(product.lastVerifiedAt, isNull, reason: product.id);
        expect(product.storeLinks, isEmpty, reason: product.id);
        expect(product.sourceName, sampleProductSourceName, reason: product.id);
        expect(product.tags, isNot(contains('alışveriş linki')));
      }
    });

    test('the unverified local list is neither listed nor searchable', () {
      final c = LumaController();
      final verifiedIds = {for (final p in verifiedCatalogProducts) p.id};
      expect(verifiedIds, isNotEmpty);
      expect(
        c.catalogProducts.where((p) => verifiedIds.contains(p.id)),
        isEmpty,
      );

      final featuredBrands = {
        for (final p in bundledSampleProducts) p.brand.toLowerCase(),
      };
      final onlyUnverified = verifiedCatalogProducts.firstWhere(
        (p) => !featuredBrands.contains(p.brand.toLowerCase()),
      );
      c.setCatalogQuery(onlyUnverified.name);
      expect(
        c.catalogProducts.where((p) => p.id == onlyUnverified.id),
        isEmpty,
      );
      // The data itself stays in the code base for V2.
      expect(verifiedCatalogProducts, contains(onlyUnverified));
    });

    test('adding to the shelf copies no score, price, link or favourite', () {
      final c = LumaController();
      final source = bundledSampleProducts.first.copyWith(
        score: 4.9,
        priceRange: '100-200 TL',
        storeLinks: const [
          StoreLink(
            merchantName: 'Örnek',
            url: 'https://example.invalid',
            affiliateSource: 'synthetic',
            priceLabel: '100 TL',
            isActive: true,
          ),
        ],
      );
      expect(c.addCatalogProduct(source), isTrue);
      final shelf = c.products.single;
      expect(shelf.isFavorite, isFalse);
      expect(shelf.score, isNull);
      expect(shelf.priceRange, isNull);
      expect(shelf.storeLinks, isEmpty);
      final back = c.catalogFromProduct(
        shelf.copyWith(catalogId: 'not-in-catalog'),
      );
      expect(back.score, 0);
      expect(back.priceLabel, isEmpty);
      expect(back.storeLinks, isEmpty);
    });

    test('existing shelf records keep their stored fields untouched', () {
      final legacy = {
        'id': 'user-1',
        'name': 'Benim Kremim',
        'brand': 'Örnek',
        'category': 'moisturizer',
        'active': 'glycerin',
        'usage': 'both',
        'isFavorite': true,
        'isRunningLow': false,
        'score': 4.7,
        'priceRange': '300-1.200 TL',
        'storeLinks': [
          {
            'merchantName': 'Örnek',
            'url': 'https://example.invalid',
            'affiliateSource': 'synthetic',
            'priceLabel': '300 TL',
            'isActive': true,
          },
        ],
        'shade': '#F4C7CF',
      };
      final product = Product.fromJson(legacy);
      expect(product.isFavorite, isTrue);
      expect(product.score, 4.7);
      expect(product.storeLinks, hasLength(1));
      final json = product.toJson();
      expect(json['priceRange'], '300-1.200 TL');
      expect((json['storeLinks'] as List), hasLength(1));
    });

    test('unknown category needs the user to pick one', () {
      final c = LumaController();
      final product = _syntheticProduct(categoryKnown: false);
      expect(c.addCatalogProduct(product), isFalse);
      expect(c.products, isEmpty);
      expect(
        c.addCatalogProduct(product, category: ProductCategory.serum),
        isTrue,
      );
      expect(c.products.single.category, ProductCategory.serum);
      expect(c.catalogProducts, isNot(contains(product)));
    });

    test('unknown category never matches a category filter', () {
      final c = LumaController();
      c.liveProducts = [_syntheticProduct(categoryKnown: false)];
      c.setCatalogCategory(ProductCategory.moisturizer);
      expect(c.catalogProducts.where((p) => p.id == 'k6-synthetic'), isEmpty);
      c.setCatalogCategory(null);
      expect(
        c.catalogProducts.where((p) => p.id == 'k6-synthetic'),
        hasLength(1),
      );
    });
  });

  group('search runs only on a user action', () {
    test('typing sends nothing; submit sends once; no repeats', () async {
      final service = _CountingSearchService();
      final cloud = _CountingCloudSource();
      final c = LumaController(
        openBeautyFactsService: service,
        firebaseCatalogSource: cloud,
      );

      for (final text in ['k', 'ko', 'kor', 'korean', 'korean spf']) {
        c.setCatalogQuery(text);
      }
      await Future<void>.delayed(Duration.zero);
      expect(service.queries, isEmpty);
      expect(cloud.fetchCount, 0);

      expect(await c.submitCatalogSearch(), isTrue);
      expect(service.queries, ['korean spf']);
      expect(await c.submitCatalogSearch(), isFalse, reason: 'same term');
      expect(service.queries, hasLength(1));

      c.setCatalogQuery('ab');
      expect(await c.submitCatalogSearch(), isFalse, reason: 'too short');
      expect(service.queries, hasLength(1));
      expect(cloud.fetchCount, 0);
    });

    test('submitted results are shown even when the text differs', () async {
      final c = LumaController(
        openBeautyFactsService: _CountingSearchService(),
        firebaseCatalogSource: _CountingCloudSource(),
      );
      c.setCatalogQuery('korean spf');
      await c.submitCatalogSearch();
      final hit = c.catalogProducts.where((p) => p.id == 'obf-live-k6-1');
      expect(hit, hasLength(1), reason: 'a product without a photo is found');
      expect(hit.single.imageUrl, isNull);
    });

    test('after a failed search the same term can be retried', () async {
      final service = _CountingSearchService(fail: true);
      final c = LumaController(
        openBeautyFactsService: service,
        firebaseCatalogSource: _CountingCloudSource(),
      );
      c.setCatalogQuery('test krem');
      await c.submitCatalogSearch();
      expect(c.liveSearchError, isNotNull);
      service.fail = false;
      expect(await c.submitCatalogSearch(), isTrue);
      expect(service.queries, ['test krem', 'test krem']);
      expect(c.liveSearchError, isNull);
    });

    testWidgets('catalog page sends a request only when Ara is pressed', (
      tester,
    ) async {
      _bigView(tester);
      final service = _CountingSearchService();
      final cloud = _CountingCloudSource();
      final c = LumaController(
        openBeautyFactsService: service,
        firebaseCatalogSource: cloud,
      );
      await tester.pumpWidget(_host(c, const CatalogPage()));
      await _pumpUi(tester);
      expect(service.queries, isEmpty, reason: 'opening the page');
      expect(cloud.fetchCount, 0);

      await tester.enterText(find.byType(TextField).first, 'test krem');
      await _pumpUi(tester);
      expect(service.queries, isEmpty, reason: 'typing');
      expect(find.textContaining('Ara’ya bas'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('catalog-search-submit')));
      await _pumpUi(tester);
      expect(service.queries, ['test krem']);

      expect(find.text('kürasyon'), findsNothing);
      expect(find.textContaining('TL'), findsNothing);
    });
  });

  group('product screens show facts, not scores', () {
    testWidgets('detail sheet shows "Bilinmiyor" and no score or store link', (
      tester,
    ) async {
      _bigView(tester);
      final c = LumaController();
      final product = _syntheticProduct(categoryKnown: false);
      await tester.pumpWidget(
        _host(
          c,
          Scaffold(
            body: Consumer(
              builder: (context, ref, _) => FilledButton(
                onPressed: () => showProductDetailSheet(context, ref, product),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Aç'));
      await _pumpUi(tester);

      expect(find.text('Aktif içerik: Bilinmiyor'), findsOneWidget);
      expect(find.text('Kategori: Bilinmiyor'), findsOneWidget);
      expect(find.textContaining('Nazik formül'), findsNothing);
      expect(find.text('İçeriği Luma ile yorumla'), findsNothing);
      expect(find.text('uyum'), findsNothing);
      expect(find.text('Satın alma bağlantısı yok'), findsNothing);
      expect(find.textContaining('alternatif'), findsNothing);
      expect(find.textContaining('İçerik bilgisi yok'), findsOneWidget);
      expect(find.textContaining('Kategori bilinmiyor'), findsOneWidget);
    });

    testWidgets('unknown-category product asks for a category before adding', (
      tester,
    ) async {
      _bigView(tester);
      final c = LumaController();
      final product = _syntheticProduct(categoryKnown: false);
      await tester.pumpWidget(
        _host(
          c,
          Scaffold(
            body: SizedBox(
              width: 220,
              height: 430,
              child: CatalogProductCard(product: product),
            ),
          ),
        ),
      );
      expect(find.text('Kategori: Bilinmiyor'), findsOneWidget);

      await tester.tap(find.byTooltip('Dolaba ekle'));
      await _pumpUi(tester);
      expect(find.text('Kategori bilinmiyor'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await _pumpUi(tester);
      expect(c.products, isEmpty);

      await tester.tap(find.byTooltip('Dolaba ekle'));
      await _pumpUi(tester);
      await tester.tap(find.text('Serum'));
      await _pumpUi(tester);
      expect(c.products.single.category, ProductCategory.serum);
    });

    test('product note explains rules and names no purchase priority', () {
      final insight = buildProductCompatibilityInsight(
        product: _syntheticProduct(active: 'retinol, glycerin'),
        ownedProducts: const [],
        routines: const [],
        checkIn: initialCheckIn(),
        cycleStatus: neutralCycleStatus(trackingEnabled: false),
      );
      final text = [
        insight.title,
        insight.summary,
        ...insight.positives,
        ...insight.cautions,
        ...insight.routineNotes,
      ].join(' ');
      expect(insight.title, 'Güçlü aktif içeriyor');
      expect(text, contains('glycerin'));
      expect(text, isNot(contains('satın')));
      expect(text, isNot(contains('Luma uyumu')));
      expect(text, isNot(contains('tamamlar')));
    });
  });

  group('coach: no free text, history kept', () {
    test('questions are ignored and history is not changed', () async {
      final c = LumaController();
      final old = ChatMessage(
        id: 'old-1',
        text: 'Sentetik eski soru',
        isUser: true,
        timestamp: DateTime(2026, 1, 1),
      );
      c.chatMessages = [old];
      c.setAiQuestion('Yeni soru');
      expect(c.aiQuestion, isEmpty);
      await c.refreshAiPlan();
      expect(c.chatMessages, [old]);
      expect(c.aiPlan, isNotNull);
      expect(c.aiPlan!.shoppingStrategy, isEmpty);
      expect(c.aiPlan!.suggestedProductIds, isEmpty);
      expect(c.advisorSuggestedProducts, isEmpty);
    });

    testWidgets('chat page has no text box; history deletes only on confirm', (
      tester,
    ) async {
      _bigView(tester);
      final c = LumaController()
        ..products = List<Product>.from(demoProducts)
        ..chatMessages = [
          ChatMessage(
            id: 'old-1',
            text: 'Sentetik eski soru',
            isUser: true,
            timestamp: DateTime(2026, 1, 1),
          ),
          ChatMessage(
            id: 'old-2',
            text: 'Sentetik eski cevap',
            isUser: false,
            timestamp: DateTime(2026, 1, 1),
          ),
        ];
      await c.refreshAiPlan();
      await tester.pumpWidget(_host(c, const Scaffold(body: LumaAiChatPage())));
      await _pumpUi(tester);

      expect(find.byType(TextField), findsNothing);
      expect(find.text('Planı güncelle'), findsNothing);
      expect(find.text('Luma Koç hangi kurallara bakar?'), findsOneWidget);
      expect(find.text('Sentetik eski soru'), findsOneWidget);
      expect(find.text('Satın alma stratejisi'), findsNothing);
      expect(find.text('Önerilen ürünler'), findsNothing);
      expect(find.byTooltip('Satın al'), findsNothing);
      expect(find.text('Alışveriş freni'), findsNothing);
      expect(find.text('skor'), findsNothing);

      await tester.tap(find.text('Sohbet geçmişini sil'));
      await _pumpUi(tester);
      expect(find.textContaining('2 mesaj'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await _pumpUi(tester);
      expect(c.chatMessages, hasLength(2));

      await tester.tap(find.text('Sohbet geçmişini sil'));
      await _pumpUi(tester);
      await tester.tap(find.text('Sil'));
      await _pumpUi(tester);
      expect(c.chatMessages, isEmpty);
      expect(c.products, isNotEmpty, reason: 'only chat history is deleted');
    });
  });

  group('no verdicts from too little data', () {
    test('empty shelf and routines give "Veri yok", not a health score', () {
      final audit = buildRoutineAudit(const [], const [], initialCheckIn());
      expect(audit.title, 'Veri yok');
      expect(audit.score, 0);
      expect(audit.gaps, isEmpty);
      expect(audit.cautions, isEmpty);
    });

    testWidgets('audit card shows no score bubble', (tester) async {
      final audit = buildRoutineAudit(
        demoProducts,
        demoRoutines,
        initialCheckIn(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AuditCard(audit: audit)),
        ),
      );
      expect(find.text('skor'), findsNothing);
      expect(find.text('${audit.score}'), findsNothing);
    });

    test('trend needs four scored records and only describes them', () {
      final weekly = buildWeeklyInsight(
        routines: const [],
        completedSteps: const {},
        checkIn: initialCheckIn(),
        progressEntries: const [],
        now: DateTime(2026, 5, 24, 12),
      );
      final three = buildProgressTrendInsight([
        _entry('a', '2026-05-24', 5),
        _entry('b', '2026-05-20', 1),
        _entry('c', '2026-05-16', 1),
        _entry('unscored', '2026-05-12', 0),
      ], weekly);
      expect(three.title, 'Trend için yeterli kayıt yok');
      expect(three.scoreDelta, 0);
      expect(three.confidenceLabel, 'Veri yetersiz');

      final four = buildProgressTrendInsight([
        _entry('a', '2026-05-24', 2),
        _entry('b', '2026-05-20', 4),
        _entry('c', '2026-05-16', 4),
        _entry('d', '2026-05-12', 4),
      ], weekly);
      expect(four.scoreDelta, -2);
      expect(four.title, 'Son kayıt daha düşük');
      expect(four.summary, contains('2 puan düşük'));
      expect(four.summary, contains('teşhis içermez'));
      expect(four.recommendedAction, isNot(contains('bariyer modu')));
    });

    test('a weekly mission is based on audit gaps, not a score', () {
      final audit = buildRoutineAudit(
        [demoProducts.first],
        const [],
        initialCheckIn(),
      );
      final plan = buildLocalAiAdvisorPlan(
        audit: audit,
        checkIn: initialCheckIn(),
        cycleStatus: neutralCycleStatus(trackingEnabled: false),
        products: [demoProducts.first],
        question: '',
        chatHistory: const [],
      ).plan!;
      expect(plan.weeklyMission, contains('${audit.gaps.length} madde'));
      expect(
        [...plan.morningProtocol, ...plan.eveningProtocol].join(' '),
        isNot(contains('alışveriş')),
      );
    });
  });

  group('privacy and source copy match behaviour', () {
    testWidgets('legal sheet: no shopping links; search on Ara; IP note', (
      tester,
    ) async {
      _bigView(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showLegalSheet(context),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Aç'));
      await _pumpUi(tester);
      expect(find.text('Alışveriş bağlantıları'), findsNothing);
      expect(find.textContaining('Ara’ya bastığında'), findsOneWidget);
      expect(find.textContaining('IP adresi'), findsOneWidget);
      expect(find.textContaining('Bilinmiyor'), findsOneWidget);
      expect(
        find.textContaining('“Yerel veri yedeği” düz metindir'),
        findsNothing,
      );
    });

    test('data vault does not offer an export that V1 has switched off', () {
      final summary = buildDataVaultSummary(
        products: demoProducts,
        routines: demoRoutines,
        progressEntries: const [],
        completedSteps: const {},
        wishlistIds: const {},
        chatMessages: const [],
      );
      expect(summary.summary, isNot(contains('dışa aktarılabilir')));
    });
  });
}
