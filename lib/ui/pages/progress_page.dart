import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/config/app_edition.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class ProgressPage extends ConsumerWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    final latest = controller.latestProgressEntry;
    final previous = controller.previousProgressEntry;
    const canAddPhoto = AppEdition.progressPhotosEnabled;
    return LumaScroll(
      children: [
        AppHeader(
          title: 'İlerleme',
          subtitle: canAddPhoto
              ? 'Haftalık fotoğraf, not ve cilt trendlerini takip et'
              : 'Rutin istatistiklerin ve kendi girdiğin cilt kayıtları',
          action: canAddPhoto
              ? IconButton.filledTonal(
                  tooltip: 'Fotoğraf ekle',
                  onPressed: () => showProgressPhotoSheet(context, ref),
                  icon: const Icon(Icons.add_a_photo_outlined),
                )
              : null,
        ),
        WeeklyInsightCard(insight: controller.weeklyInsight),
        // K8.1: the trend reads only photo progress entries, which V1 cannot
        // add; with none stored the card would stay empty forever, so hide it.
        if (canAddPhoto || controller.progressEntries.isNotEmpty)
          ProgressTrendCard(insight: controller.progressTrend),
        UndatedCheckInCard(controller: controller),
        if (controller.progressPhotoError != null)
          InlineNotice(
            icon: Icons.photo_camera_back_outlined,
            text: 'Fotoğraf eklenemedi: ${controller.progressPhotoError}',
          ),
        if (!canAddPhoto)
          const InlineNotice(
            icon: Icons.lock_clock_outlined,
            text:
                'Yeni fotoğraf ekleme bu sürümde kapalı. Mevcut kayıtlarını görebilir ve silebilirsin; galerindeki fotoğraflara dokunulmaz.',
          ),
        if (latest == null && canAddPhoto)
          EmptyState(
            icon: Icons.add_photo_alternate_outlined,
            title: 'İlk ilerleme fotoğrafını ekle',
            body:
                'Aynı ışıkta haftada 1 fotoğraf eklemek hangi rutinin işe yaradığını anlamayı kolaylaştırır.',
            actionLabel: 'Fotoğraf ekle',
            actionIcon: Icons.add_a_photo_outlined,
            onAction: () => showProgressPhotoSheet(context, ref),
          )
        else if (latest != null) ...[
          ProgressCompareCard(latest: latest, previous: previous),
          const SectionTitle(title: 'Fotoğraf günlüğü'),
          ...controller.progressEntries.map(
            (entry) => ProgressEntryCard(entry: entry),
          ),
        ],
      ],
    );
  }
}
