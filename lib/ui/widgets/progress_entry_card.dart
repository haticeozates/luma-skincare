import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/data/labels.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProgressEntryCard extends ConsumerWidget {
  const ProgressEntryCard({super.key, required this.entry});

  final SkinProgressEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    return LumaCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 86,
              height: 106,
              child: SafeLocalImage(path: entry.imagePath),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shortDate(parseDateKey(entry.date)),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  [
                    if (controller.cycleTrackingEnabled)
                      cyclePhaseLabels[entry.cyclePhase]!,
                    entry.skinScore == 0
                        ? 'Cilt skoru: Veri yok'
                        : '${entry.skinScore}/5 cilt skoru',
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: entry.concerns
                      .map((item) => SmallChip(label: concernLabels[item]!))
                      .toList(),
                ),
                if (entry.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    entry.note,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Kaydı sil',
            onPressed: () async {
              final confirmed = await confirmDeletion(
                context,
                title: 'İlerleme kaydı silinsin mi?',
                body:
                    'Kayıt ve uygulamadaki fotoğraf kopyası silinir. Galerindeki özgün fotoğrafa dokunulmaz. Bu işlem geri alınamaz.',
              );
              if (confirmed) controller.removeProgressEntry(entry.id);
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
