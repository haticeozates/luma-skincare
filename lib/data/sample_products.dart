import '../models/luma_models.dart';
import 'labels.dart';

/// Source name shown on every bundled sample product.
const sampleProductSourceName = 'Luma örnek verisi (sentetik)';

/// Synthetic sample products bundled with the portfolio edition.
///
/// None of these is a real product: every brand and name is invented and starts
/// with "Örnek", there is no barcode, photo or source link, and the category and
/// ingredient notes are hand-written and unverified. They only show how the
/// catalog screens behave. Real products come from the user's own entries or
/// from a search the user sends to Open Beauty Facts.
final bundledSampleProducts = List<CatalogProduct>.unmodifiable(
  <CatalogProduct>[
    for (final (index, item) in _samples.indexed)
      CatalogProduct(
        id: 'luma-sample-${item.slug}',
        brand: 'Örnek Marka',
        name: item.name,
        category: item.category,
        active: item.active,
        usage: item.usage,
        rank: index + 1,
        score: 0,
        reviewCount: 0,
        priceLabel: '',
        sourceName: sampleProductSourceName,
        shade: productShades[index % productShades.length],
        tags: const ['örnek ürün', 'sentetik'],
        concerns: item.concerns,
      ),
  ],
);

class _Sample {
  const _Sample(
    this.slug,
    this.name,
    this.category,
    this.active,
    this.usage,
    this.concerns,
  );

  final String slug;
  final String name;
  final ProductCategory category;
  final String active;
  final RoutineTime usage;
  final List<SkinConcern> concerns;
}

const _samples = <_Sample>[
  _Sample(
    'gentle-gel-cleanser',
    'Örnek Nazik Jel Temizleyici',
    ProductCategory.cleanser,
    'gliserin',
    RoutineTime.both,
    [SkinConcern.hassasiyet, SkinConcern.kuruluk],
  ),
  _Sample(
    'foam-cleanser',
    'Örnek Köpük Temizleyici',
    ProductCategory.cleanser,
    'niacinamide',
    RoutineTime.both,
    [SkinConcern.siyahNokta, SkinConcern.sivilce],
  ),
  _Sample(
    'hydrating-toner',
    'Örnek Nemlendirici Tonik',
    ProductCategory.toner,
    'gliserin, pantenol',
    RoutineTime.both,
    [SkinConcern.kuruluk, SkinConcern.isiltisiz],
  ),
  _Sample(
    'calming-toner',
    'Örnek Yatıştırıcı Tonik',
    ProductCategory.toner,
    'centella',
    RoutineTime.both,
    [SkinConcern.hassasiyet],
  ),
  _Sample(
    'niacinamide-serum',
    'Örnek Niacinamide Serum',
    ProductCategory.serum,
    'niacinamide, çinko',
    RoutineTime.both,
    [SkinConcern.siyahNokta, SkinConcern.isiltisiz],
  ),
  _Sample(
    'hyaluronic-serum',
    'Örnek Hyaluronik Serum',
    ProductCategory.serum,
    'hyaluronik asit, pantenol',
    RoutineTime.both,
    [SkinConcern.kuruluk],
  ),
  _Sample(
    'barrier-cream',
    'Örnek Bariyer Kremi',
    ProductCategory.moisturizer,
    'seramid, gliserin',
    RoutineTime.both,
    [SkinConcern.kuruluk, SkinConcern.hassasiyet],
  ),
  _Sample(
    'light-gel-cream',
    'Örnek Hafif Jel Krem',
    ProductCategory.moisturizer,
    'gliserin, skualan',
    RoutineTime.both,
    [SkinConcern.sivilce, SkinConcern.isiltisiz],
  ),
  _Sample(
    'daily-spf50',
    'Örnek Günlük Güneş Kremi SPF 50',
    ProductCategory.spf,
    'güneş filtreleri, gliserin',
    RoutineTime.morning,
    [SkinConcern.hassasiyet, SkinConcern.isiltisiz],
  ),
  _Sample(
    'fluid-spf30',
    'Örnek Akışkan Güneş Koruyucu SPF 30',
    ProductCategory.spf,
    'güneş filtreleri',
    RoutineTime.morning,
    [SkinConcern.sivilce],
  ),
  _Sample(
    'clay-mask',
    'Örnek Kil Maskesi',
    ProductCategory.mask,
    'kaolin',
    RoutineTime.night,
    [SkinConcern.siyahNokta],
  ),
  _Sample(
    'moisture-mask',
    'Örnek Nem Maskesi',
    ProductCategory.mask,
    'gliserin, aloe',
    RoutineTime.night,
    [SkinConcern.kuruluk],
  ),
  _Sample(
    'eye-cream',
    'Örnek Göz Çevresi Kremi',
    ProductCategory.eye,
    'kafein, pantenol',
    RoutineTime.both,
    [SkinConcern.gozAlti],
  ),
  _Sample(
    'bha-exfoliant',
    'Örnek BHA Tonik',
    ProductCategory.exfoliant,
    'salisilik asit',
    RoutineTime.night,
    [SkinConcern.siyahNokta, SkinConcern.sivilce],
  ),
];
