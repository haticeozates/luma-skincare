import 'package:flutter/material.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/ui/ui.dart';

class ReleaseReadinessCard extends StatelessWidget {
  const ReleaseReadinessCard({super.key, required this.report});

  final ReleaseReadinessReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutQuint,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - value)),
            child: child,
          ),
        );
      },
      child: LumaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(report.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(report.summary, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              ScoreBubble(label: '${report.percent}', caption: '%'),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: report.percent / 100,
              minHeight: 8,
              backgroundColor: const Color(0xFFF4E9E5),
              color: _progressColor(report.percent),
            ),
          ),
          const SizedBox(height: 12),
          ...report.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _iconForStatus(item.status),
                    color: _colorForStatus(item.status),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: theme.textTheme.labelLarge),
                        Text(item.detail, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ));
  }

  Color _progressColor(int value) {
    if (value >= 80) return const Color(0xFF7C9A84);
    if (value >= 60) return const Color(0xFFE1A85A);
    return const Color(0xFFC66B73);
  }

  IconData _iconForStatus(ReadinessStatus status) {
    return switch (status) {
      ReadinessStatus.pass => Icons.check_circle_outline,
      ReadinessStatus.warning => Icons.error_outline,
      ReadinessStatus.blocker => Icons.cancel_outlined,
    };
  }

  Color _colorForStatus(ReadinessStatus status) {
    return switch (status) {
      ReadinessStatus.pass => const Color(0xFF7C9A84),
      ReadinessStatus.warning => const Color(0xFFE1A85A),
      ReadinessStatus.blocker => const Color(0xFFC66B73),
    };
  }
}
