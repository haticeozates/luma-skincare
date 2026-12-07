import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';

class StreakCard extends ConsumerWidget {
  const StreakCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(lumaControllerProvider);

    // One source for the streak and the week dots (K4): the same day
    // statuses the weekly insight uses. A day without marks is shown as
    // "no record", not as a failed day.
    final insight = controller.weeklyInsight;
    final days = insight.dayStats;
    final currentStreak = insight.streakDays;
    final hasRoutineData =
        insight.routineHasData || currentStreak > 0;

    const daysOfWeek = ['P', 'S', 'Ç', 'P', 'C', 'C', 'P'];
    final labels = [
      for (final day in days) daysOfWeek[parseDateKey(day.dateKey).weekday - 1],
    ];

    return LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasRoutineData ? '$currentStreak Günlük Seri' : 'Seri',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: const Color(0xFFF9A826),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  !hasRoutineData
                      ? 'Veri yok'
                      : currentStreak > 0
                      ? 'Seriyi sürdür!'
                      : 'Henüz seri yok',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(days.length, (index) {
              final status = days[index].status;
              final isDone = status == RoutineDayStatus.complete;
              final isPartial = status == RoutineDayStatus.partial;
              final isUnknown = status == RoutineDayStatus.unknownPlan;
              return Column(
                children: [
                  Tooltip(
                    message: _statusLabel(status),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDone
                            ? const Color(0xFFF9A826)
                            : isPartial
                            ? const Color(0xFFFBD38D)
                            : const Color(0xFFF0E5DF),
                      ),
                      child: Center(
                        child: isDone
                            ? const Icon(
                                Icons.check,
                                size: 18,
                                color: Colors.white,
                              )
                            : isUnknown
                            ? const Text('–')
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[index],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: index == days.length - 1
                          ? const Color(0xFF2D2627)
                          : const Color(0xFF7A6B6D),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

String _statusLabel(RoutineDayStatus status) => switch (status) {
  RoutineDayStatus.complete => 'Tamamlandı',
  RoutineDayStatus.partial => 'Kısmen tamamlandı',
  RoutineDayStatus.noRecord => 'Kayıt yok',
  RoutineDayStatus.noPlan => 'Planlı adım yok',
  RoutineDayStatus.unknownPlan => 'Plan bilinmiyor (veri yok)',
};
