import 'package:flutter/material.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

/// The legacy skin entry whose day is not known (K3 migration, shown since K7).
/// No date is shown or guessed, and the entry is not part of any statistic.
class UndatedCheckInCard extends StatelessWidget {
  const UndatedCheckInCard({super.key, required this.controller});

  final LumaController controller;

  @override
  Widget build(BuildContext context) {
    final entry = controller.undatedCheckIn;
    if (entry == null) return const SizedBox.shrink();
    final lines = checkInSummaryLines(entry);
    return LumaCard(
      color: const Color(0xFFFFFBF7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_toggle_off, color: Color(0xFF9D6470)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tarihi bilinmeyen eski kayıt',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Önceki sürümden kaldı. Hangi güne ait olduğu bilinmediği için bir tarihe yerleştirilmedi ve hiçbir istatistiğe katılmaz.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (lines.isEmpty)
            Text(
              'Kayıtta okunabilir bir bilgi yok.',
              style: Theme.of(context).textTheme.bodyMedium,
            )
          else
            ...lines.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $line',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final confirmed = await confirmDeletion(
                  context,
                  title: 'Eski kayıt silinsin mi?',
                  body:
                      'Tarihi bilinmeyen bu kayıt bu cihazdan kalıcı olarak silinir. Tarihli günlük kayıtların değişmez.',
                );
                if (confirmed) controller.deleteUndatedCheckIn();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Bu kaydı sil'),
            ),
          ),
        ],
      ),
    );
  }
}
