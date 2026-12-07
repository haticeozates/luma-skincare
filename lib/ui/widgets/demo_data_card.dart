import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

/// Explains the optional demo data. New users start with an empty closet.
class DemoDataCard extends ConsumerWidget {
  const DemoDataCard({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (controller.hasDemoData) {
      return LumaCard(
        color: const Color(0xFFFFF8EA),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.science_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Demo verisi yüklü',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SmallChip(label: 'Demo'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Örnek ürünler ve rutinler senin verin değil; uygulamayı denemen için eklendi. Kendi eklediklerin silinmez.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: controller.removeDemoData,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Demo verisini kaldır'),
            ),
          ],
        ),
      );
    }
    final noProducts = controller.products.isEmpty;
    final noRoutines = controller.routines.isEmpty;
    if (noProducts || noRoutines) {
      final bothEmpty = noProducts && noRoutines;
      return LumaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              bothEmpty ? 'Boş başlıyorsun' : 'İlk adımlar',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Başlamak için iki adım yeter: kullandığın bir ürünü ekle ve bir rutin oluştur. İkisi de sonradan değiştirilebilir; rutin oluşturmak için ürün şart değil.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            _FirstStep(
              done: !noProducts,
              title: 'İlk ürününü ekle',
              action: FilledButton.icon(
                onPressed: () => showManualProductSheet(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Kendi ürününü ekle'),
              ),
            ),
            const SizedBox(height: 8),
            _FirstStep(
              done: !noRoutines,
              title: 'İlk rutinini oluştur',
              action: OutlinedButton.icon(
                onPressed: () => showRoutineEditorSheet(context, ref),
                icon: const Icon(Icons.playlist_add_check),
                label: const Text('Rutin oluştur'),
              ),
            ),
            if (bothEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Sadece uygulamayı denemek istersen: örnek veriler senin verin değildir, "Demo" etiketiyle gelir ve istediğin an kaldırılır.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              TextButton.icon(
                onPressed: controller.loadDemoData,
                icon: const Icon(Icons.science_outlined),
                label: const Text('Demo verisini yükle (isteğe bağlı)'),
              ),
            ],
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// One onboarding step with its state read out for screen readers (K7).
class _FirstStep extends StatelessWidget {
  const _FirstStep({
    required this.done,
    required this.title,
    required this.action,
  });

  final bool done;
  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: done ? '$title: tamamlandı' : '$title: yapılmadı',
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  done ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 20,
                  color: done
                      ? const Color(0xFF5E8B6B)
                      : const Color(0xFF9D6470),
                ),
                const SizedBox(width: 6),
                Text(title, style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
          ),
          if (!done) action,
        ],
      ),
    );
  }
}
