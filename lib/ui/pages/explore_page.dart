import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/ui/ui.dart';

class ExplorePage extends ConsumerWidget {
  const ExplorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LumaScroll(
      children: [
        const AppHeader(
          title: 'Keşfet',
          subtitle:
              'Ürün bul, içerik yorumla, dolabını düzenle ve rutin planlarını yönet.',
        ),
        LumaCard(
          color: const Color(0xFFFFFBF7),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0F4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.spa_outlined,
                      color: Color(0xFF9D6470),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bakım merkezi',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ürünü adıyla ya da barkoduyla bul, içerik listesini yorumla veya kendi ürününü ekle.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _QuickActionChip(
                    label: 'Ürün adıyla ara',
                    icon: Icons.search_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CatalogPage()),
                    ),
                  ),
                  _QuickActionChip(
                    label: 'Barkodla ara',
                    icon: Icons.qr_code_2_outlined,
                    onTap: () => showManualBarcodeSheet(context, ref),
                  ),
                  _QuickActionChip(
                    label: 'İçerik analizi',
                    icon: Icons.science_outlined,
                    onTap: () => showAiIngredientScannerSheet(context, ref),
                  ),
                  _QuickActionChip(
                    label: 'Kendi ürününü ekle',
                    icon: Icons.edit_note_outlined,
                    onTap: () => showManualProductSheet(context, ref),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        _ExploreCard(
          title: 'Ürün kataloğu',
          subtitle: 'Açık veriden ürünleri keşfet ve dolabına ekle.',
          icon: Icons.saved_search_outlined,
          color: const Color(0xFFFFF0F4),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CatalogPage()),
          ),
        ),
        _ExploreCard(
          title: 'Dolabım',
          subtitle:
              'Favori, bitmek üzere, PAO ve eksik kategori durumlarını yönet.',
          icon: Icons.shelves,
          color: const Color(0xFFF4FAF6),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ShelfPage()),
          ),
        ),
        _ExploreCard(
          title: 'Rutin planı',
          subtitle:
              'Sabah/akşam rutinlerini şablondan başlat, sırala ve düzenle.',
          icon: Icons.checklist,
          color: const Color(0xFFF4F0FE),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PlannerPage()),
          ),
        ),
      ],
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // K8.1: a chip keeps its label on one line and cut it at large text
    // sizes; an outlined button with the same shape lets the label wrap.
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}

class _ExploreCard extends StatelessWidget {
  const _ExploreCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LumaCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 28, color: const Color(0xFF9D6470)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, color: Color(0xFFD6C8C0)),
            ],
          ),
        ),
      ),
    );
  }
}
