import 'package:flutter/material.dart';
import 'package:luma_flutter/config/firebase_catalog_config.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/theme/colors.dart';
import 'package:luma_flutter/ui/widgets/inline_notice.dart';
import 'package:luma_flutter/ui/widgets/luma_card.dart';

class CloudCatalogStatusCard extends StatelessWidget {
  const CloudCatalogStatusCard({
    super.key,
    required this.controller,
    this.onRefresh,
  });

  final LumaController controller;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final isConfigured = controller.isCloudCatalogConfigured;
    final loadedCount = controller.cloudCatalogProducts.length;
    final qualityCounts = controller.catalogImageQualityCounts;
    final title = isConfigured
        ? loadedCount > 0
              ? 'HD katalog bağlı'
              : 'HD katalog bağlantısı hazır'
        : 'Yerel katalog modu';
    final body = isConfigured
        ? loadedCount > 0
              ? '$loadedCount bulut ürün Luma katalogla birleşti. Barkod araması önce bu doğrulanmış ürünlere bakıyor.'
              : 'Firebase projesi tanımlı; Firestore ürünleri geldiğinde katalog otomatik büyüyecek.'
        : 'Firebase proje ID tanımlı değil. Uygulama güvenli şekilde yerel kürasyon ve açık veri fallback ile çalışıyor.';

    return LumaCard(
      color: isConfigured ? const Color(0xFFF4FAF6) : const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isConfigured
                      ? const Color(0xFFDCEEE5)
                      : const Color(0xFFFFF0F4),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isConfigured
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_queue_outlined,
                  color: ink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      controller.cloudCatalogDisplayName,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Bulut kataloğu yenile',
                onPressed: controller.isCloudCatalogLoading ? null : onRefresh,
                icon: controller.isCloudCatalogLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(body, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 10),
          Text('Görsel kalite', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _QualityCountPill(
                label: 'Resmi görsel',
                count: qualityCounts[ProductImageQuality.official] ?? 0,
              ),
              _QualityCountPill(
                label: 'Yerel görsel',
                count: qualityCounts[ProductImageQuality.verified] ?? 0,
              ),
              _QualityCountPill(
                label: 'Açık veri',
                count: qualityCounts[ProductImageQuality.openData] ?? 0,
              ),
              _QualityCountPill(
                label: 'Görsel yok',
                count: qualityCounts[ProductImageQuality.fallback] ?? 0,
              ),
            ],
          ),
          if (!isConfigured) ...[
            const SizedBox(height: 10),
            InlineNotice(
              icon: Icons.terminal_outlined,
              text:
                  'Run/Build argümanı: ${FirebaseCatalogConfig.dartDefineHint}',
            ),
          ],
          if (controller.cloudCatalogError != null) ...[
            const SizedBox(height: 10),
            InlineNotice(
              icon: Icons.cloud_off_outlined,
              text: controller.cloudCatalogError!,
            ),
          ],
        ],
      ),
    );
  }
}

class _QualityCountPill extends StatelessWidget {
  const _QualityCountPill({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFEEDCD4)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          '$label · $count',
          style: const TextStyle(
            color: Color(0xFF7F6B65),
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}
