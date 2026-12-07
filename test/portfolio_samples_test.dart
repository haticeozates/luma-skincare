import 'package:flutter_test/flutter_test.dart';
import 'package:luma_flutter/data/sample_products.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/firebase_catalog_service.dart';
import 'package:luma_flutter/services/open_beauty_facts_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Portfolio edition: bundled products are synthetic samples. They are marked as
/// samples, carry nothing that could match a real product, and never mix into a
/// real search or barcode lookup.

class _LiveSearch extends OpenBeautyFactsService {
  final queries = <String>[];
  final barcodes = <String>[];

  @override
  Future<List<CatalogProduct>> search(String query, {int pageSize = 24}) async {
    queries.add(query);
    return const [
      CatalogProduct(
        id: 'obf-live-test-1',
        brand: 'Test',
        name: 'Nemlendirici Test',
        category: ProductCategory.moisturizer,
        active: '',
        usage: RoutineTime.both,
        rank: 900,
        score: 0,
        reviewCount: 0,
        priceLabel: '',
        sourceName: 'Open Beauty Facts',
        shade: '#F4C7CF',
        tags: [],
        concerns: [],
      ),
    ];
  }

  @override
  Future<CatalogProduct?> lookupBarcode(String barcode) async {
    barcodes.add(barcode);
    return null;
  }
}

class _EmptyCloud implements CatalogCloudSource {
  @override
  Future<List<CatalogProduct>> fetchCatalogProducts() async => const [];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'every bundled sample is clearly marked and has no real identifiers',
    () {
      expect(bundledSampleProducts, isNotEmpty);
      final ids = <String>{};
      for (final p in bundledSampleProducts) {
        expect(ids.add(p.id), isTrue, reason: 'duplicate id ${p.id}');
        expect(p.id, startsWith('luma-sample-'));
        expect(p.id, isNot(matches(RegExp(r'\d{6,}'))), reason: p.id);
        expect(p.brand, 'Örnek Marka', reason: p.id);
        expect(p.name, startsWith('Örnek '), reason: p.id);
        expect(p.sourceName, sampleProductSourceName, reason: p.id);
        expect(p.tags, containsAll(['örnek ürün', 'sentetik']), reason: p.id);
        expect(p.barcodes, isEmpty, reason: p.id);
        expect(p.sourceUrl, isNull, reason: p.id);
        expect(p.imageUrl, isNull, reason: p.id);
        expect(p.storeLinks, isEmpty, reason: p.id);
        expect(p.labelsFromSource, isFalse, reason: p.id);
        expect(p.score, 0, reason: p.id);
      }
    },
  );

  test('demo shelf products are synthetic samples too', () {
    for (final p in demoProducts) {
      expect(p.brand, 'Örnek Marka', reason: p.id);
      expect(p.name, startsWith('Örnek '), reason: p.id);
      expect(p.sourceUrl, isNull, reason: p.id);
      expect(p.imageUrl, isNull, reason: p.id);
      expect(p.score, isNull, reason: p.id);
    }
  });

  test('a sent search shows real results only, not samples', () async {
    final service = _LiveSearch();
    final c = LumaController(
      openBeautyFactsService: service,
      firebaseCatalogSource: _EmptyCloud(),
    );
    c.setCatalogQuery('nemlendirici');
    // Before sending, the local list may show matching samples, marked as such.
    expect(
      c.catalogProducts.every(
        (p) =>
            p.sourceName == sampleProductSourceName || p.id.startsWith('obf'),
      ),
      isTrue,
    );
    expect(await c.submitCatalogSearch(), isTrue);
    expect(service.queries, ['nemlendirici']);
    expect(
      c.catalogProducts.where((p) => p.sourceName == sampleProductSourceName),
      isEmpty,
    );
    expect(c.catalogProducts.map((p) => p.id), contains('obf-live-test-1'));
  });

  test(
    'a barcode never resolves to a sample; Open Beauty Facts is asked',
    () async {
      final service = _LiveSearch();
      final c = LumaController(
        openBeautyFactsService: service,
        firebaseCatalogSource: _EmptyCloud(),
      );
      final product = await c.lookupBarcodeProduct('1234567890128');
      expect(product, isNull);
      expect(service.barcodes, ['1234567890128']);
      expect(c.barcodeLookupError, isNotNull);
    },
  );
}
