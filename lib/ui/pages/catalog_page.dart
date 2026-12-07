import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/data/sample_products.dart';
import 'package:flutter/material.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CatalogPage extends ConsumerStatefulWidget {
  const CatalogPage({super.key});

  @override
  ConsumerState<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends ConsumerState<CatalogPage> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    // K6: opening the page sends no catalog request; search runs only on "Ara".
  }

  Future<void> _submitSearch() async {
    FocusScope.of(context).unfocus();
    await ref.read(lumaControllerProvider).submitCatalogSearch();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(lumaControllerProvider);
    if (_searchController.text != controller.catalogQuery) {
      _searchController.value = TextEditingValue(
        text: controller.catalogQuery,
        selection: TextSelection.collapsed(
          offset: controller.catalogQuery.length,
        ),
      );
    }
    final catalogProducts = controller.catalogProducts;
    final visibleCatalogProducts = controller.visibleCatalogProducts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Katalog'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
      ),
      body: LumaScroll(
        children: [
          AppHeader(
            title: 'Ürünler',
            subtitle:
                '${bundledSampleProducts.length} sentetik örnek ürün cihazda hazır; gerçek ürün değildir. Gerçek ürünleri aramak için yazıp Ara’ya bas. Fiyat, puan veya satın alma önerisi gösterilmez.',
            action: IconButton.filledTonal(
              tooltip: AppEdition.cameraBarcodeEnabled
                  ? 'Barkod tara'
                  : 'Barkod numarasıyla ürün bul',
              onPressed: () => showBarcodeScannerSheet(context, ref),
              icon: const Icon(Icons.qr_code_scanner),
            ),
          ),
          if (AppEdition.buildSettingsVisible)
            CloudCatalogStatusCard(
              controller: controller,
              onRefresh: controller.refreshCloudCatalog,
            ),
          _CatalogDiscoveryCard(
            onPick: (query) {
              controller.setCatalogQuery(query);
              _submitSearch();
            },
          ),
          BarcodeQuickAddCard(controller: controller),
          MetricStrip(
            items: [
              MetricBadge(
                icon: Icons.inventory_2_outlined,
                value: '${controller.products.length}',
                label: 'dolap ürünü',
              ),
              MetricBadge(
                icon: Icons.bookmark_border,
                value: '${controller.wishlistIds.length}',
                label: 'istek',
              ),
              MetricBadge(
                icon: Icons.phone_iphone_outlined,
                value: '${bundledSampleProducts.length}',
                label: 'örnek ürün',
              ),
              MetricBadge(
                icon: Icons.public_outlined,
                value: '${controller.liveProducts.length}',
                label: 'arama sonucu',
              ),
            ],
          ),
          TextField(
            controller: _searchController,
            onChanged: controller.setCatalogQuery,
            onSubmitted: (_) => _submitSearch(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'CeraVe, niacinamide, SPF, serum...',
              suffixIcon: IconButton(
                key: const ValueKey('catalog-search-submit'),
                tooltip: 'Open Beauty Facts’te ara',
                onPressed: controller.isLiveSearchLoading
                    ? null
                    : _submitSearch,
                icon: const Icon(Icons.travel_explore),
              ),
            ),
          ),
          if (controller.catalogQuery.trim().isNotEmpty &&
              controller.lastSubmittedCatalogSearch !=
                  controller.catalogQuery.trim()) ...[
            const SizedBox(height: 6),
            Text(
              controller.catalogQuery.trim().length <
                      LumaController.minCatalogSearchLength
                  ? 'Cihazdaki listede aranıyor. İnternette aramak için en az ${LumaController.minCatalogSearchLength} harf yaz.'
                  : 'Cihazdaki listede aranıyor. İnternette aramak için Ara’ya bas.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Hepsi'),
                  selected: controller.catalogCategory == null,
                  onSelected: (_) => controller.setCatalogCategory(null),
                ),
                const SizedBox(width: 8),
                ...ProductCategory.values.map((category) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(categoryLabels[category]!),
                      selected: controller.catalogCategory == category,
                      onSelected: (_) =>
                          controller.setCatalogCategory(category),
                    ),
                  );
                }),
              ],
            ),
          ),
          // K7: photos are not loaded in V1, so photo filters are hidden.
          if (AppEdition.remoteProductImagesEnabled) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilterChip(
                    avatar: const Icon(Icons.image_outlined, size: 16),
                    label: const Text('Görsel'),
                    selected: controller.catalogImageQuality == null,
                    onSelected: (_) => controller.setCatalogImageQuality(null),
                  ),
                  const SizedBox(width: 8),
                  ...ProductImageQuality.values.map((quality) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(_imageQualityFilterLabel(quality)),
                        selected: controller.catalogImageQuality == quality,
                        onSelected: (_) =>
                            controller.setCatalogImageQuality(quality),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
          if (controller.isLiveSearchLoading ||
              controller.isCloudCatalogLoading) ...[
            const LinearProgressIndicator(minHeight: 3),
            const SizedBox(height: 12),
            const CatalogSkeletonGrid(),
          ],
          if (controller.cloudCatalogError != null)
            InlineNotice(
              icon: Icons.cloud_off_outlined,
              text: controller.cloudCatalogError!,
            ),
          if (controller.liveSearchError != null)
            InlineNotice(
              icon: Icons.wifi_off,
              text:
                  'Open Beauty Facts araması yapılamadı; cihazdaki ürünler gösteriliyor. Tekrar denemek için Ara’ya bas.',
            ),
          if (catalogProducts.isEmpty)
            EmptyState(
              icon: Icons.search_off,
              title: 'Ürün bulunamadı',
              body:
                  controller.lastSubmittedCatalogSearch ==
                          controller.catalogQuery.trim() &&
                      controller.liveSearchError == null
                  ? 'Cihazdaki listede ve Open Beauty Facts’te bu arama için sonuç yok. Aramayı sadeleştir veya filtreyi temizle.'
                  : 'Aramayı sadeleştir veya filtreyi temizle. İnternette aramak için Ara’ya bas.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 640;
                return Column(
                  children: [
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: visibleCatalogProducts.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: isWide ? 3 : 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: isWide ? .44 : .36,
                      ),
                      itemBuilder: (context, index) => CatalogProductCard(
                        product: visibleCatalogProducts[index],
                      ),
                    ),
                    if (controller.hasMoreCatalogProducts) ...[
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: controller.loadMoreCatalogProducts,
                        icon: const Icon(Icons.expand_more),
                        label: Text(
                          'Daha fazla göster (${visibleCatalogProducts.length}/${catalogProducts.length})',
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          if (catalogProducts.isNotEmpty)
            const InlineNotice(
              icon: Icons.image_search_outlined,
              text:
                  'Ürün görselleri kendiliğinden yüklenmez; yerine Luma çizimi gösterilir. Bir ürünün görselini ayrıntı sayfasındaki “Görseli yükle” ile açabilirsin. Uygulamayla gelen ürünlerin kategori ve içerik notları doğrulanmamıştır.',
            ),
        ],
      ),
    );
  }
}

String _imageQualityFilterLabel(ProductImageQuality quality) {
  return switch (quality) {
    ProductImageQuality.official => 'Resmi görsel',
    ProductImageQuality.verified => 'Yerel görsel',
    ProductImageQuality.openData => 'Açık veri',
    ProductImageQuality.fallback => 'Görsel yok',
  };
}

class _CatalogDiscoveryCard extends StatelessWidget {
  const _CatalogDiscoveryCard({required this.onPick});

  /// Called only when the user taps a suggestion; the search then runs once.
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    const suggestions = [
      ('Kore SPF', 'korean spf'),
      ('Retinol', 'retinol serum'),
      ('CeraVe', 'cerave'),
      ('Bariyer', 'cicaplast cica'),
      ('Niacinamide', 'niacinamide serum'),
    ];

    return LumaCard(
      color: const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFF4FAF6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.travel_explore, color: ink),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Açık veri araması',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Aradığında yalnız yazdığın sözcük Open Beauty Facts’e gönderilir. Kayıtlar topluluk verisidir; eksik veya hatalı olabilir.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: suggestions.map((item) {
              return ActionChip(
                label: Text(item.$1),
                avatar: const Icon(Icons.search, size: 16),
                onPressed: () => onPick(item.$2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
