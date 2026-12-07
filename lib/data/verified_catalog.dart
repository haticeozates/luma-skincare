import '../models/luma_models.dart';
import 'labels.dart';

/// Portfolio edition: the earlier hand-written local list (real brand and product
/// names of unknown provenance) is replaced by a few synthetic lines. The list is
/// hidden in V1 (`AppEdition.unverifiedCatalogEnabled = false`); it is kept only so
/// the code paths and the seed exporter tool have data to work with.
final verifiedCatalogProducts = _buildVerifiedCatalog();

List<CatalogProduct> _buildVerifiedCatalog() {
  final products = <CatalogProduct>[];
  var rank = 1;
  for (final line in _verifiedLines) {
    for (final name in line.names) {
      products.add(
        CatalogProduct(
          id: 'luma-verified-${_slug('${line.brand}-$name')}',
          brand: line.brand,
          name: name,
          category: line.category,
          active: line.active,
          usage: line.usage,
          rank: rank,
          score: 0,
          reviewCount: 0,
          priceLabel: '',
          sourceName: 'Luma yerel liste (doğrulanmamış)',
          shade: productShades[(rank - 1) % productShades.length],
          tags: ['yerel liste', _categoryTag(line.category)],
          concerns: _concernsFor(line.category),
        ),
      );
      rank += 1;
    }
  }
  return products;
}

String _slug(String value) {
  return value
      .toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ş', 's')
      .replaceAll('ö', 'o')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

String _categoryTag(ProductCategory category) {
  return switch (category) {
    ProductCategory.cleanser => 'temizleyici',
    ProductCategory.toner => 'tonik',
    ProductCategory.serum => 'serum',
    ProductCategory.moisturizer => 'nemlendirici',
    ProductCategory.spf => 'spf',
    ProductCategory.mask => 'maske',
    ProductCategory.eye => 'goz cevresi',
    ProductCategory.exfoliant => 'aktif bakım',
  };
}

List<SkinConcern> _concernsFor(ProductCategory category) {
  return switch (category) {
    ProductCategory.cleanser => const [
      SkinConcern.siyahNokta,
      SkinConcern.sivilce,
    ],
    ProductCategory.toner => const [SkinConcern.isiltisiz, SkinConcern.kuruluk],
    ProductCategory.serum => const [
      SkinConcern.isiltisiz,
      SkinConcern.siyahNokta,
    ],
    ProductCategory.moisturizer => const [
      SkinConcern.kuruluk,
      SkinConcern.hassasiyet,
    ],
    ProductCategory.spf => const [
      SkinConcern.hassasiyet,
      SkinConcern.isiltisiz,
    ],
    ProductCategory.mask => const [
      SkinConcern.siyahNokta,
      SkinConcern.isiltisiz,
    ],
    ProductCategory.eye => const [SkinConcern.gozAlti, SkinConcern.kuruluk],
    ProductCategory.exfoliant => const [
      SkinConcern.siyahNokta,
      SkinConcern.sivilce,
    ],
  };
}

class _VerifiedLine {
  const _VerifiedLine({
    required this.brand,
    required this.category,
    required this.usage,
    required this.active,
    required this.names,
  });

  final String brand;
  final ProductCategory category;
  final RoutineTime usage;
  final String active;
  final List<String> names;
}

const _verifiedLines = <_VerifiedLine>[
  _VerifiedLine(
    brand: 'Örnek Liste Markası',
    category: ProductCategory.cleanser,
    usage: RoutineTime.both,
    active: 'gliserin',
    names: ['Örnek Liste Temizleyici', 'Örnek Liste Misel Su'],
  ),
  _VerifiedLine(
    brand: 'Örnek Liste Markası',
    category: ProductCategory.serum,
    usage: RoutineTime.night,
    active: 'niacinamide',
    names: ['Örnek Liste Serum'],
  ),
  _VerifiedLine(
    brand: 'Örnek Liste Markası',
    category: ProductCategory.moisturizer,
    usage: RoutineTime.both,
    active: 'seramid',
    names: ['Örnek Liste Krem'],
  ),
  _VerifiedLine(
    brand: 'Örnek Liste Markası',
    category: ProductCategory.spf,
    usage: RoutineTime.morning,
    active: 'güneş filtreleri',
    names: ['Örnek Liste Güneş Kremi'],
  ),
];
