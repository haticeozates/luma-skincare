import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);
    return LumaScroll(
      children: [
        AppHeader(
          title: 'Luma',
          subtitle: controller.profile.name.trim().isEmpty
              ? 'Bugünkü bakım panelin'
              : '${controller.profile.name.trim()}, bugünkü bakım panelin',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (controller.currentStreak > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8EA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department,
                        color: Colors.orange,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${controller.currentStreak}',
                        style: const TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              IconButton.filledTonal(
                tooltip: 'Profil ve ayarlar',
                onPressed: () => showProfileSheet(context, ref),
                icon: const Icon(Icons.person_outline),
              ),
            ],
          ),
        ),
        if (controller.startedAfterUnreadableStore)
          const InlineNotice(
            icon: Icons.info_outline,
            text:
                'Önceki kayıtlar bu cihazdaki anahtarla açılamadı. Dosya silinmedi, kenara alındı; uygulama boş başladı.',
          ),
        DemoDataCard(controller: controller),
        // K7: today's routine comes first; summaries and coach notes follow.
        ProgressHero(controller: controller),
        const SectionTitle(title: 'Bugünkü rutin'),
        if (controller.routines.isEmpty)
          EmptyState(
            icon: Icons.playlist_add_check,
            title: 'Henüz rutin yok',
            body:
                'Sabah ya da akşam için ilk rutinini oluştur. Adımları ve günleri istediğin zaman değiştirebilirsin.',
            actionLabel: 'Rutin oluştur',
            actionIcon: Icons.add_task_outlined,
            onAction: () => showRoutineEditorSheet(context, ref),
          )
        else if (controller.todayRoutines.isEmpty)
          EmptyState(
            icon: Icons.event_available,
            title: 'Bugün planlı rutin yok',
            body:
                'Rutinlerin bugün için planlanmamış. Hangi günlerde çalışacaklarını rutin planından değiştirebilirsin.',
            actionLabel: 'Rutin planını aç',
            actionIcon: Icons.checklist,
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PlannerPage()),
            ),
          )
        else
          ...controller.todayRoutines.map(
            (routine) => RoutineCard(routine: routine),
          ),
        const SectionTitle(title: 'Bugün yüzün nasıl?'),
        CheckInCard(controller: controller),
        const StreakCard(),
        WeeklyInsightCard(insight: controller.weeklyInsight),
        DailyCoachCard(brief: controller.dailyCoachBrief),
        WeeklyFocusCard(plan: controller.weeklyFocusPlan),
        SectionTitle(
          title: controller.cycleTrackingEnabled
              ? 'Döngü ve ruh hali'
              : 'Ruh hali',
        ),
        CycleCard(controller: controller),
        InsightCard(
          icon: Icons.notes_rounded,
          title: 'Cilt günlüğü',
          body: controller.diaryInsight,
        ),
      ],
    );
  }
}
