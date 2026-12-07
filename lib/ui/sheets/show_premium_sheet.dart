import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

void showPremiumSheet(BuildContext context, WidgetRef ref) {
  Future<void> joinWaitlist(String plan) async {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
    );
    await Future.delayed(const Duration(milliseconds: 700));
    if (context.mounted) Navigator.pop(context); // Close dialog
    if (context.mounted) Navigator.pop(context); // Close sheet
    messenger.showSnackBar(
      SnackBar(content: Text('$plan Luma Plus bekleme listesine alındı.')),
    );
  }

  final controller = ref.read(lumaControllerProvider);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return SheetScaffold(
        title: 'Luma Plus',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LumaCard(
              color: const Color(0xFFFFF8EA),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Yakında daha akıllı bakım ajandası',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Bu ekran gerçek ödeme başlatmaz. Paketleri ve değer önerisini mağaza öncesi test etmek için hazırlandı.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => joinWaitlist('Aylık'),
                          child: const StatPill(
                            icon: Icons.auto_awesome,
                            label: 'Plus aylık 149 TL',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => joinWaitlist('Yıllık'),
                          child: const StatPill(
                            icon: Icons.savings_outlined,
                            label: 'Yıllık 999 TL',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ...controller.plusFeatures.map(
              (feature) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: rose.withValues(alpha: .35),
                  child: Icon(
                    iconForPremiumFeature(feature.iconName),
                    color: ink,
                  ),
                ),
                title: Text(feature.title),
                subtitle: Text(feature.description),
                trailing: const Icon(Icons.lock_outline),
              ),
            ),
            FilledButton.icon(
              onPressed: () => joinWaitlist('Genel'),
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('Bekleme listesine al'),
            ),
          ],
        ),
      );
    },
  );
}

IconData iconForPremiumFeature(String value) {
  return switch (value) {
    'auto_awesome' => Icons.auto_awesome,
    'science' => Icons.science_outlined,
    'photo_library' => Icons.photo_library_outlined,
    'checklist' => Icons.checklist,
    'shopping_bag' => Icons.shopping_bag_outlined,
    _ => Icons.workspace_premium_outlined,
  };
}
