import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProductInsightPanel extends ConsumerWidget {
  const ProductInsightPanel({super.key, required this.product});

  final CatalogProduct product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    final insight = controller.productInsight(product);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(insight.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(insight.summary, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        const InlineNotice(
          icon: Icons.rule_outlined,
          text:
              'Bu notlar yalnız ürünün kategori ve içerik notuna, senin dolabına ve bugünkü kaydına uygulanan sabit kurallardan oluşur. Puan, fiyat veya satın alma önerisi değildir.',
        ),
        const SizedBox(height: 12),
        _ProductUsePlanCard(product: product, insight: insight),
        const SizedBox(height: 12),
        if (insight.aiComment != null) ...[
          const SizedBox(height: 10),
          InsightCard(
            icon: Icons.auto_awesome,
            title: 'Luma kural notu',
            body: insight.aiComment!,
          ),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: controller.productAiLoadingId == product.id
              ? null
              : () => controller.refreshProductAiComment(product),
          icon: controller.productAiLoadingId == product.id
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_awesome),
          label: Text(
            controller.productAiLoadingId == product.id
                ? 'Not hazırlanıyor'
                : 'Notu yenile',
          ),
        ),
        const SizedBox(height: 12),
        InsightList(
          title: 'Eşleşen kurallar',
          icon: Icons.check_circle_outline,
          items: insight.positives,
        ),
        InsightList(
          title: 'Dikkat notları',
          icon: Icons.info_outline,
          items: insight.cautions,
        ),
        InsightList(
          title: 'Dolap ve rutin',
          icon: Icons.route_outlined,
          items: insight.routineNotes,
        ),
      ],
    );
  }
}

class _ProductUsePlanCard extends StatelessWidget {
  const _ProductUsePlanCard({required this.product, required this.insight});

  final CatalogProduct product;
  final ProductCompatibilityInsight insight;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      padding: const EdgeInsets.all(12),
      color: const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Bugün nasıl kullanırım?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _UsePlanLine(
            icon: Icons.schedule_outlined,
            label: 'Rutin zamanı',
            value: product.hasTrustedCategory
                ? routineTimeLabels[product.usage]!
                : 'Bilinmiyor; ambalajdaki kullanım talimatına bak.',
          ),
          _UsePlanLine(
            icon: Icons.balance_outlined,
            label: 'Denge kuralı',
            value: _balanceRuleFor(product, insight),
          ),
          _UsePlanLine(
            icon: Icons.health_and_safety_outlined,
            label: 'Temkin notu',
            value: _cautionRuleFor(product, insight),
          ),
        ],
      ),
    );
  }

  String _balanceRuleFor(
    CatalogProduct product,
    ProductCompatibilityInsight insight,
  ) {
    final known = product.hasTrustedCategory;
    if (known && product.category == ProductCategory.spf) {
      return 'Sabah son adımda kullan; akşam temizleyiciyle arındır.';
    }
    if (known && product.category == ProductCategory.exfoliant) {
      return 'Aynı akşam retinol veya başka asitlerle üst üste getirme.';
    }
    if (product.hasTrustedActive &&
        containsIngredientTerm(product.active, 'retinol')) {
      return 'Akşam az sıklıkla başla; ertesi sabah SPF adımını atlama.';
    }
    if (known && product.category == ProductCategory.moisturizer) {
      return 'Aktiflerden sonra bariyeri sakinleştiren kapanış adımı yap.';
    }
    return 'Rutinini sade tut; benzer aktifleri aynı güne yığma.';
  }

  String _cautionRuleFor(
    CatalogProduct product,
    ProductCompatibilityInsight insight,
  ) {
    if (insight.purchasePriority == PurchasePriority.caution) {
      return 'Hassas veya regl günlerinde daha seyrek dene; yanma olursa ara ver.';
    }
    if (product.hasTrustedCategory &&
        product.category == ProductCategory.cleanser) {
      return 'Cildi germeden temizlemeye odaklan; sert ovalamadan kaçın.';
    }
    return 'Yeni üründe küçük sıklıkla başla ve cildinin tepkisini günlüğe yaz.';
  }
}

class _UsePlanLine extends StatelessWidget {
  const _UsePlanLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF9D6470)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF8F7B75),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(value, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
