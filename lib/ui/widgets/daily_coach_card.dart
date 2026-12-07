import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class DailyCoachCard extends StatelessWidget {
  const DailyCoachCard({super.key, required this.brief});

  final DailyCoachBrief brief;

  @override
  Widget build(BuildContext context) {
    final tone = switch (brief.riskLevel) {
      DailyRiskLevel.careful => const _CoachTone(
        color: Color(0xFFFFF0F4),
        icon: Icons.shield_outlined,
      ),
      DailyRiskLevel.focused => const _CoachTone(
        color: Color(0xFFFFF8EA),
        icon: Icons.track_changes_outlined,
      ),
      DailyRiskLevel.steady => const _CoachTone(
        color: Color(0xFFF4FAF6),
        icon: Icons.auto_awesome,
      ),
    };

    return LumaCard(
      color: tone.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF9D6470),
                child: Icon(tone.icon),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      brief.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    SmallChip(label: brief.badgeLabel),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            brief.primaryAction,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          ...brief.actionSteps.map(
            (step) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: Color(0xFF9D6470),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(step)),
                ],
              ),
            ),
          ),
          if (brief.supportingNote.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            InlineNotice(icon: Icons.info_outline, text: brief.supportingNote),
          ],
        ],
      ),
    );
  }
}

class _CoachTone {
  const _CoachTone({required this.color, required this.icon});

  final Color color;
  final IconData icon;
}
